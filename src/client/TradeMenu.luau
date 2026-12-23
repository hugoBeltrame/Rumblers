--!strict
-- Les échanges entre joueurs : à qui demander (page ÉCHANGER du menu de groupe), les demandes reçues, et la table où
-- chacun pose ses objets, qui s'ouvre toute seule.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Trading = require(ReplicatedStorage.Shared.Trading)
local Place = require(script.Parent.Place)
local Progression = require(script.Parent.Progression)
local SkinCards = require(script.Parent.SkinCards)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local TradeRequest = ReplicatedStorage.Remotes.TradeRequest
local TradeState = ReplicatedStorage.Remotes.TradeState

type Invite = { Id: number, Name: string, ExpiresAt: number }
type Session = {
	Partner: string,
	PartnerOwned: { string },
	Mine: { string },
	Theirs: { string },
	MineReady: boolean,
	TheirsReady: boolean,
	Revision: number,
	LockedUntil: number,
	EndsAt: number?,
}
type State = { Invites: { Invite }, Session: Session?, Message: string?, Received: { string }? }

local TradeMenu = {}

function TradeMenu.close() end

local state: State = { Invites = {} }
local message = ""
local received: { string } = {}
local listeners: { () -> () } = {}

function TradeMenu.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function TradeMenu.trading(): boolean
	return state.Session ~= nil
end

function TradeMenu.forget()
	message, received = "", {}
end

-- La page ÉCHANGER du menu de groupe.
function TradeMenu.drawPage(page: Ui.Menu)
	local mine = Progression.state
	page.row(0, if message ~= "" then message else "Choisis avec qui échanger tes objets de caisse", true)
	if mine and not mine.Trading then
		page.row(1, "Les échanges ne sont pas disponibles pour ton compte.", true)
		return
	end
	local count = 0
	for order, player in Players:GetPlayers() do
		if player ~= Players.LocalPlayer then
			count += 1
			local frame = page.row(10 + order, player.DisplayName)
			Ui.button(frame, "Demander", UDim2.new(1, -138, 0, 6), UDim2.fromOffset(130, 34), Ui.GREEN, function()
				TradeRequest:FireServer("Invite", player.UserId)
			end)
		end
	end
	if count == 0 then
		page.row(10, "Personne d'autre sur ce serveur", true)
	end
	page.row(100, "Les pièces et les objets des niveaux ou du passe ne s'échangent pas.", true)
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

