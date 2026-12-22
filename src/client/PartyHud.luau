--!strict
-- Menu de groupe (touche G), invitations reçues et liste des membres.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchHud = require(script.Parent.MatchHud)

local PartyRequest = ReplicatedStorage.Remotes.PartyRequest
local PartyState = ReplicatedStorage.Remotes.PartyState

local PANEL = Color3.fromRGB(238, 240, 245)
local INK = Color3.fromRGB(45, 50, 65)
local BLUE = Color3.fromRGB(80, 160, 255)
local GREEN = Color3.fromRGB(75, 195, 110)
local RED = Color3.fromRGB(235, 85, 85)
local GREY = Color3.fromRGB(165, 170, 182)

type Member = { Id: number, Name: string, Leader: boolean }
type Invite = { Id: number, Name: string, ExpiresAt: number }
type State = { Members: { Member }, Invites: { Invite } }

local PartyHud = {}

local state: State = { Members = {}, Invites = {} }
local invitedUntil: { [number]: number } = {} -- invitations que j'ai envoyées
local isOpen = false

local function round(instance: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function label(
	parent: Instance,
	content: string,
	position: UDim2,
	size: UDim2,
	textSize: number
): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Position = position
	item.Size = size
	item.Font = Enum.Font.FredokaOne
	item.TextSize = textSize
	item.TextColor3 = INK
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextTruncate = Enum.TextTruncate.AtEnd
	item.Text = content
	item.Parent = parent
	return item
end

local function button(
	parent: Instance,
	content: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	onClick: (() -> ())?
): TextButton
	local item = Instance.new("TextButton")
	item.Position = position
	item.Size = size
	item.BackgroundColor3 = color
	item.Font = Enum.Font.FredokaOne
	item.TextSize = 18
	item.TextColor3 = Color3.new(1, 1, 1)
	item.Text = content
	item.AutoButtonColor = onClick ~= nil
	item.Selectable = onClick ~= nil
	round(item, 8)
	if onClick then
		item.Activated:Connect(function()
			onClick()
		end)
	end
	item.Parent = parent
	return item
end

local function isMember(id: number): boolean
	for _, member in state.Members do
		if member.Id == id then
			return true
		end
	end
	return false
end

function PartyHud.start()
	local localPlayer = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "RumblersParty"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	-- Bouton et membres du groupe, en haut à gauche
	local openButton =
		button(gui, "Groupe [G]", UDim2.fromOffset(20, 70), UDim2.fromOffset(130, 36), BLUE, nil)
	openButton.AutoButtonColor = true
	local roster = label(gui, "", UDim2.fromOffset(24, 112), UDim2.fromOffset(240, 110), 18)
	roster.TextColor3 = Color3.new(1, 1, 1)
	roster.TextYAlignment = Enum.TextYAlignment.Top
	local rosterStroke = Instance.new("UIStroke")
	rosterStroke.Thickness = 2
	rosterStroke.Parent = roster

	-- Fond : libère la souris (Modal) et ferme le menu quand on clique à côté
	local backdrop = Instance.new("TextButton")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.6
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Modal = true
	backdrop.Visible = false
	backdrop.Parent = gui

	local panel = Instance.new("TextButton") -- un bouton, pour que cliquer dessus ne ferme pas le menu
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(460, 420)
	panel.BackgroundColor3 = PANEL
	panel.Text = ""
	panel.AutoButtonColor = false
	panel.Selectable = false
	panel.Parent = backdrop
	round(panel, 14)
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel

	local title = label(panel, "", UDim2.fromOffset(24, 14), UDim2.new(1, -90, 0, 34), 28)
	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(20, 58)
	list.Size = UDim2.new(1, -40, 1, -128)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = GREY
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local leaveButton: TextButton

	-- Invitation reçue, à droite. Les touches Y et N évitent de devoir libérer la souris.
	local toast = Instance.new("Frame")
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Position = UDim2.new(1, -20, 0, 70)
	toast.Size = UDim2.fromOffset(300, 104)
	toast.BackgroundColor3 = PANEL
	toast.Visible = false
	toast.Parent = gui
	round(toast, 12)
	local toastText = label(toast, "", UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 44), 18)
	toastText.TextWrapped = true

	local function currentInvite(): Invite?
		if MatchHud.inMatch then
			return nil -- on ne dérange pas pendant un duel
		end
		for _, invite in state.Invites do
			if Workspace:GetServerTimeNow() < invite.ExpiresAt then
				return invite
			end
		end
		return nil
	end

	local function answer(action: string)
		local invite = currentInvite()
		if invite then
			invite.ExpiresAt = 0 -- cache tout de suite l'invitation
			PartyRequest:FireServer(action, invite.Id)
		end
	end
	local acceptButton = button(
		toast,
		"Accepter [Y]",
		UDim2.fromOffset(14, 58),
		UDim2.fromOffset(132, 34),
		GREEN,
		function()
			answer("Accept")
		end
	)
	local declineButton = button(
		toast,
		"Refuser [N]",
		UDim2.fromOffset(154, 58),
		UDim2.fromOffset(132, 34),
		RED,
		function()
			answer("Decline")
		end
	)

	local function redraw()
		local lines = {}
		if #state.Members > 1 then
			for _, member in state.Members do
				table.insert(lines, if member.Leader then `★ {member.Name}` else member.Name)
			end
		end
		roster.Text = table.concat(lines, "\n")
		title.Text = `Groupe  {math.max(#state.Members, 1)}/{Config.Party.MaxSize}`
		leaveButton.Visible = #state.Members > 1
		if not isOpen then
			return
		end

		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local leading = #state.Members <= 1 or state.Members[1].Id == localPlayer.UserId
		local full = #state.Members >= Config.Party.MaxSize

		local function row(order: number, name: string): Frame
			local frame = Instance.new("Frame")
			frame.Size = UDim2.new(1, -10, 0, 46)
			frame.BackgroundColor3 = Color3.new(1, 1, 1)
			frame.LayoutOrder = order
			round(frame, 8)
			label(frame, name, UDim2.fromOffset(14, 0), UDim2.new(1, -150, 1, 0), 20)
			frame.Parent = list
			return frame
		end
		local place, size = UDim2.new(1, -126, 0, 6), UDim2.fromOffset(118, 34)

		-- D'abord les membres du groupe, puis les autres joueurs du serveur
		for index, member in state.Members do
			if #state.Members > 1 then
				local me = member.Id == localPlayer.UserId
				local frame = row(index, if me then `{member.Name} (toi)` else member.Name)
				if member.Leader then
					button(frame, "★ Chef", place, size, BLUE, nil)
				elseif leading then
					button(frame, "Exclure", place, size, RED, function()
						PartyRequest:FireServer("Kick", member.Id)
					end)
				end
			end
		end
		local others = 0
		for index, player in Players:GetPlayers() do
			if player == localPlayer or isMember(player.UserId) then
				continue
			end
			others += 1
			local frame = row(100 + index, player.DisplayName)
			if os.clock() < (invitedUntil[player.UserId] or 0) then
				button(frame, "Invité", place, size, GREY, nil)
			elseif leading and not full then
				button(frame, "Inviter", place, size, GREEN, function()
					invitedUntil[player.UserId] = os.clock() + Config.Party.InviteTime
					PartyRequest:FireServer("Invite", player.UserId)
					redraw()
				end)
			end
		end
		if others == 0 then
			row(100, "Personne d'autre sur ce serveur")
		end
	end

	leaveButton = button(
		panel,
		"Quitter le groupe",
		UDim2.new(0, 20, 1, -58),
		UDim2.fromOffset(190, 40),
		RED,
		function()
			PartyRequest:FireServer("Leave")
		end
	)

	local function setOpen(open: boolean)
		isOpen = open and not MatchHud.inMatch
		backdrop.Visible = isOpen
		redraw()
		local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		GuiService.SelectedObject = if isOpen and usesGamepad
			then list:FindFirstChildWhichIsA("TextButton", true) or leaveButton
			else nil
	end
	button(panel, "X", UDim2.new(1, -56, 0, 14), UDim2.fromOffset(36, 36), GREY, function()
		setOpen(false)
	end)
	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	openButton.Activated:Connect(function()
		setOpen(not isOpen)
	end)

	ContextActionService:BindAction("Groupe", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			setOpen(not isOpen)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.G, Enum.KeyCode.DPadUp)
	ContextActionService:BindAction("RepondreInvitation", function(_, inputState, input)
		if not currentInvite() or isOpen then
			return Enum.ContextActionResult.Pass
		end
		if inputState == Enum.UserInputState.Begin then
			local accepts = input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.DPadRight
			answer(if accepts then "Accept" else "Decline")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Y, Enum.KeyCode.N, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadLeft)

	PartyState.OnClientEvent:Connect(function(newState: State)
		state = newState
		redraw()
	end)
	Players.PlayerAdded:Connect(redraw)
	Players.PlayerRemoving:Connect(function(player: Player)
		invitedUntil[player.UserId] = nil
		task.defer(redraw) -- le joueur est encore dans la liste à cet instant
	end)

	local nextRefresh = 0
	RunService.RenderStepped:Connect(function()
		if isOpen and MatchHud.inMatch then
			setOpen(false)
		end
		openButton.Visible = not MatchHud.inMatch
		roster.Visible = not MatchHud.inMatch
		local invite = currentInvite()
		toast.Visible = invite ~= nil and not isOpen
		if invite then
			local left = math.ceil(invite.ExpiresAt - Workspace:GetServerTimeNow())
			toastText.Text = `{invite.Name} t'invite dans son groupe ({left} s)`
		end
		-- « Invité » redevient « Inviter » quand l'invitation a expiré
		if isOpen and os.clock() >= nextRefresh then
			nextRefresh = os.clock() + 1
			for id, expiresAt in invitedUntil do
				if os.clock() >= expiresAt then
					invitedUntil[id] = nil
					redraw()
				end
			end
		end

		local camera = Workspace.CurrentCamera
		if camera then
			panelScale.Scale = math.min(1, camera.ViewportSize.Y / 480)
		end
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		openButton.Text = if keyboard then "Groupe [G]" else "Groupe"
		acceptButton.Text = if keyboard then "Accepter [Y]" else "Accepter"
		declineButton.Text = if keyboard then "Refuser [N]" else "Refuser"
	end)

	redraw()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	PartyRequest:FireServer("Refresh")
end

return PartyHud
