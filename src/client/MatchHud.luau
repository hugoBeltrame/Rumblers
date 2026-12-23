--!strict
-- Affichage d'un duel : score, temps, décompte et annonces. L'écran de fin est dans EndScreen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Crowd = require(script.Parent.Crowd)
local EndScreen = require(script.Parent.EndScreen)
local Sounds = require(script.Parent.Sounds)
local TravelScreen = require(script.Parent.TravelScreen)
local Ui = require(script.Parent.Ui)

local MatchState = ReplicatedStorage.Remotes.MatchState

local MatchHud = {}

-- Un côté du score : le nom et une case par manche gagnée.
local function createSide(parent: Instance, left: boolean): (TextLabel, { Frame })
	local color = if left then Ui.BLUE else Ui.PINK
	local side = Instance.new("Frame")
	side.Position = UDim2.fromOffset(if left then 0 else 408, 0)
	side.Size = UDim2.fromOffset(212, 58)
	side.BackgroundColor3 = Ui.INK
	side.BackgroundTransparency = 0.2
	side.BorderSizePixel = 0
	side.Parent = parent
	for _, line in
		{
			{ UDim2.new(0, 0, 1, -2), UDim2.new(1, 0, 0, 2) },
			{ UDim2.new(if left then 0 else 1, if left then 0 else -3, 0, 0), UDim2.new(0, 3, 1, 0) },
		}
	do
		local edge = Instance.new("Frame")
		edge.Position = line[1]
		edge.Size = line[2]
		edge.BackgroundColor3 = color
		edge.BorderSizePixel = 0
		edge.Parent = side
	end
	local name = Ui.label(side, "", UDim2.fromOffset(16, 6), UDim2.new(1, -32, 0, 26), 18)
	name.TextXAlignment = if left then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left

	local pips = {}
	for index = 1, Config.Match.RoundsToWin do
		local pip = Instance.new("Frame")
		local shift = 16 + (index - 1) * 27
		pip.AnchorPoint = Vector2.new(if left then 1 else 0, 0)
		pip.Position = UDim2.new(if left then 1 else 0, if left then -shift else shift, 0, 37)
		pip.Size = UDim2.fromOffset(22, 8)
		pip.BorderSizePixel = 0
		pip.Parent = side
		pips[index] = pip
	end
	return name, pips
end

local function showPips(pips: { Frame }, won: number, color: Color3)
	for index, pip in pips do
		pip.BackgroundColor3 = if index <= won then color else Ui.GREY
		pip.BackgroundTransparency = if index <= won then 0 else 0.6
	end
end

function MatchHud.start(gui: ScreenGui)
	local board = Instance.new("Frame")
	board.Name = "Score"
	board.AnchorPoint = Vector2.new(0.5, 0)
	board.Position = UDim2.new(0.5, 0, 0, 10)
	board.Size = UDim2.fromOffset(620, 70)
	board.BackgroundTransparency = 1
	board.Visible = false
	board.Parent = gui
	Ui.autoScale(board)
	local yourName, yourPips = createSide(board, true)
	local theirName, theirPips = createSide(board, false)
	local middle = Instance.new("Frame")
	middle.Position = UDim2.fromOffset(212, 0)
	middle.Size = UDim2.fromOffset(196, 70)
	Ui.neon(middle, Ui.GREY, 6)
	middle.BackgroundTransparency = 0.06
	middle.Parent = board
	local yourScore = Ui.title(middle, "0", UDim2.fromOffset(4, 0), UDim2.new(0, 56, 1, 0), 42)
	yourScore.TextColor3 = Ui.SKY
	yourScore.FontFace = Ui.NUMBER_FONT
	local timer = Ui.title(middle, "", UDim2.fromOffset(58, 0), UDim2.new(0, 80, 1, 0), 22)
	timer.FontFace = Ui.NUMBER_FONT
	local theirScore = Ui.title(middle, "0", UDim2.fromOffset(136, 0), UDim2.new(0, 56, 1, 0), 42)
	theirScore.TextColor3 = Ui.ROSE
	theirScore.FontFace = Ui.NUMBER_FONT

	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.35) -- sous le bandeau d'un K.O.
	banner.Size = UDim2.fromOffset(1000, 110)
	banner.BackgroundTransparency = 1
	banner.Parent = gui
	Ui.autoScale(banner, Vector2.new(1000, 1))
	local center = Ui.title(banner, "", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 84)
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.TextColor3 = Color3.new(1, 1, 1)
	local glow = Ui.glowText(center, Ui.BLUE, 5)
	local pop = Instance.new("UIScale")
	pop.Parent = center

	local phase = "None"
	local endsAt = 0
	local centerUntil = 0
	local lastCount = 0

	local function announce(message: string, color: Color3, duration: number)
		center.Text = message
		glow.Color = color
		centerUntil = os.clock() + duration
		pop.Scale = 1.6
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(pop, info, { Scale = 1 }):Play()
	end

	MatchState.OnClientEvent:Connect(function(state: EndScreen.State)
		phase = state.Phase
		endsAt = state.EndsAt or 0
		if phase == "None" then
			centerUntil = 0
			EndScreen.hide()
			TravelScreen.hide()
			return
		elseif phase == "Travel" then
			EndScreen.hide()
			if state.Home then
				TravelScreen.show("RETOUR AU LOBBY", "Tu gardes ton groupe et ta progression")
			else
				TravelScreen.show("EN ROUTE POUR LE MATCH", "On t'ouvre un serveur rien que pour ce match")
			end
			return
		elseif phase == "Waiting" then
			TravelScreen.show("LE MATCH SE PRÉPARE", `{state.Ready or 0} / {state.Expected or 0} joueurs prêts`)
			return
		end
		TravelScreen.hide()
		local yours, theirs = state.YourScore or 0, state.TheirScore or 0
		yourScore.Text = tostring(yours)
		theirScore.Text = tostring(theirs)
		yourName.Text = state.YourName or ""
		theirName.Text = state.TheirName or ""
		showPips(yourPips, yours, Ui.BLUE)
		showPips(theirPips, theirs, Ui.PINK)

		if phase == "Countdown" then
			lastCount = 0
		elseif phase == "Fight" then
			announce("COMBAT !", Ui.PINK, 0.8)
			Crowd.react("RoundStart")
			Sounds.play("RoundStart")
		elseif phase == "MatchEnd" then
			Crowd.react("MatchEnd")
			if state.Winner == state.YourTeam then
				Sounds.play("Victory")
			elseif state.Winner ~= 0 then
				Sounds.play("Defeat")
			end
			EndScreen.show(state)
		elseif state.Winner == 0 then
			announce("ÉGALITÉ", Ui.GREY, 2.3)
		elseif state.Winner == state.YourTeam then
			announce("MANCHE GAGNÉE", Ui.BLUE, 2.3)
		else
			announce("MANCHE PERDUE", Ui.PINK, 2.3)
		end
	end)

	RunService.RenderStepped:Connect(function()
		local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
		if phase == "Countdown" then
			local count = math.ceil(remaining)
			if count > 0 and count ~= lastCount then
				lastCount = count
				announce(tostring(count), Ui.BLUE, 1)
				Sounds.play("Countdown")
			end
		end
		board.Visible = phase == "Countdown" or phase == "Fight" or phase == "RoundEnd"
		timer.Text = if phase == "Fight"
			then string.format("%d:%02d", remaining // 60, math.floor(remaining % 60))
			else "VS"
		center.Visible = os.clock() < centerUntil
	end)
end

return MatchHud