function TradeMenu.start(gui: ScreenGui)
	local menu: Ui.Menu
	local acceptLabel: TextLabel? = nil -- change tout seul avec le compte à rebours

	-- L'échange est fini, ou annulé.
	local function drawResult()
		menu.title.Text = "ÉCHANGE"
		menu.row(0, message, true)
		if #received > 0 then
			menu.row(1, "Tu as reçu :", true)
			local grid = SkinCards.grid(menu, 2, #received, 4)
			for order, id in received do
				local item = Cosmetics.BY_ID[id]
				SkinCards.item(grid, order, item, { Caption = Cosmetics.RARITIES[item.Rarity].Name, Still = true })
			end
		end
	end

	-- Une moitié de la table : quatre places.
	local function drawOffer(parent: Instance, x: number, title: string, ids: { string }, ready: boolean, onClick: ((id: string) -> ())?)
		local color = if ready then Ui.GREEN else Ui.BLUE
		local side = Instance.new("Frame")
		side.Position = UDim2.new(x, if x == 0 then 0 else 6, 0, 0)
		side.Size = UDim2.new(0.5, -6, 1, 0)
		Ui.neon(side, color, 5)
		side.Parent = parent
		local heading = Ui.title(side, if ready then `{title}  -  PRÊT` else title, UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 26), 16)
		heading.TextXAlignment = Enum.TextXAlignment.Left
		heading.TextTruncate = Enum.TextTruncate.AtEnd
		heading.TextColor3 = color
		for index = 1, Trading.MAX_ITEMS do
			local cell = Instance.new("Frame")
			cell.Position = UDim2.new((index - 1) / Trading.MAX_ITEMS, 6, 0, 36)
			cell.Size = UDim2.new(1 / Trading.MAX_ITEMS, -12, 1, -44)
			cell.BackgroundColor3 = Ui.ROW
			cell.BackgroundTransparency = 0.6
			Ui.round(cell, 5)
			cell.Parent = side
			local id = ids[index]
			if id then
				local item = Cosmetics.BY_ID[id]
				local card = SkinCards.item(cell, 1, item, {
					Caption = Cosmetics.RARITIES[item.Rarity].Name,
					Still = true,
					OnClick = if onClick
						then function()
							onClick(id)
						end
						else nil,
				})
				card.Size = UDim2.fromScale(1, 1)
			end
		end
	end

	local function drawSession(session: Session, mine: Progression.State)
		menu.title.Text = "ÉCHANGE AVEC " .. Ui.upper(session.Partner)
		local function toggle(id: string)
			TradeRequest:FireServer("Toggle", id)
		end
		local top = menu.slot(0, 180)
		top.BackgroundTransparency = 1
		drawOffer(top, 0, "TU DONNES", session.Mine, session.MineReady, toggle)
		drawOffer(top, 0.5, "TU REÇOIS", session.Theirs, session.TheirsReady)

		local actions = menu.slot(1, 58)
		actions.BackgroundTransparency = 1
		local _, label = Ui.mainButton(actions, "", UDim2.fromOffset(4, 4), UDim2.new(1, -170, 0, 50), 20, function()
			TradeRequest:FireServer(if session.MineReady then "NotReady" else "Ready", session.Revision)
		end)
		acceptLabel = label
		Ui.button(actions, "Annuler", UDim2.new(1, -150, 0, 4), UDim2.fromOffset(146, 50), Ui.GREY, function()
			TradeRequest:FireServer("Cancel")
		end)

		local choices: { Cosmetics.Item } = {}
		for index = #Cosmetics.RARITY_ORDER, 1, -1 do
			for _, item in Cosmetics.LIST do
				if item.Rarity == Cosmetics.RARITY_ORDER[index] and mine.Owned[item.Id] and Trading.isTradable(item.Id) then
					table.insert(choices, item)
				end
			end
		end
		menu.row(2, if #choices > 0 then "Tes objets : clique pour les ajouter ou les enlever" else "Tu n'as pas encore d'objet de caisse à donner", true)
		if #choices > 0 then
			local grid = SkinCards.grid(menu, 3, #choices, 5, 150)
			for order, item in choices do
				local offered = table.find(session.Mine, item.Id) ~= nil
				local has = table.find(session.PartnerOwned, item.Id) ~= nil
				SkinCards.item(grid, order, item, {
					Caption = if offered then "Sur la table" elseif has then "Déjà à lui" else Cosmetics.RARITIES[item.Rarity].Name,
					CaptionColor = if offered then Ui.GREEN elseif has then Ui.GREY else nil,
					Dark = has,
					Still = true,
					OnClick = if has
						then nil
						else function()
							toggle(item.Id)
						end,
				})
			end
		end
	end

	menu = Ui.menu(gui, {
		Height = 520,
		Width = 900,
		Color = Ui.BLUE,
		OnToggle = function(open)
			if not open then
				TradeMenu.forget()
				if state.Session then
					TradeRequest:FireServer("Cancel")
				end
			end
		end,
	}, function()
		acceptLabel = nil
		if state.Session and Progression.state then
			drawSession(state.Session, Progression.state)
		else
			drawResult()
		end
	end)
	function TradeMenu.close()
		menu.setOpen(false)
	end
	Progression.onChanged(menu.refresh)

	-- Demande reçue, à droite. Mêmes touches que pour les groupes.
	local toast = Ui.panel(gui, UDim2.new(1, -20, 0, 210), UDim2.fromOffset(320, 114), Ui.GREEN)
	toast.Name = "DemandeEchange"
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Visible = false
	Ui.autoScale(toast)
	local toastText = Ui.label(toast, "", UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 48), 18)
	toastText.TextWrapped = true
	local function currentInvite(): Invite?
		if Place.inMatch or state.Session then
			return nil
		end
		for _, invite in state.Invites do
			if now() < invite.ExpiresAt then
				return invite
			end
		end
		return nil
	end
	local function answer(action: string)
		local invite = currentInvite()
		if invite then
			invite.ExpiresAt = 0
			TradeRequest:FireServer(action, invite.Id)
		end
	end
	local yes = Ui.button(toast, "", UDim2.fromOffset(14, 64), UDim2.fromOffset(142, 36), Ui.GREEN, function()
		answer("Accept")
	end)
	local no = Ui.button(toast, "", UDim2.fromOffset(164, 64), UDim2.fromOffset(142, 36), Ui.PINK, function()
		answer("Decline")
	end)
	ContextActionService:BindAction("RepondreEchange", function(_, inputState, input)
		if not currentInvite() then
			return Enum.ContextActionResult.Pass
		end
		if inputState == Enum.UserInputState.Begin then
			local accepts = input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.DPadRight
			answer(if accepts then "Accept" else "Decline")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Y, Enum.KeyCode.N, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadLeft)

	TradeState.OnClientEvent:Connect(function(new: State)
		local started = new.Session ~= nil and state.Session == nil
		state = new
		message = new.Message or (if new.Session then "" else message)
		received = new.Received or (if new.Session then {} else received)
		if new.Received then
			Sounds.play("Countdown", 0.7)
		end
		if started and not menu.isOpen() then
			menu.setOpen(true)
		else
			menu.refresh()
		end
		for _, listener in listeners do
			listener()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local invite = currentInvite()
		toast.Visible = invite ~= nil
		if invite then
			toastText.Text = `{invite.Name} veut échanger avec toi ({math.ceil(invite.ExpiresAt - now())} s)`
			local keyboard = Ui.isKeyboard()
			yes.Text = if keyboard then "Accepter [Y]" else "Accepter"
			no.Text = if keyboard then "Refuser [N]" else "Refuser"
		end
		local session = state.Session
		if session and acceptLabel then
			local lock = math.ceil(session.LockedUntil - now())
			acceptLabel.Text = if #session.Mine + #session.Theirs == 0
				then "POSEZ DES OBJETS"
				elseif session.EndsAt then `ÉCHANGE DANS {math.max(0, math.ceil(session.EndsAt - now()))} s  -  CLIQUE POUR ARRÊTER`
				elseif session.MineReady then "EN ATTENTE DE L'AUTRE JOUEUR"
				elseif lock > 0 then `REGARDE BIEN... {lock}`
				elseif #session.Theirs == 0 then "DONNER SANS RIEN RECEVOIR"
				else "ACCEPTER L'ÉCHANGE"
		end
	end)
end

return TradeMenu
