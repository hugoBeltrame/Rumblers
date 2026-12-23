--!strict
-- Menu de groupe (avec la page des échanges), invitations reçues et liste des membres.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local NeonFx = require(script.Parent.NeonFx)
local Place = require(script.Parent.Place)
local TradeMenu = require(script.Parent.TradeMenu)
local Ui = require(script.Parent.Ui)

local PAGES: { Ui.Page } = {
	{ Id = "Membres", Title = "MEMBRES", Icon = "Groupe" },
	{ Id = "Inviter", Title = "INVITER", Icon = "Chef" },
	{ Id = "Echanger", Title = "ÉCHANGER", Icon = "Echange" },
}
local TOAST_PLACE = UDim2.new(1, -20, 0, 86)

local PartyRequest = ReplicatedStorage.Remotes.PartyRequest
local PartyState = ReplicatedStorage.Remotes.PartyState

type Member = { Id: number, Name: string, Leader: boolean }
type Invite = { Id: number, Name: string, ExpiresAt: number }
type State = { Members: { Member }, Invites: { Invite } }

local PartyHud = {}

-- Remplacé dans start
function PartyHud.toggle() end
function PartyHud.toggleTrade() end

local state: State = { Members = {}, Invites = {} }
local invitedUntil: { [number]: number } = {} -- invitations que j'ai envoyées

