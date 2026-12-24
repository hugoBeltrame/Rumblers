--!strict
-- L'interface du mode ranked : la page du menu JOUER, la recherche d'adversaire et le vote de map.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Maps = require(ReplicatedStorage.Shared.Maps)
local Config = require(ReplicatedStorage.Shared.Config)
local Ranks = require(ReplicatedStorage.Shared.Ranks)

local NeonFx = require(script.Parent.NeonFx)
local Progression = require(script.Parent.Progression)
local QuestMenu = require(script.Parent.QuestMenu)
local RankBadge = require(script.Parent.RankBadge)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest
local RankedState = ReplicatedStorage.Remotes.RankedState

local GOLD = Color3.fromRGB(255, 214, 90)
local WHITE = Color3.new(1, 1, 1)
local MESSAGE_TIME = 4
local TURN_TIME = 24 -- secondes pour faire le tour d'une map pendant le vote
local KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 } :: { [Enum.KeyCode]: number }

type Card = { Id: number, Name: string, Points: number, Place: number? }
type State = {
	Kind: "Queue" | "Vote" | "None",
	Message: string?,
	-- Queue
	Mode: string?,
	Since: number?,
	Count: number?,
	-- Vote
	Maps: { string }?,
	Votes: { [string]: number }?,
	Mine: string?,
	EndsAt: number?,
	Teams: { { Card } }?,
	Chosen: string?,
}
type MapCard = {
	Button: TextButton,
	Stroke: UIStroke,
	Camera: Camera,
	Distance: number,
	Votes: TextLabel,
	Map: string,
}

local RankedHud = {
	voting = false, -- le reste du lobby se ferme
}
local state: State = { Kind = "None" }
local changed: () -> () = function() end

local function now(): number
	return Workspace:GetServerTimeNow()
end

function RankedHud.onChanged(listener: () -> ())
	changed = listener
end

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, math.floor(seconds % 60))
end

-- « Le rang actuel », en haut de la page
local function drawRank(menu: Ui.Menu)
	local progress = Progression.state
	local points = if progress then progress.Points else 0
	local place = if progress then progress.Place else nil
	local rank = Ranks.of(points)
	local frame = menu.slot(1, 98)
	frame.BackgroundColor3 = Ui.ROW
	frame.BackgroundTransparency = 0.35
	Ui.round(frame, 5)
	RankBadge.create(frame, UDim2.fromOffset(14, 9), 80, points, place)
	local name = Ui.title(frame, Ui.upper(Ranks.title(points, place)), UDim2.fromOffset(110, 8), UDim2.new(1, -250, 0, 38), 30)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = WHITE
	Ui.glowText(name, rank.Tier.Color, 3)
	local total = Ui.label(frame, `{points} points`, UDim2.new(1, -146, 0, 10), UDim2.fromOffset(130, 30), 20)
	total.FontFace = Ui.NUMBER_FONT
	total.TextXAlignment = Enum.TextXAlignment.Right
	total.TextColor3 = rank.Tier.Light
	Ui.bar(frame, UDim2.fromOffset(110, 52), UDim2.new(1, -126, 0, 10), rank.Progress, rank.Tier.Color)
	local text = if place
		then "Tu es dans le top 3 du jeu"
		elseif rank.Division == 0 then "Entre dans le top 3 : gagne le plus de points"
		else `Encore {rank.Missing} points avant {Ranks.of(points + rank.Missing).Name}`
	Ui.label(frame, text, UDim2.fromOffset(110, 66), UDim2.new(1, -260, 0, 24), 16).TextColor3 = Ui.SKY
	if progress then
		local record = Ui.label(frame, `{progress.RankedWins} V  /  {progress.RankedLosses} D`, UDim2.new(1, -146, 0, 66), UDim2.fromOffset(130, 24), 16)
		record.TextXAlignment = Enum.TextXAlignment.Right
	end
end

