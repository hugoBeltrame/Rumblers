--!strict
-- L'interface du lobby : barre de boutons, victoires et choix du mode de jeu.
-- Dans la zone d'entraînement et en duel, il ne reste que de petits boutons en haut à gauche.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Progress = require(ReplicatedStorage.Shared.Progress)
local ClientSettings = require(script.Parent.ClientSettings)
local CrateOpening = require(script.Parent.CrateOpening)
local EndScreen = require(script.Parent.EndScreen)
local InventoryMenu = require(script.Parent.InventoryMenu)
local Inspections = require(script.Parent.Inspections)
local NeonFx = require(script.Parent.NeonFx)
local PartyHud = require(script.Parent.PartyHud)
local Place = require(script.Parent.Place)
local Progression = require(script.Parent.Progression)
local QuestMenu = require(script.Parent.QuestMenu)
local RankedHud = require(script.Parent.RankedHud)
local Scoreboard = require(script.Parent.Scoreboard)
local ShopMenu = require(script.Parent.ShopMenu)
local SkinCards = require(script.Parent.SkinCards)
local TradeMenu = require(script.Parent.TradeMenu)
local Ui = require(script.Parent.Ui)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest

local PAGES: { Ui.Page } = {
	{ Id = "Ranked", Title = "RANKED", Icon = "Chef" },
	{ Id = "Duel", Title = "UNRANKED", Icon = "Poing" },
	{ Id = "Bots", Title = "BOTS", Icon = "Bot" },
	{ Id = "Solo", Title = "TRAINING", Icon = "Training" },
}

-- Players : le nombre de bonshommes dessinés sur la carte, un par joueur de l'équipe
local DUELS = {
	{ Title = "1V1", Text = "Seul contre un joueur", Mode = "1V1", Players = 1, Color = Ui.BLUE },
	{ Title = "2V2", Text = "À deux contre deux", Mode = "2V2", Players = 2, Color = Ui.PINK },
	{ Title = "3V3", Text = "À trois contre trois", Mode = "3V3", Players = 3, Color = Ui.PINK },
	{ Title = "4V4", Text = "La grosse bagarre", Mode = "4V4", Players = 4, Color = Ui.BLUE },
}

local PAGE_TITLES = { Ranked = "RANKED", Duel = "UNRANKED", Bots = "BOTS", Solo = "TRAINING" }

local LobbyHud = {}

-- Remplacés dans start
function LobbyHud.togglePlay() end
function LobbyHud.toggleHelp() end

-- Les menus du lobby restent fermés en match, pendant le vote de map et pendant l'ouverture d'une caisse.
local function canOpen(): boolean
	return not Place.inMatch and not RankedHud.voting and not CrateOpening.active
end

function LobbyHud.toggleInventory()
	if canOpen() then
		InventoryMenu.toggle()
	end
end

function LobbyHud.toggleShop()
	if canOpen() then
		ShopMenu.toggle()
	end
end

function LobbyHud.toggleQuests()
	if canOpen() then
		QuestMenu.toggle()
	end
end

function LobbyHud.togglePass()
	if canOpen() then
		QuestMenu.openPass()
	end
end

function LobbyHud.toggleTrade()
	if canOpen() then
		TradeMenu.toggle()
	end
end

function LobbyHud.toggleTraining()
	if canOpen() then
		LobbyRequest:FireServer(if Place.inZone() then "Lobby" else "Training")
	end
end

type NavButton = { Item: TextButton, Label: TextLabel, Title: string, Key: string }

local function navButton(
	parent: Instance,
	icon: string,
	title: string,
	key: string,
	x: number,
	run: () -> ()
): NavButton
	local item = Ui.button(parent, "", UDim2.fromOffset(x, 8), UDim2.fromOffset(118, 84), Ui.BLUE, run)
	local stroke = item:FindFirstChildOfClass("UIStroke")
	if stroke then
		NeonFx.runBorder(stroke, Ui.BLUE, Ui.SKY, 70)
	end
	Ui.icon(item, icon, UDim2.new(0.5, -18, 0, 11), 36, Ui.BLUE)
	local label = Ui.title(item, title, UDim2.fromOffset(0, 53), UDim2.new(1, 0, 0, 22), 16)
	label.TextColor3 = Color3.fromRGB(191, 233, 255)
	return { Item = item, Label = label, Title = title, Key = key }
end

local function statValue(name: string): number
	local stats = Players.LocalPlayer:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value and value:IsA("IntValue") then value.Value else 0
end