function PartyHud.size(): number
	return math.max(#state.Members, 1)
end

function PartyHud.isLeader(): boolean
	return #state.Members <= 1 or state.Members[1].Id == Players.LocalPlayer.UserId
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

	local gui = Ui.screen("RumblersParty", 5)
	-- Les membres du groupe, en haut à gauche
	local roster = Ui.panel(gui, UDim2.fromOffset(20, 64), UDim2.fromOffset(230, 44), Ui.BLUE)
	roster.Name = "Membres"
	Ui.autoScale(roster)
	local heading = Ui.title(roster, "GROUPE", UDim2.fromOffset(16, 8), UDim2.fromOffset(130, 26), 17)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextColor3 = Ui.SKY
	local count = Ui.title(roster, "", UDim2.new(1, -76, 0, 8), UDim2.fromOffset(60, 26), 17)
	count.TextXAlignment = Enum.TextXAlignment.Right
	local lines: { Frame } = {}

	local menu: Ui.Menu
	local leaveButton: TextButton

	-- Invitation reçue, à droite. Les touches Y et N évitent de devoir libérer la souris.
	local toast = Instance.new("Frame")
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Position = TOAST_PLACE
	toast.Size = UDim2.fromOffset(320, 114)
	toast.Name = "Invitation"
	NeonFx.runBorder(Ui.neon(toast, Ui.PINK, 6, true), Ui.PINK, Ui.BLUE, 160)
	Ui.autoScale(toast)
	toast.Visible = false
	toast.Parent = gui
	local toastText = Ui.label(toast, "", UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 48), 18)
	toastText.TextWrapped = true

	local function currentInvite(): Invite?
		if Place.inMatch then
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
		UDim2.fromOffset(14, 64),
		UDim2.fromOffset(142, 36),
		Ui.GREEN,
		function()
			answer("Accept")
		end
	)
	local declineButton = Ui.button(
		toast,
		"Refuser [N]",
		UDim2.fromOffset(164, 64),
		UDim2.fromOffset(142, 36),
		Ui.PINK,
		function()
			answer("Decline")
		end
	)

	local function redrawRoster()
		for _, line in lines do
			line:Destroy()
		end
		lines = {}
		for index, member in state.Members do
			local line = Instance.new("Frame")
			line.Name = "Membre"
			line.Position = UDim2.fromOffset(16, 10 + index * 28)
			line.Size = UDim2.new(1, -32, 0, 28)
			line.BackgroundTransparency = 1
			line.Parent = roster
			local dot = Instance.new("Frame")
			dot.Position = UDim2.fromOffset(1, 9)
			dot.Size = UDim2.fromOffset(10, 10)
			dot.BackgroundColor3 = Ui.GREEN
			Ui.round(dot, 5)
			dot.Parent = line
			Ui.label(line, member.Name, UDim2.fromOffset(20, 0), UDim2.new(1, -46, 1, 0), 17)
			if member.Leader then
				Ui.icon(line, "Chef", UDim2.new(1, -20, 0, 4), 20, Ui.ROSE)
			end
			table.insert(lines, line)
		end
		roster.Size = UDim2.fromOffset(230, 48 + #state.Members * 28)
		count.Text = `{PartyHud.size()}/{Config.Party.MaxSize}`
		leaveButton.Visible = #state.Members > 1 and menu.page == "Membres"
	end

	local function draw()
		redrawRoster()
		local leading = PartyHud.isLeader()
		local full = #state.Members >= Config.Party.MaxSize
		local place, size = UDim2.new(1, -138, 0, 6), UDim2.fromOffset(130, 34)

		if menu.page == "Membres" then
			menu.title.Text = `GROUPE  /  {PartyHud.size()} SUR {Config.Party.MaxSize}`
			for index, member in state.Members do
				local me = member.Id == localPlayer.UserId
				local frame = menu.row(index, if me then `{member.Name} (toi)` else member.Name)
				if member.Leader and #state.Members > 1 then
					Ui.button(frame, "Chef", place, size, Ui.BLUE, nil)
				elseif leading and not me then
					Ui.button(frame, "Exclure", place, size, Ui.PINK, function()
						PartyRequest:FireServer("Kick", member.Id)
					end)
				end
			end
			if #state.Members <= 1 then
				menu.row(100, "Tu es seul. Va dans INVITER pour jouer avec tes amis.", true)
			end
			return
		elseif menu.page == "Echanger" then
			menu.title.Text = "GROUPE  /  ÉCHANGER"
			TradeMenu.drawPage(menu)
			return
		end

		menu.title.Text = "GROUPE  /  INVITER"
		local others = 0
		for index, player in Players:GetPlayers() do
			if player == localPlayer or isMember(player.UserId) then
				continue
			end
			others += 1
			local frame = menu.row(index, player.DisplayName)
			if os.clock() < (invitedUntil[player.UserId] or 0) then
				Ui.button(frame, "Invité", place, size, Ui.GREY, nil)
			elseif leading and not full then
				Ui.button(frame, "Inviter", place, size, Ui.GREEN, function()
					invitedUntil[player.UserId] = os.clock() + Config.Party.InviteTime
					PartyRequest:FireServer("Invite", player.UserId)
					menu.refresh()
				end)
			end
		end
		if others == 0 then
			menu.row(100, "Personne d'autre sur ce serveur", true)
		elseif full then
			menu.row(0, "Ton groupe est complet", true)
		elseif not leading then
			menu.row(0, "Seul le chef du groupe peut inviter", true)
		end
	end

	menu = Ui.menu(gui, {
		Height = 440,
		Footer = 56,
		Pages = PAGES,
		OnToggle = function(open)
			if not open and not TradeMenu.trading() then
				TradeMenu.forget()
			end
		end,
	}, draw)
	TradeMenu.onChanged(function()
		if TradeMenu.trading() then
			menu.setOpen(false) -- la table d'échange prend la place
		else
			menu.refresh()
		end
	end)
	local function redraw()
		redrawRoster()
		menu.refresh()
	end
	leaveButton = Ui.button(
		menu.panel,
		"Quitter le groupe",
		UDim2.new(0, 218, 1, -58),
		UDim2.fromOffset(210, 40),
		Ui.PINK,
		function()
			PartyRequest:FireServer("Leave")
		end
	)

	function PartyHud.toggle()
		if menu.isOpen() then
			menu.setOpen(false)
		elseif not Place.inMatch then
			menu.openPage(if #state.Members > 1 then "Membres" else "Inviter")
		end
	end

	function PartyHud.toggleTrade()
		if menu.isOpen() and menu.page == "Echanger" then
			menu.setOpen(false)
		elseif not Place.inMatch and not TradeMenu.trading() then
			menu.openPage("Echanger")
		end
	end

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
		if Place.inMatch then
			menu.setOpen(false)
		end
		roster.Visible = #state.Members > 1 and Place.inLobby()
		local invite = currentInvite()
		local showToast = invite ~= nil and not menu.isOpen()
		if showToast and not toast.Visible and not NeonFx.isCalm() then
			toast.Position = TOAST_PLACE + UDim2.fromOffset(420, 0) -- arrive depuis la droite
			local info = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			TweenService:Create(toast, info, { Position = TOAST_PLACE }):Play()
		end
		toast.Visible = showToast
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

		local keyboard = Ui.isKeyboard()
		acceptButton.Text = if keyboard then "Accepter [Y]" else "Accepter"
		declineButton.Text = if keyboard then "Refuser [N]" else "Refuser"
	end)

	redraw()
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	PartyRequest:FireServer("Refresh")
end

return PartyHud