local function drawTop(menu: Ui.Menu)
	local top = if Progression.state then Progression.state.Top else {}
	local frame = menu.slot(3, 58)
	frame.BackgroundTransparency = 1
	for place = 1, Ranks.TOP do
		local score = top[place]
		local cell = Instance.new("Frame")
		cell.Position = UDim2.new((place - 1) / 3, if place == 1 then 0 else 4, 0, 0)
		cell.Size = UDim2.new(1 / 3, -6, 1, 0)
		Ui.neon(cell, if score then GOLD else Ui.GREY, 5)
		cell.Parent = frame
		RankBadge.create(cell, UDim2.fromOffset(8, 9), 40, Ranks.DIVINE, place)
		local name = Ui.label(cell, if score then score.Name else "Place libre", UDim2.fromOffset(56, 7), UDim2.new(1, -62, 0, 24), 17)
		name.TextColor3 = if score then WHITE else Ui.SKY
		local points = Ui.label(cell, if score then `{score.Points} points` else "Sois Divin", UDim2.fromOffset(56, 29), UDim2.new(1, -62, 0, 20), 14)
		points.TextColor3 = if score then GOLD else Ui.GREY
	end
end

-- Tous les rangs, du plus bas au plus haut. Le sien est allumé.
local function drawLadder(menu: Ui.Menu)
	local current = Ranks.of(if Progression.state then Progression.state.Points else 0).Index
	local frame = menu.slot(4, 82)
	frame.BackgroundTransparency = 1
	for index, tier in Ranks.TIERS do
		local cell = Instance.new("Frame")
		cell.Position = UDim2.fromScale((index - 1) / #Ranks.TIERS, 0)
		cell.Size = UDim2.fromScale(1 / #Ranks.TIERS, 1)
		cell.BackgroundColor3 = tier.Color
		cell.BackgroundTransparency = if index == current then 0.6 else 1
		cell.BorderSizePixel = 0
		Ui.round(cell, 5)
		cell.Parent = frame
		-- Le premier palier du rang, pour montrer son écusson
		local points = (index - 1) * Ranks.DIVISIONS * Ranks.DIVISION
		RankBadge.create(cell, UDim2.new(0.5, -21, 0, 8), 42, points)
		local name = Ui.label(cell, tier.Name, UDim2.fromOffset(0, 53), UDim2.new(1, 0, 0, 22), 14)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextColor3 = if index == current then WHITE else tier.Light
	end
end

-- La page RANKED du menu JOUER. `close` ferme le menu.
function RankedHud.drawPage(menu: Ui.Menu, close: () -> ())
	drawRank(menu)
	if state.Kind == "Queue" then
		local frame = menu.slot(2, 128)
		Ui.neon(frame, Ui.PINK, 5)
		local title = Ui.title(frame, `RECHERCHE {state.Mode} EN COURS`, UDim2.fromOffset(0, 18), UDim2.new(1, 0, 0, 36), 24)
		title.TextColor3 = WHITE
		Ui.button(frame, "Annuler", UDim2.new(0.5, -80, 0, 70), UDim2.fromOffset(160, 40), Ui.PINK, function()
			LobbyRequest:FireServer("LeaveRanked")
		end)
	elseif Progression.state and Progression.state.Matches < Config.Ranked.MatchesNeeded then
		-- Pas encore débloqué : une case par partie à jouer
		local needed, played = Config.Ranked.MatchesNeeded, Progression.state.Matches
		local frame = menu.slot(2, 128)
		Ui.neon(frame, Ui.PINK, 5)
		local title = Ui.title(frame, `JOUE {needed} PARTIES POUR DÉBLOQUER`, UDim2.fromOffset(0, 14), UDim2.new(1, 0, 0, 34), 24)
		title.TextColor3 = WHITE
		for index = 1, needed do
			local cell = Instance.new("Frame")
			cell.Position = UDim2.new(0.5, (index - 1 - needed / 2) * 74 + 4, 0, 56)
			cell.Size = UDim2.fromOffset(66, 14)
			cell.BackgroundColor3 = if index <= played then Ui.PINK else Ui.GREY
			cell.BorderSizePixel = 0
			Ui.round(cell, 4)
			cell.Parent = frame
		end
		local note = Ui.label(frame, `{played} / {needed}   Les parties UNRANKED et BOTS comptent`, UDim2.fromOffset(0, 82), UDim2.new(1, 0, 0, 28), 17)
		note.TextXAlignment = Enum.TextXAlignment.Center
		note.TextColor3 = Ui.SKY
	else
		local cards = menu.cards(2, 128)
		local function search(mode: string)
			close()
			LobbyRequest:FireServer("Ranked", mode)
		end
		Ui.card(cards, 1, "1V1", "Seul, pour le rang", "Joueur", Ui.BLUE, function()
			search("1V1")
		end, 1)
		Ui.card(cards, 2, "2V2", "À deux, ou avec un allié trouvé", "Joueur", Ui.PINK, function()
			search("2V2")
		end, 2)
	end
	drawTop(menu)
	drawLadder(menu)
end

-- Le petit panneau de recherche, en haut de l'écran. Sert aussi à dire pourquoi une recherche s'est arrêtée.
-- Renvoie ce qu'il faut faire quand l'état change, et à chaque image.
local function createSearch(gui: ScreenGui): ((new: State) -> (), () -> ())
	local panel = Ui.panel(gui, UDim2.new(0.5, 0, 0, 14), UDim2.fromOffset(420, 62), Ui.PINK)
	panel.Name = "Recherche"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	Ui.autoScale(panel)
	local title = Ui.title(panel, "", UDim2.fromOffset(18, 7), UDim2.new(1, -76, 0, 26), 18)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = WHITE
	local text = Ui.label(panel, "", UDim2.fromOffset(18, 33), UDim2.new(1, -76, 0, 22), 16)
	text.TextColor3 = Ui.SKY
	local cross = Ui.button(panel, "", UDim2.new(1, -50, 0, 12), UDim2.fromOffset(38, 38), Ui.PINK, function()
		LobbyRequest:FireServer("LeaveRanked")
	end)
	Ui.icon(cross, "Fermer", UDim2.fromOffset(8, 8), 22, Ui.ROSE)

	local messageUntil = 0
	local function onState(new: State)
		if new.Message then
			messageUntil = os.clock() + MESSAGE_TIME
			title.Text = "RANKED"
			text.Text = new.Message
		elseif new.Kind ~= "None" then
			messageUntil = 0
		end
	end
	return onState, function()
		local searching = state.Kind == "Queue"
		local message = os.clock() < messageUntil
		panel.Visible = searching or message
		cross.Visible = searching
		if searching and not message then
			local count = state.Count or 1
			title.Text = `RECHERCHE {state.Mode} RANKED`
			text.Text =
				`{clock(math.max(0, now() - (state.Since or 0)))}   {count} {if count > 1 then "joueurs" else "joueur"} dans la file`
		end
	end
end

-- Une carte du vote : la map qui tourne en 3D, son nom et ses votes
local function createMapCard(parent: Instance, index: number, map: string, onClick: () -> ()): MapCard
	local info = Maps[map] or { Title = Ui.upper(map), Text = "" }
	local color = if index == 2 then Ui.PINK else Ui.BLUE
	local button = Ui.button(parent, "", UDim2.fromOffset((index - 1) * 300, 150), UDim2.fromOffset(284, 262), color, onClick)
	local view = Instance.new("ViewportFrame")
	view.Position = UDim2.fromOffset(6, 6)
	view.Size = UDim2.new(1, -12, 0, 170)
	view.BackgroundColor3 = Color3.fromRGB(14, 16, 44)
	view.Ambient = Color3.fromRGB(150, 150, 185)
	view.LightColor = Color3.fromRGB(255, 245, 235)
	view.LightDirection = Vector3.new(-0.6, -1, -0.4)
	Ui.round(view, 4)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = view
	view.CurrentCamera = camera
	local distance = 180
	local previews = ReplicatedStorage:FindFirstChild("ApercusMaps")
	local preview = previews and previews:FindFirstChild(map)
	if preview then
		local copy = preview:Clone()
		local ground = copy:FindFirstChild("Sol")
		if ground and ground:IsA("BasePart") then
			ground.Color = Color3.fromRGB(38, 46, 96)
			distance = math.max(ground.Size.X, ground.Size.Z) * 1.45
		end
		copy.Parent = view
	end
	view.Parent = button
	local title = Ui.title(button, `{index}. {info.Title}`, UDim2.fromOffset(14, 182), UDim2.new(1, -28, 0, 30), 22)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = WHITE
	local text = Ui.label(button, info.Text, UDim2.fromOffset(14, 212), UDim2.new(1, -28, 0, 20), 15)
	text.TextColor3 = Ui.SKY
	local votes = Ui.label(button, "", UDim2.fromOffset(14, 233), UDim2.new(1, -28, 0, 22), 16)
	votes.TextColor3 = GOLD
	return {
		Button = button,
		Stroke = button:FindFirstChildOfClass("UIStroke") :: UIStroke,
		Camera = camera,
		Distance = distance,
		Votes = votes,
		Map = map,
	}
end

local function createVote(gui: ScreenGui): ((new: State) -> (), () -> ())
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Vote"
	Ui.cover(backdrop)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 7, 24)
	backdrop.BackgroundTransparency = 0.12
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Modal = true -- libère la souris
	backdrop.Visible = false
	backdrop.Parent = gui
	local lights = NeonFx.backdrop(backdrop, Ui.PINK, Ui.BLUE)
	local content = Instance.new("Frame")
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(884, 470)
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = backdrop
	Ui.autoScale(content, Vector2.new(924, 490))
	local title = Ui.title(content, "", UDim2.fromOffset(0, 0), UDim2.fromOffset(884, 50), 38)
	title.TextColor3 = WHITE
	Ui.glowText(title, Ui.PINK, 4)
	local timer = Ui.title(content, "", UDim2.fromOffset(0, 424), UDim2.fromOffset(884, 34), 24)
	timer.TextColor3 = Ui.SKY

	local teams = Instance.new("Frame")
	teams.Position = UDim2.fromOffset(0, 62)
	teams.Size = UDim2.fromOffset(884, 74)
	teams.BackgroundTransparency = 1
	teams.Parent = content
	local versus = Ui.title(content, "VS", UDim2.fromOffset(392, 62), UDim2.fromOffset(100, 74), 34)
	versus.TextColor3 = WHITE

	local cards: { MapCard } = {}
	local shown = "" -- le vote affiché
	local lastCount = 0

	local function drawTeams(list: { { Card } })
		teams:ClearAllChildren()
		-- Son équipe est toujours à gauche, en bleu
		local mine = 1
		for _, card in list[2] do
			mine = if card.Id == Players.LocalPlayer.UserId then 2 else mine
		end
		for team, players in list do
			local left = team == mine
			local shownPlayers: { Card } = if #players > 0
				then players
				else { { Id = 0, Name = "Bot (test)", Points = 0 } }
			local width = 384 / #shownPlayers
			for index, card in shownPlayers do
				local cell = Instance.new("Frame")
				cell.Position = UDim2.fromOffset((if left then 0 else 500) + (index - 1) * width, 0)
				cell.Size = UDim2.new(0, width - 8, 1, 0)
				Ui.neon(cell, if left then Ui.BLUE else Ui.PINK, 5)
				cell.Parent = teams
				RankBadge.create(cell, UDim2.fromOffset(10, 10), 54, card.Points, card.Place)
				Ui.label(cell, card.Name, UDim2.fromOffset(74, 12), UDim2.new(1, -82, 0, 26), 19)
				local rank = Ui.label(cell, Ranks.title(card.Points, card.Place), UDim2.fromOffset(74, 38), UDim2.new(1, -82, 0, 22), 16)
				rank.TextColor3 = RankBadge.color(card.Points, card.Place)
			end
		end
	end

	local function vote(index: number)
		local card = cards[index]
		if card and not state.Chosen then
			LobbyRequest:FireServer("Vote", card.Map)
		end
	end

	local function draw()
		local maps = state.Maps or {}
		local key = table.concat(maps, " ")
		if not backdrop.Visible or shown ~= key then
			shown = key
			for _, card in cards do
				card.Button:Destroy()
			end
			cards = {}
			local shift = (884 - (#maps * 300 - 16)) / 2
			for index, map in maps do
				local card = createMapCard(content, index, map, function()
					vote(index)
				end)
				local place = card.Button.Position + UDim2.fromOffset(shift, 0)
				card.Button.Position = place
				if not NeonFx.isCalm() then
					card.Button.Position = place + UDim2.fromOffset(0, 300)
					local tween = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, index * 0.08)
					TweenService:Create(card.Button, tween, { Position = place }):Play()
				end
				cards[index] = card
			end
			drawTeams(state.Teams or { {}, {} })
			backdrop.Visible = true
			lights.setOpen(true)
			lastCount = 0
			Sounds.play("MenuOpen")
		end
		local chosen = state.Chosen
		title.Text = if chosen then `MAP CHOISIE : {(Maps[chosen] or { Title = Ui.upper(chosen) }).Title}` else "VOTE POUR LA MAP"
		for _, card in cards do
			local count = (state.Votes or {})[card.Map] or 0
			local lit = if chosen then card.Map == chosen else card.Map == state.Mine
			card.Votes.Text = if count == 0 then "" elseif count == 1 then "1 vote" else `{count} votes`
			card.Stroke.Color = if lit then GOLD elseif card == cards[2] then Ui.PINK else Ui.BLUE
			card.Stroke.Thickness = if lit then 5 else 2
			card.Button.BackgroundTransparency = if chosen and not lit then 0.7 else 0.14
			local view = card.Button:FindFirstChildOfClass("ViewportFrame")
			if view then
				view.ImageTransparency = if chosen and not lit then 0.7 else 0
			end
		end
		if chosen then
			Sounds.play("RoundStart")
		end
	end

	local function onState(new: State)
		if new.Kind == "Vote" then
			draw()
		elseif backdrop.Visible then
			backdrop.Visible = false
			lights.setOpen(false)
			shown = ""
		end
	end
	UserInputService.InputBegan:Connect(function(input)
		local index = KEYS[input.KeyCode]
		if backdrop.Visible and index then
			vote(index)
		end
	end)

	return onState, function()
		if not backdrop.Visible then
			return
		end
		local angle = os.clock() / TURN_TIME * 2 * math.pi
		for _, card in cards do
			local position = Vector3.new(math.sin(angle) * 0.8, 0.62, math.cos(angle) * 0.8) * card.Distance
			card.Camera.CFrame = CFrame.lookAt(position, Vector3.new(0, 4, 0))
		end
		local left = math.max(0, math.ceil((state.EndsAt or 0) - now()))
		timer.Text = if state.Chosen
			then "Le match va commencer"
			else `{left} s   {if Ui.isKeyboard() then "clique ou appuie sur 1, 2, 3" else "touche une map"}`
		if left ~= lastCount and left <= 3 and left > 0 and not state.Chosen then
			Sounds.play("Countdown")
		end
		lastCount = left
	end
end

function RankedHud.start()
	local gui = Ui.screen("RumblersRanked", 8)
	local onSearch, updateSearch = createSearch(gui)
	local onVote, updateVote = createVote(gui)
	RankedState.OnClientEvent:Connect(function(new: State)
		local before = state.Kind
		state = new
		RankedHud.voting = new.Kind == "Vote"
		onSearch(new)
		onVote(new)
		if before ~= new.Kind then
			changed()
		end
	end)
	RunService.RenderStepped:Connect(function()
		updateSearch()
		updateVote()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return RankedHud
