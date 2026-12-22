--!strict
-- Affichage d'un duel : score, temps, décompte, annonces et K.O.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sounds = require(script.Parent.Sounds)

local MatchState = ReplicatedStorage.Remotes.MatchState

local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 225, 70)
local GREEN = Color3.fromRGB(100, 235, 120)
local RED = Color3.fromRGB(255, 80, 80)

type State = {
	Phase: "None" | "Countdown" | "Fight" | "KO" | "RoundEnd" | "MatchEnd",
	YourScore: number?,
	TheirScore: number?,
	YourTeam: number?,
	EndsAt: number?,
	Winner: number?,
	Victim: string?,
	Killer: string?,
}

local MatchHud = {
	inMatch = false,
}

function MatchHud.text(parent: Instance, position: UDim2, size: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = textSize
	label.TextColor3 = WHITE
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = label
	return label
end

function MatchHud.start(gui: ScreenGui)
	local score = MatchHud.text(gui, UDim2.new(0.5, 0, 0, 90), UDim2.fromOffset(300, 46), 42)
	local timer = MatchHud.text(gui, UDim2.new(0.5, 0, 0, 114), UDim2.fromOffset(200, 24), 20)
	local feed = MatchHud.text(gui, UDim2.new(0.5, 0, 0, 146), UDim2.fromOffset(500, 28), 22)
	local center = MatchHud.text(gui, UDim2.fromScale(0.5, 0.4), UDim2.fromOffset(900, 110), 80)
	center.Font = Enum.Font.LuckiestGuy
	local scale = Instance.new("UIScale")
	scale.Parent = center

	local phase = "None"
	local endsAt = 0
	local centerUntil = 0
	local feedUntil = 0
	local lastCount = 0

	local function announce(message: string, color: Color3, duration: number)
		center.Text = message
		center.TextColor3 = color
		centerUntil = os.clock() + duration
		scale.Scale = 1.6
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end

	MatchState.OnClientEvent:Connect(function(state: State)
		MatchHud.inMatch = state.Phase ~= "None"
		if state.Phase == "None" then
			phase = "None"
			centerUntil = 0
			feedUntil = 0
			return
		end
		score.Text = `{state.YourScore or 0}  -  {state.TheirScore or 0}`

		if state.Phase == "KO" then
			-- Une annonce de K.O. ne change pas la phase en cours.
			feed.Text = if state.Killer
				then `{state.Killer} a mis {state.Victim} K.O.`
				else `{state.Victim} est K.O.`
			feedUntil = os.clock() + 3
			return
		end

		phase = state.Phase
		endsAt = state.EndsAt or 0
		if state.Phase == "Countdown" then
			lastCount = 0
		elseif state.Phase == "Fight" then
			announce("COMBAT !", YELLOW, 0.8)
			Sounds.play("RoundStart")
		else
			local over = state.Phase == "MatchEnd"
			local duration = if over then 5 else 2.3
			if state.Winner == 0 then
				announce("ÉGALITÉ", WHITE, duration)
			elseif state.Winner == state.YourTeam then
				announce(if over then "VICTOIRE !" else "MANCHE GAGNÉE", GREEN, duration)
				if over then
					Sounds.play("Victory")
				end
			else
				announce(if over then "DÉFAITE" else "MANCHE PERDUE", RED, duration)
				if over then
					Sounds.play("Defeat")
				end
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
		if phase == "Countdown" then
			local count = math.ceil(remaining)
			if count > 0 and count ~= lastCount then
				lastCount = count
				announce(tostring(count), WHITE, 1)
				Sounds.play("Countdown")
			end
		end
		score.Visible = MatchHud.inMatch
		timer.Visible = phase == "Fight"
		timer.Text = string.format("%d:%02d", remaining // 60, math.floor(remaining % 60))
		center.Visible = os.clock() < centerUntil
		feed.Visible = os.clock() < feedUntil
	end)
end

return MatchHud
