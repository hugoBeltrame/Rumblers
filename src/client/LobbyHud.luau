--!strict
-- L'interface du lobby : barre de boutons, victoires, choix du mode de jeu et liste des commandes.
-- Dans la zone d'entraînement et en duel, il ne reste que de petits boutons en haut à gauche.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClientSettings = require(script.Parent.ClientSettings)
local EndScreen = require(script.Parent.EndScreen)
local PartyHud = require(script.Parent.PartyHud)
local Place = require(script.Parent.Place)
local Ui = require(script.Parent.Ui)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest

local MODES = {
	{ Title = "1 contre 1", Mode = "1V1" },
	{ Title = "2 contre 2", Mode = "2V2" },
	{ Title = "3 contre 3", Mode = "3V3" },
	{ Title = "4 contre 4", Mode = "4V4" },
	{ Title = "Contre des bots", Mode = "BOTS" },
}

-- « {Kick} » est remplacé par la touche choisie par le joueur.
local HELP = {
	{ "Coup de poing", "{Poing}", "Poing" },
	{ "Coup de poing chargé", "maintenir {Poing}", "maintenir Poing" },
	{ "Garde", "maintenir {Garde}", "maintenir Garde" },
	{ "Frontkick", "{Kick}", "Kick" },
	{ "Impact au sol", "{Kick} en l'air", "Kick en l'air" },
	{ "Dash", "{Esquive}", "Dash" },
	{ "Glissade", "{Accroupi}", "Glisse" },
	{ "Double saut", "Espace en l'air", "Saut en l'air" },
	{ "Courir sur un mur", "Espace près du mur", "Saut près du mur" },
	{ "Barre ou tyrolienne", "Espace à côté", "Saut à côté" },
}

local LobbyHud = {}

-- Remplacés dans start
function LobbyHud.togglePlay() end
function LobbyHud.toggleHelp() end

function LobbyHud.toggleTraining()
	if not Place.inMatch then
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
	local item = Ui.button(parent, "", UDim2.fromOffset(x, 8), UDim2.fromOffset(108, 84), Ui.BLUE, run)
	Ui.icon(item, icon, UDim2.new(0.5, -18, 0, 11), 36, Ui.BLUE)
	local label = Ui.title(item, title, UDim2.fromOffset(0, 53), UDim2.new(1, 0, 0, 22), 13)
	label.TextColor3 = Color3.fromRGB(191, 233, 255)
	return { Item = item, Label = label, Title = title, Key = key }
end

local function statValue(name: string): number
	local stats = Players.LocalPlayer:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value and value:IsA("IntValue") then value.Value else 0
end

function LobbyHud.start(toggleSettings: () -> ())
	local gui = Ui.screen("RumblersLobby", 4)

	-- La barre du bas
	local bar = Instance.new("Frame")
	bar.Name = "Barre"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -16)
	bar.Size = UDim2.fromOffset(712, 100)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	Ui.autoScale(bar)
	local nav = {
		navButton(bar, "Training", "TRAINING", "Training", 0, function()
			LobbyHud.toggleTraining()
		end),
		navButton(bar, "Groupe", "GROUPE", "Groupe", 120, function()
			PartyHud.toggle()
		end),
		navButton(bar, "Commandes", "TOUCHES", "Touches", 484, function()
			LobbyHud.toggleHelp()
		end),
		navButton(bar, "Reglages", "RÉGLAGES", "P", 604, toggleSettings),
	}
	local _, playLabel = Ui.mainButton(
		bar,
		"JOUER",
		UDim2.fromOffset(244, 0),
		UDim2.fromOffset(224, 92),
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

	-- Choix du mode
	local play: Ui.Menu
	local function go(action: string, mode: string?)
		play.setOpen(false)
		LobbyRequest:FireServer(action, mode)
	end
	local function drawPlay()
		if not play.isOpen() then
			return
		end
		play.clear()
		play.title.Text = "JOUER"
		if PartyHud.size() > 1 then
			local note = if PartyHud.isLeader()
				then "Tout ton groupe part avec toi"
				else "Le duel part quand le chef de ton groupe est là aussi"
			play.row(0, note, true)
		end
		local place, size = UDim2.new(1, -138, 0, 6), UDim2.fromOffset(130, 34)
		for index, mode in MODES do
			Ui.button(play.row(index, mode.Title), "Y aller", place, size, Ui.PINK, function()
				go("Duel", mode.Mode)
			end)
		end
		if not Place.inZone() then
			Ui.button(play.row(10, "Zone d'entraînement"), "Y aller", place, size, Ui.BLUE, function()
				go("Training")
			end)
		end
	end
	play = Ui.menu(gui, 480, 0, drawPlay)
	function LobbyHud.togglePlay()
		if play.isOpen() or not Place.inMatch then
			play.toggle()
		end
	end

	-- Les commandes
	local help: Ui.Menu
	help = Ui.menu(gui, 500, 0, function(open)
		if not open then
			return
		end
		help.clear()
		help.title.Text = "TOUCHES"
		for index, line in HELP do
			local text = if Ui.isTouch()
				then line[3]
				else string.gsub(line[2], "{(%a+)}", function(action: string)
					return ClientSettings.keyName(action)
				end)
			local value = Ui.label(
				help.row(index, line[1]),
				text,
				UDim2.new(0.45, 0, 0, 0),
				UDim2.new(0.55, -14, 1, 0),
				18
			)
			value.TextXAlignment = Enum.TextXAlignment.Right
			value.TextColor3 = Ui.SKY
		end
	end)
	function LobbyHud.toggleHelp()
		if help.isOpen() or not Place.inMatch then
			help.toggle()
		end
	end

	RunService.RenderStepped:Connect(function()
		local match, zone = Place.inMatch, Place.inZone()
		local lobby = not match and not zone
		local keyboard = Ui.isKeyboard()
		if match then
			play.setOpen(false)
			help.setOpen(false)
		end
		bar.Visible = lobby
		stats.Visible = lobby
		small.Visible = zone or (match and Ui.isTouch() and not EndScreen.visible)

		local function keyOf(action: string): string
			return if action == "P" then "P" else ClientSettings.keyName(action)
		end
		if lobby then
			for _, button in nav do
				button.Label.Text = if keyboard then `{button.Title} [{keyOf(button.Key)}]` else button.Title
			end
			playLabel.Text = if keyboard then `JOUER [{keyOf("Jouer")}]` else "JOUER"
			local count = statValue("Victoires")
			wins.Text = `{count} {if count > 1 then "victoires" else "victoire"}`
			knockOuts.Text = `{statValue("KO")} K.O.`
		elseif small.Visible then
			backButton.Visible = zone
			partyButton.Visible = zone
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
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return LobbyHud
