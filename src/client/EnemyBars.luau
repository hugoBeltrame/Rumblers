--!strict
-- La fine barre de vie au-dessus des autres combattants, un flash quand ils sont touchés,
-- et la surbrillance bleue des alliés, visible même à travers les murs.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent.Ui)

local SEARCH_STEP = 0.5
local MAX_DISTANCE = 90
local BAR_SIZE = Vector2.new(50, 4) -- en pixels, de près
local FAR_SIZE = 0.6 -- de loin, la barre rétrécit jusque-là
local FLASH_TIME = 0.22
local ALLY_FILL = 0.72 -- transparence du bleu posé sur les alliés
local WHITE = Color3.new(1, 1, 1)
local FLASH_COLORS: { [string]: Color3 } = {
	Blocked = Color3.fromRGB(90, 180, 255),
	Countered = Color3.fromRGB(190, 110, 255),
	Dodged = Color3.fromRGB(160, 160, 160),
}

type Bar = {
	Humanoid: Humanoid,
	Gui: BillboardGui,
	Fill: Frame,
	Trail: Frame, -- la vie perdue, qui descend avec un peu de retard
	Head: BasePart,
	Light: Highlight, -- une seule par combattant : Roblox n'en dessine pas deux sur le même
	Ally: boolean,
	FlashUntil: number,
	FlashColor: Color3,
	Shown: number,
	Health: number, -- à l'image précédente
}

local EnemyBars = {
	watched = nil :: Model?, -- l'allié dont on regarde la vue (changé par Spectator) : rien sur lui
}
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
	gui.Size = UDim2.fromOffset(BAR_SIZE.X, BAR_SIZE.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = MAX_DISTANCE
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local back = strip(gui, Ui.INK, 1)
	back.BackgroundTransparency = 0.45

	local light = Instance.new("Highlight")
	light.Name = "Surbrillance"
	light.Adornee = model
	light.OutlineColor = Ui.SKY
	light.Enabled = false
	light.Parent = model
	return {
		Humanoid = humanoid,
		Gui = gui,
		Trail = strip(back, WHITE, 2),
		Fill = strip(back, Ui.PINK, 3),
		Head = head,
		Light = light,
		Ally = false,
		FlashUntil = 0,
		FlashColor = WHITE,
		Shown = 1,
		Health = humanoid.Health,
	}
end

-- Les dégâts qui s'envolent au-dessus de la tête.
local function damageNumber(model: Model, damage: number)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = model:FindFirstChild("Head") :: any
	gui.Size = UDim2.fromOffset(90, 40)
	gui.AlwaysOnTop = true
	gui.MaxDistance = MAX_DISTANCE
	local side = (math.random() - 0.5) * 2.5
	gui.StudsOffsetWorldSpace = Vector3.new(side, 1.5, 0)
	local label = Ui.title(gui, `-{damage}`, UDim2.new(), UDim2.fromScale(1, 1), if damage >= 14 then 34 else 26)
	label.TextColor3 = if damage >= 14 then Color3.fromRGB(255, 190, 60) else WHITE
	local stroke = Ui.glowText(label, Color3.fromRGB(200, 20, 40), 3)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local info = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(side, 4, 0) }):Play()
	local fade = TweenInfo.new(0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 0.4)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	Debris:AddItem(gui, 0.8)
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
	-- Bleu pour les alliés, rose pour les autres
	local character = Players.LocalPlayer.Character
	local team = character and character:GetAttribute("Equipe")
	for model, bar in table.clone(bars) do
		if not model:IsDescendantOf(Workspace) then
			bars[model] = nil
			bar.Gui:Destroy()
			continue
		end
		bar.Ally = team ~= nil and model:GetAttribute("Equipe") == team
		bar.Fill.BackgroundColor3 = if bar.Ally then Ui.BLUE else Ui.PINK
	end
end

-- Le combattant s'allume un instant : on voit tout de suite que le coup a porté, ou qu'il a été bloqué.
function EnemyBars.hit(target: Model, impact: string)
	local bar = bars[target]
	if not bar then
		return
	end
	bar.FlashColor = FLASH_COLORS[impact] or Color3.fromRGB(255, 70, 70)
	bar.FlashUntil = os.clock() + FLASH_TIME
end

local function updateLight(bar: Bar, ally: boolean)
	local light = bar.Light
	local left = math.max(0, bar.FlashUntil - os.clock()) / FLASH_TIME
	light.Enabled = ally or left > 0
	if light.Enabled then
		light.DepthMode = if ally then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
		light.OutlineTransparency = if ally then 0 else 1
		light.FillColor = if left > 0 then bar.FlashColor else Ui.BLUE
		light.FillTransparency = if left > 0 then 1 - 0.75 * left else ALLY_FILL
	end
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
			if health < bar.Health - 0.5 then
				damageNumber(model, math.round(bar.Health - health))
			end
			bar.Health = health
			local share = math.clamp(health / math.max(1, bar.Humanoid.MaxHealth), 0, 1)
			bar.Shown = if share >= bar.Shown then share else math.max(share, bar.Shown - dt * 0.6)
			-- Hors combat (lobby, entraînement), on ne la voit que sur quelqu'un de blessé.
			local watched = model == EnemyBars.watched
			updateLight(bar, bar.Ally and not knockedOut and not watched)
			bar.Gui.Enabled = not knockedOut and not watched and (share < 1 or model:GetAttribute("Equipe") ~= nil)
			local camera = Workspace.CurrentCamera
			local distance = if camera then (camera.CFrame.Position - bar.Head.Position).Magnitude else 0
			local size = math.clamp(1.15 - distance / 70, FAR_SIZE, 1)
			bar.Gui.Size = UDim2.fromOffset(BAR_SIZE.X * size, math.max(3, BAR_SIZE.Y * size))
			bar.Fill.Size = UDim2.fromScale(share, 1)
			bar.Trail.Size = UDim2.fromScale(bar.Shown, 1)
		end
	end)
end

return EnemyBars
