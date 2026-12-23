--!strict
-- L'écran de fin d'un duel : résultat, statistiques, « Rejouer » et « Lobby ».

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Ranks = require(ReplicatedStorage.Shared.Ranks)

local NeonFx = require(script.Parent.NeonFx)
local QuestMenu = require(script.Parent.QuestMenu)
local RankBadge = require(script.Parent.RankBadge)
local Ui = require(script.Parent.Ui)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest

local SHOW_DELAY = 1.2 -- laisse voir le dernier K.O.
local COUNT_TIME = 0.9 -- les chiffres montent pendant ce temps
local GOLD = Color3.fromRGB(255, 214, 90)
local PURPLE = Color3.fromRGB(150, 70, 255)

export type State = {
	-- Travel : on change de serveur. Waiting : le serveur du match attend les joueurs.
	Phase: "None" | "Travel" | "Waiting" | "Countdown" | "Fight" | "RoundEnd" | "MatchEnd",
	Home: boolean?, -- Travel : vers le lobby
	Ready: number?,
	Expected: number?,
	YourScore: number?,
	TheirScore: number?,
	YourTeam: number?,
	YourName: string?,
	TheirName: string?,
	KnockOuts: number?,
	Damage: number?,
	Duration: number?,
	EndsAt: number?,
	Winner: number?,
	Reward: { Coins: number, Xp: number, Levels: { number } }?,
	Rank: { Before: number, After: number }?, -- seulement en ranked
}

local EndScreen = {
	visible = false, -- le reste de l'interface se cache derrière
}

-- Remplacés dans start
function EndScreen.show(_state: State) end
function EndScreen.hide() end

local function createStat(parent: Instance, name: string, x: number): TextLabel
	local box = Instance.new("Frame")
	box.Position = UDim2.fromOffset(x, 230)
	box.Size = UDim2.fromOffset(140, 74)
	box.BackgroundColor3 = Ui.INK
	box.BackgroundTransparency = 0.14
	box.BorderSizePixel = 0
	Ui.round(box, 4)
	box.Parent = parent
	local line = Instance.new("Frame")
	line.Position = UDim2.new(0, 0, 1, -3)
	line.Size = UDim2.new(1, 0, 0, 3)
	line.BackgroundColor3 = Ui.BLUE
	line.BorderSizePixel = 0
	line.Parent = box
	local title = Ui.label(box, name, UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 24), 17)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextColor3 = Ui.SKY
	return Ui.title(box, "", UDim2.fromOffset(0, 30), UDim2.new(1, 0, 0, 36), 27)
end

