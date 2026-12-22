--!strict
-- Menu de groupe, invitations reçues et liste des membres.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ClientSettings = require(script.Parent.ClientSettings)
local MatchHud = require(script.Parent.MatchHud)
local Ui = require(script.Parent.Ui)

local PartyRequest = ReplicatedStorage.Remotes.PartyRequest
local PartyState = ReplicatedStorage.Remotes.PartyState

type Member = { Id: number, Name: string, Leader: boolean }
type Invite = { Id: number, Name: string, ExpiresAt: number }
type State = { Members: { Member }, Invites: { Invite } }

local PartyHud = {}

-- Remplacé dans start
function PartyHud.toggle() end

local state: State = { Members = {}, Invites = {} }
local invitedUntil: { [number]: number } = {} -- invitations que j'ai envoyées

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

	local gui = Ui.screen("RumblersParty", 5)
	-- Bouton et membres du groupe, en haut à gauche
	local openButton =
		Ui.button(gui, "Groupe [G]", UDim2.fromOffset(20, 70), UDim2.fromOffset(130, 36), Ui.BLUE, nil)
	openButton.AutoButtonColor = true
	local roster = Ui.label(gui, "", UDim2.fromOffset(24, 112), UDim2.fromOffset(240, 110), 18)
	roster.TextColor3 = Color3.new(1, 1, 1)
	roster.TextYAlignment = Enum.TextYAlignment.Top
	local rosterStroke = Instance.new("UIStroke")
	rosterStroke.Thickness = 2
	rosterStroke.Parent = roster

	local menu: Ui.Menu
	local leaveButton: TextButton

	-- Invitation reçue, à droite. Les touches Y et N évitent de devoir libérer la souris.
	local toast = Instance.new("Frame")
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Position = UDim2.new(1, -20, 0, 70)
	toast.Size = UDim2.fromOffset(300, 104)
	toast.BackgroundColor3 = Ui.PANEL
	toast.Visible = false
	toast.Parent = gui
	Ui.round(toast, 12)
	local toastText = Ui.label(toast, "", UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 44), 18)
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
	local acceptButton = Ui.button(
		toast,
		"Accepter [Y]",
		UDim2.fromOffset(14, 58),
		UDim2.fromOffset(132, 34),
		Ui.GREEN,
		function()
			answer("Accept")
		end
	)
	local declineButton = Ui.button(
		toast,
		"Refuser [N]",
		UDim2.fromOffset(154, 58),
		UDim2.fromOffset(132, 34),
		Ui.RED,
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
		menu.title.Text = `Groupe  {math.max(#state.Members, 1)}/{Config.Party.MaxSize}`
		leaveButton.Visible = #state.Members > 1
		if not menu.isOpen() then
			return
		end

		menu.clear()
		local leading = #state.Members <= 1 or state.Members[1].Id == localPlayer.UserId
		local full = #state.Members >= Config.Party.MaxSize

		local place, size = UDim2.new(1, -126, 0, 6), UDim2.fromOffset(118, 34)

		-- D'abord les membres du groupe, puis les autres joueurs du serveur
		for index, member in state.Members do
			if #state.Members > 1 then
				local me = member.Id == localPlayer.UserId
				local frame = menu.row(index, if me then `{member.Name} (toi)` else member.Name)
				if member.Leader then
					Ui.button(frame, "★ Chef", place, size, Ui.BLUE, nil)
				elseif leading then
					Ui.button(frame, "Exclure", place, size, Ui.RED, function()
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
			local frame = menu.row(100 + index, player.DisplayName)
			if os.clock() < (invitedUntil[player.UserId] or 0) then
				Ui.button(frame, "Invité", place, size, Ui.GREY, nil)
			elseif leading and not full then
				Ui.button(frame, "Inviter", place, size, Ui.GREEN, function()
					invitedUntil[player.UserId] = os.clock() + Config.Party.InviteTime
					PartyRequest:FireServer("Invite", player.UserId)
					redraw()
				end)
			end
		end
		if others == 0 then
			menu.row(100, "Personne d'autre sur ce serveur")
		end
	end

	menu = Ui.menu(gui, 420, redraw)
	leaveButton = Ui.button(
		menu.panel,
		"Quitter le groupe",
		UDim2.new(0, 20, 1, -58),
		UDim2.fromOffset(190, 40),
		Ui.RED,
		function()
			PartyRequest:FireServer("Leave")
		end
	)

	function PartyHud.toggle()
		if menu.isOpen() or not MatchHud.inMatch then
			menu.toggle()
		end
	end
	openButton.Activated:Connect(PartyHud.toggle)

	ContextActionService:BindAction("RepondreInvitation", function(_, inputState, input)
		if not currentInvite() or menu.isOpen() then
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
		if MatchHud.inMatch then
			menu.setOpen(false)
		end
		openButton.Visible = not MatchHud.inMatch
		roster.Visible = not MatchHud.inMatch
		local invite = currentInvite()
		toast.Visible = invite ~= nil and not menu.isOpen()
		if invite then
			local left = math.ceil(invite.ExpiresAt - Workspace:GetServerTimeNow())
			toastText.Text = `{invite.Name} t'invite dans son groupe ({left} s)`
		end
		-- « Invité » redevient « Inviter » quand l'invitation a expiré
		if menu.isOpen() and os.clock() >= nextRefresh then
			nextRefresh = os.clock() + 1
			for id, expiresAt in invitedUntil do
				if os.clock() >= expiresAt then
					invitedUntil[id] = nil
					redraw()
				end
			end
		end

		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		openButton.Text = if keyboard then `Groupe [{ClientSettings.keyName("Groupe")}]` else "Groupe"
		acceptButton.Text = if keyboard then "Accepter [Y]" else "Accepter"
		declineButton.Text = if keyboard then "Refuser [N]" else "Refuser"
	end)

	redraw()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	PartyRequest:FireServer("Refresh")
end

return PartyHud