function LobbyHud.start(toggleSettings: () -> (), toggleKeys: () -> ())
	local gui = Ui.screen("RumblersLobby", 4)

	-- La barre du bas
	local bar = Instance.new("Frame")
	bar.Name = "Barre"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -16)
	bar.Size = UDim2.fromOffset(1020, 100)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	Ui.autoScale(bar, Vector2.new(1460, 1)) -- laisse la place des pouces sur tablette
	local nav = {
		navButton(bar, "Groupe", "GROUPE", "Groupe", 0, function()
			PartyHud.toggle()
		end),
		navButton(bar, "Echange", "ÉCHANGE", "Echanger", 128, LobbyHud.toggleTrade),
		navButton(bar, "Inventaire", "INVENTAIRE", "Inventaire", 256, LobbyHud.toggleInventory),
		navButton(bar, "Boutique", "BOUTIQUE", "Boutique", 646, LobbyHud.toggleShop),
		navButton(bar, "Chef", "PASSE", "", 774, LobbyHud.togglePass),
		navButton(bar, "Reglages", "RÉGLAGES", "P", 902, toggleSettings),
	}
	local _, playLabel = Ui.mainButton(
		bar,
		"JOUER",
		UDim2.fromOffset(386, 0),
		UDim2.fromOffset(248, 92),
		36,
		function()
			LobbyHud.togglePlay()
		end
	)

	-- Victoires et K.O., en haut à droite
	local stats = Ui.panel(gui, UDim2.new(1, -20, 0, 12), UDim2.fromOffset(270, 42), Ui.PINK)
	stats.AnchorPoint = Vector2.new(1, 0)
	Ui.autoScale(stats)
	Ui.icon(stats, "Victoires", UDim2.fromOffset(14, 9), 24, Ui.ROSE)
	local wins = Ui.label(stats, "", UDim2.fromOffset(46, 0), UDim2.new(0, 116, 1, 0), 18)
	Ui.icon(stats, "KO", UDim2.fromOffset(166, 9), 24, Ui.ROSE)
	local knockOuts = Ui.label(stats, "", UDim2.fromOffset(198, 0), UDim2.new(0, 70, 1, 0), 18)

	-- Niveau, pièces et quêtes, juste en dessous
	local wallet = Ui.button(gui, "", UDim2.new(1, -20, 0, 66), UDim2.fromOffset(270, 92), SkinCards.GOLD, LobbyHud.toggleQuests)
	wallet.Name = "Progression"
	wallet.AnchorPoint = Vector2.new(1, 0)
	Ui.autoScale(wallet)
	local level = Ui.title(wallet, "", UDim2.fromOffset(14, 6), UDim2.fromOffset(120, 28), 18)
	level.TextXAlignment = Enum.TextXAlignment.Left
	Ui.icon(wallet, "Piece", UDim2.fromOffset(150, 9), 22, SkinCards.GOLD)
	local coins = Ui.label(wallet, "", UDim2.fromOffset(180, 6), UDim2.fromOffset(84, 28), 20)
	coins.FontFace = Ui.NUMBER_FONT
	coins.TextColor3 = SkinCards.GOLD
	local xpFill = Ui.bar(wallet, UDim2.fromOffset(14, 38), UDim2.fromOffset(242, 10), 0, Ui.PINK)
	local questLabel = Ui.label(wallet, "", UDim2.fromOffset(14, 56), UDim2.fromOffset(242, 26), 16)
	local function drawWallet()
		local state = Progression.state
		if state then
			level.Text = `NIVEAU {state.Level}`
			coins.Text = tostring(state.Coins)
			xpFill.Size = UDim2.fromScale(math.min(1, state.Xp / Progress.xpNeeded(state.Level)), 1)
		end
	end
	Progression.onChanged(drawWallet)
	drawWallet()

	-- Petits boutons hors du lobby
	local small = Instance.new("Frame")
	small.Position = UDim2.fromOffset(20, 64)
	small.Size = UDim2.fromOffset(300, 44)
	small.BackgroundTransparency = 1
	small.Parent = gui
	Ui.autoScale(small)
	local function smallButton(icon: string, run: () -> ()): (TextButton, TextLabel)
		local item = Ui.button(small, "", UDim2.new(), UDim2.fromOffset(44, 44), Ui.BLUE, run)
		Ui.icon(item, icon, UDim2.fromOffset(9, 9), 26, Ui.SKY)
		local label = Ui.title(item, "", UDim2.fromOffset(40, 0), UDim2.new(0, 32, 1, 0), 14)
		label.TextColor3 = Ui.SKY
		return item, label
	end
	local backButton, backLabel = smallButton("Lobby", LobbyHud.toggleTraining)
	local partyButton, partyLabel = smallButton("Groupe", function()
		PartyHud.toggle()
	end)
	local settingsButton, settingsLabel = smallButton("Reglages", toggleSettings)
	local boardButton = smallButton("Quetes", Scoreboard.toggle) -- le tableau des scores, sur téléphone

	-- Choix du mode
	local play: Ui.Menu
	local function go(action: string, mode: string?)
		play.setOpen(false)
		LobbyRequest:FireServer(action, mode)
	end
	local function drawPlay()
		play.title.Text = `JOUER  /  {PAGE_TITLES[play.page]}`
		if PartyHud.size() > 1 then
			local note = if PartyHud.isLeader()
				then "Tout ton groupe part avec toi"
				else "Le match part quand le chef de ton groupe est là aussi"
			play.row(0, note, true)
		elseif play.page == "Bots" then
			play.row(0, "Le match part tout de suite, sans attendre personne", true)
		elseif play.page == "Duel" then
			play.row(0, "S'il manque du monde, des bots arrivent après 2 minutes", true)
		end
		if play.page == "Ranked" then
			RankedHud.drawPage(play, function()
				play.setOpen(false)
			end)
			return
		elseif play.page == "Duel" or play.page == "Bots" then
			local bots = play.page == "Bots"
			local cards = play.cards(1, 272)
			for index, duel in DUELS do
				local text = if not bots then duel.Text elseif index == 1 then "Seul contre un bot" else "Des bots complètent les équipes"
				Ui.card(cards, index, duel.Title, text, "Joueur", duel.Color, function()
					go("Duel", if bots then `BOTS_{duel.Mode}` else duel.Mode)
				end, duel.Players)
			end
			return
		end
		local cards = play.cards(1, 272)
		if Place.inZone() then
			Ui.card(cards, 1, "LOBBY", "Retourner au lobby", "Lobby", Ui.BLUE, function()
				go("Lobby")
			end)
		else
			Ui.card(cards, 1, "TRAINING", "La zone d'entraînement", "Training", Ui.BLUE, function()
				go("Training")
			end)
		end
		Ui.card(cards, 2, "TUTORIEL", "Tous les coups en une minute", "Quetes", Ui.BLUE, function()
			play.setOpen(false)
			ReplicatedStorage.Remotes.Tutorial:FireServer("Start")
		end)
	end
	play = Ui.menu(gui, { Height = 520, Pages = PAGES, Color = Ui.PINK, Width = 640 }, drawPlay)
	RankedHud.onChanged(play.refresh)
	Progression.onChanged(function()
		if play.page == "Ranked" then
			play.refresh()
		end
	end)
	function LobbyHud.togglePlay()
		if play.isOpen() or canOpen() then
			play.toggle()
		end
	end
	function LobbyHud.toggleHelp()
		if canOpen() then
			toggleKeys()
		end
	end

	RunService.RenderStepped:Connect(function()
		local match, zone = Place.inMatch, Place.inZone()
		local lobby = not match and not zone
		local keyboard = Ui.isKeyboard()
		if match or RankedHud.voting then
			play.setOpen(false)
			InventoryMenu.close()
			ShopMenu.close()
			QuestMenu.close()
			TradeMenu.close()
			CrateOpening.stop()
		end
		bar.Visible = lobby and not Inspections.active -- le bouton JOUER cacherait les gants
		stats.Visible = lobby
		wallet.Visible = lobby
		small.Visible = zone or (match and Ui.isTouch() and not EndScreen.visible)

		local function keyOf(action: string): string
			return if action == "P" then "P" else ClientSettings.keyName(action)
		end
		if lobby then
			for _, button in nav do
				button.Label.Text = if keyboard and button.Key ~= "" then `{button.Title} [{keyOf(button.Key)}]` else button.Title
			end
			playLabel.Text = if keyboard then `JOUER [{keyOf("Jouer")}]` else "JOUER"
			local count = statValue("Victoires")
			wins.Text = `{count} {if count > 1 then "victoires" else "victoire"}`
			knockOuts.Text = `{statValue("KO")} K.O.`
			local ready, pass = QuestMenu.ready(), QuestMenu.passReady()
			local questKey = if keyboard then ` [{keyOf("Quetes")}]` else ""
			questLabel.Text = if ready > 0 then `Quête finie, à récupérer !{questKey}` elseif pass > 0 then `Passe : {pass} à récupérer !{questKey}` else `Quêtes et passe{questKey}`
			questLabel.TextColor3 = if ready + pass > 0 then Ui.GREEN else Ui.SKY
		elseif small.Visible then
			backButton.Visible = zone
			partyButton.Visible = zone
			boardButton.Visible = match
			boardButton.Position = UDim2.fromOffset(54, 0)
			local width = if keyboard then 78 else 44
			for index, item in { backButton, partyButton, settingsButton } do
				item.Size = UDim2.fromOffset(width, 44)
				item.Position = UDim2.fromOffset(if zone then (index - 1) * (width + 10) else 0, 0)
			end
			backLabel.Text = if keyboard then keyOf("Training") else ""
			partyLabel.Text = if keyboard then keyOf("Groupe") else ""
			settingsLabel.Text = if keyboard then "P" else ""
		end
	end)
	InventoryMenu.start(gui)
	ShopMenu.start(gui)
	QuestMenu.start(gui)
	TradeMenu.start(gui)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return LobbyHud