function EndScreen.start()
	local gui = Ui.screen("RumblersEnd", 7)
	local backdrop = Instance.new("TextButton")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 7, 24)
	backdrop.BackgroundTransparency = 0.25
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Modal = true -- libère la souris
	backdrop.Visible = false
	backdrop.Parent = gui
	local show = NeonFx.backdrop(backdrop, Ui.BLUE, GOLD)

	local content = Instance.new("Frame")
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(900, 480)
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = backdrop
	Ui.autoScale(content, Vector2.new(900, 600))

	local title = Ui.title(content, "", UDim2.fromOffset(0, 0), UDim2.fromOffset(900, 120), 100)
	title.TextColor3 = Color3.new(1, 1, 1)
	local glow = Ui.glowText(title, Ui.BLUE, 5)
	local pop = Instance.new("UIScale")
	pop.Parent = title
	local yourName = Ui.label(content, "", UDim2.fromOffset(60, 140), UDim2.fromOffset(280, 60), 24)
	yourName.TextXAlignment = Enum.TextXAlignment.Right
	yourName.TextColor3 = Ui.SKY
	local score = Ui.title(content, "", UDim2.fromOffset(350, 140), UDim2.fromOffset(200, 60), 52)
	local theirName = Ui.label(content, "", UDim2.fromOffset(560, 140), UDim2.fromOffset(280, 60), 24)
	theirName.TextColor3 = Ui.ROSE

	local knockOuts = createStat(content, "K.O.", 226)
	local damage = createStat(content, "Dégâts", 380)
	local duration = createStat(content, "Durée", 534)

	-- Ce que le match a rapporté
	local reward = Ui.title(content, "", UDim2.fromOffset(0, 412), UDim2.fromOffset(900, 30), 24)
	reward.TextColor3 = GOLD

	local chosen: string? = nil
	local replay: TextButton
	local lobby: TextButton
	local function choose(action: "Replay" | "Lobby")
		if not chosen then
			chosen = if action == "Replay" then "Tu rejoues" else "Retour au lobby"
			replay.Visible = false
			lobby.Visible = false
			GuiService.SelectedObject = nil
			LobbyRequest:FireServer(action)
		end
	end
	replay = Ui.mainButton(
		content,
		"REJOUER",
		UDim2.fromOffset(238, 330),
		UDim2.fromOffset(240, 72),
		30,
		function()
			choose("Replay")
		end
	)
	lobby = Ui.button(
		content,
		"LOBBY",
		UDim2.fromOffset(498, 330),
		UDim2.fromOffset(164, 72),
		Ui.BLUE,
		function()
			choose("Lobby")
		end
	)
	lobby.FontFace = Ui.TITLE_FONT
	lobby.TextSize = 22
	local waiting = Ui.label(content, "", UDim2.fromOffset(0, 446), UDim2.fromOffset(900, 26), 18)
	waiting.TextXAlignment = Enum.TextXAlignment.Center

	-- En ranked : l'écusson, le rang, les points gagnés ou perdus et la barre qui avance
	local rankRow = Ui.panel(content, UDim2.fromOffset(226, 492), UDim2.fromOffset(448, 78), Ui.PINK)
	local rankStroke = rankRow:FindFirstChildOfClass("UIStroke") :: UIStroke
	local rankName = Ui.title(rankRow, "", UDim2.fromOffset(86, 8), UDim2.fromOffset(230, 32), 23)
	rankName.TextXAlignment = Enum.TextXAlignment.Left
	local rankChange = Ui.title(rankRow, "", UDim2.fromOffset(306, 8), UDim2.fromOffset(128, 32), 20)
	rankChange.TextXAlignment = Enum.TextXAlignment.Right
	local rankBar = QuestMenu.bar(rankRow, UDim2.fromOffset(86, 50), UDim2.fromOffset(348, 12), 0, Ui.PINK)
	local ranked: { Before: number, After: number }? = nil
	local drawnPoints = -1

	local function drawRank(share: number)
		if not ranked then
			return
		end
		local points = math.round(ranked.Before + (ranked.After - ranked.Before) * share)
		if points == drawnPoints then
			return
		end
		local rank = Ranks.of(points)
		if drawnPoints < 0 or Ranks.of(drawnPoints).Name ~= rank.Name then
			local old = rankRow:FindFirstChild("Rang")
			if old then
				old:Destroy()
			end
			RankBadge.create(rankRow, UDim2.fromOffset(12, 8), 62, points)
			rankName.Text = Ui.upper(rank.Name)
			rankName.TextColor3 = rank.Tier.Light
			rankBar.BackgroundColor3 = rank.Tier.Color
			rankStroke.Color = rank.Tier.Color
		end
		drawnPoints = points
		rankBar.Size = UDim2.fromScale(rank.Progress, 1)
	end

	local endsAt = 0
	local shown = 0
	local shownAt = 0
	local results = { KnockOuts = 0, Damage = 0, Duration = 0 }

	-- Les chiffres montent de 0 jusqu'au résultat.
	local function drawResults(share: number)
		knockOuts.Text = tostring(math.round(results.KnockOuts * share))
		damage.Text = tostring(math.round(results.Damage * share))
		local seconds = results.Duration * share
		duration.Text = string.format("%d:%02d", seconds // 60, math.floor(seconds % 60))
	end

	local function enter()
		show.setOpen(true)
		shownAt = os.clock()
		if NeonFx.isCalm() then
			return
		end
		pop.Scale = 2.4
		TweenService:Create(pop, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		for index, button in { replay, lobby } do
			local place = if index == 1 then UDim2.fromOffset(238, 330) else UDim2.fromOffset(498, 330)
			button.Position = place + UDim2.fromOffset(0, 260)
			local info = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15 + index * 0.1)
			TweenService:Create(button, info, { Position = place }):Play()
		end
	end

	function EndScreen.show(state: State)
		shown += 1
		local id = shown
		local draw = state.Winner == 0
		local won = state.Winner == state.YourTeam
		title.Text = if draw then "ÉGALITÉ" elseif won then "VICTOIRE !" else "DÉFAITE"
		glow.Color = if draw then Ui.GREY elseif won then Ui.BLUE else Ui.PINK
		show.setColors(glow.Color, if won and not draw then GOLD else PURPLE)
		yourName.Text = state.YourName or ""
		theirName.Text = state.TheirName or ""
		score.Text = `{state.YourScore or 0} - {state.TheirScore or 0}`
		results.KnockOuts, results.Damage = state.KnockOuts or 0, state.Damage or 0
		results.Duration = state.Duration or 0
		endsAt = state.EndsAt or 0
		reward.Text = if state.Reward then `+{state.Reward.Coins} PIÈCES     +{state.Reward.Xp} XP` else ""
		ranked = state.Rank
		drawnPoints = -1
		rankRow.Visible = ranked ~= nil
		content.Size = UDim2.fromOffset(900, if ranked then 580 else 480)
		if ranked then
			local change = ranked.After - ranked.Before
			rankChange.Text = `{if change < 0 then "" else "+"}{change} POINTS`
			rankChange.TextColor3 = if change < 0 then Ui.ROSE else Ui.GREEN
			drawRank(0)
		end
		chosen = nil
		replay.Visible = true
		lobby.Visible = true
		task.delay(SHOW_DELAY, function()
			if id == shown then
				backdrop.Visible = true
				enter()
				EndScreen.visible = true
				if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
					GuiService.SelectedObject = replay
				end
			end
		end)
	end

	function EndScreen.hide()
		shown += 1
		backdrop.Visible = false
		show.setOpen(false)
		EndScreen.visible = false
	end

	RunService.RenderStepped:Connect(function()
		if backdrop.Visible then
			local share = math.clamp((os.clock() - shownAt) / COUNT_TIME, 0, 1)
			local eased = if NeonFx.isCalm() then 1 else 1 - (1 - share) ^ 3
			drawResults(eased)
			drawRank(eased)
			local left = math.max(0, math.ceil(endsAt - Workspace:GetServerTimeNow()))
			waiting.Text = if chosen
				then `{chosen}, dans {left} s au plus`
				else `Retour au lobby dans {left} s`
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return EndScreen
