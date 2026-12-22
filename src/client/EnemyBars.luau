--!strict
-- La barre de vie au-dessus des autres combattants, et un flash quand ils sont touchés.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent.Ui)

local SEARCH_STEP = 0.5
local MAX_DISTANCE = 90
local WHITE = Color3.new(1, 1, 1)
local FLASH_COLORS: { [string]: Color3 } = {
	Blocked = Color3.fromRGB(90, 180, 255),
	GuardBreak = Color3.fromRGB(190, 110, 255),
	Dodged = Color3.fromRGB(160, 160, 160),
}

type Bar = {
	Humanoid: Humanoid,
	Gui: BillboardGui,
	Fill: Frame,
	Trail: Frame, -- la vie perdue, qui descend avec un peu de retard
	Points: TextLabel,
	Flash: Highlight,
	Shown: number,
}

local EnemyBars = {}
local bars: { [Model]: Bar } = {}

local function strip(parent: Instance, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

local function create(model: Model, humanoid: Humanoid, head: BasePart): Bar
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local gui = Instance.new("BillboardGui")
	gui.Name = "BarreDeVie"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(120, 16)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = MAX_DISTANCE
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local back = strip(gui, Ui.INK, 1)
	local border = Instance.new("UIStroke")
	border.Color = Ui.PINK
	border.Thickness = 2
	border.Parent = back
	local points = Instance.new("TextLabel")
	points.Size = UDim2.fromScale(1, 1)
	points.BackgroundTransparency = 1
	points.FontFace = Ui.NUMBER_FONT
	points.TextSize = 13
	points.TextColor3 = WHITE
	points.TextStrokeTransparency = 0.3
	points.ZIndex = 4
	points.Parent = back

	local flash = Instance.new("Highlight")
	flash.Adornee = model
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.FillTransparency = 1
	flash.OutlineTransparency = 1
	flash.Enabled = false
	flash.Parent = model
	return {
		Humanoid = humanoid,
		Gui = gui,
		Trail = strip(back, WHITE, 2),
		Fill = strip(back, Ui.PINK, 3),
		Points = points,
		Flash = flash,
		Shown = 1,
	}
end

local function search()
	for _, model in Workspace:GetChildren() do
		if
			model:IsA("Model")
			and not bars[model]
			and model:GetAttribute("Fighter")
			and model ~= Players.LocalPlayer.Character
		then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local head = model:FindFirstChild("Head")
			if humanoid and head and head:IsA("BasePart") then
				bars[model] = create(model, humanoid, head)
			end
		end
	end
	for model, bar in table.clone(bars) do
		if not model:IsDescendantOf(Workspace) then
			bars[model] = nil
			bar.Gui:Destroy()
		end
	end
end

-- Le combattant s'allume un instant : on voit tout de suite que le coup a porté, ou qu'il a été bloqué.
function EnemyBars.hit(target: Model, impact: string)
	local bar = bars[target]
	if not bar then
		return
	end
	local flash = bar.Flash
	flash.FillColor = FLASH_COLORS[impact] or Color3.fromRGB(255, 70, 70)
	flash.FillTransparency = 0.25
	flash.Enabled = true
	local tween = TweenService:Create(flash, TweenInfo.new(0.22), { FillTransparency = 1 })
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			flash.Enabled = false
		end
	end)
	tween:Play()
end

function EnemyBars.start()
	local nextSearch = 0
	RunService.RenderStepped:Connect(function(dt: number)
		if os.clock() >= nextSearch then
			nextSearch = os.clock() + SEARCH_STEP
			search()
		end
		for model, bar in bars do
			local knockedOut = model:GetAttribute("KO") == true
			local health = if knockedOut then 0 else bar.Humanoid.Health
			local share = math.clamp(health / math.max(1, bar.Humanoid.MaxHealth), 0, 1)
			bar.Shown = if share >= bar.Shown then share else math.max(share, bar.Shown - dt * 0.6)
			bar.Gui.Enabled = not knockedOut
			bar.Fill.Size = UDim2.fromScale(share, 1)
			bar.Trail.Size = UDim2.fromScale(bar.Shown, 1)
			bar.Points.Text = tostring(math.ceil(health))
		end
	end)
end

return EnemyBars
