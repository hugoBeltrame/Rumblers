--!strict
-- Ce que le joueur ressent sur son écran : d'où vient un coup, la garde levée, et la vue trouble quand la vie est basse.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local LocalFighter = require(script.Parent.LocalFighter)
local Ui = require(script.Parent.Ui)

local RED = Color3.fromRGB(255, 40, 50)
local BLOCK_BLUE = Color3.fromRGB(70, 170, 255)
local ARC_TIME = 1.2
local ARC_SIZE = 300

local settings = Config.LowHealth

type Arc = { Frame: Frame, Stroke: UIStroke, Attacker: Model, Position: Vector3, StartedAt: number }

local ScreenEffects = {
	blocking = false, -- changé par CombatController
}

local gui = Ui.screen("RumblersScreenEffects", -1) -- derrière le reste de l'interface
gui.ScreenInsets = Enum.ScreenInsets.None -- jusqu'aux bords du téléphone, même sous l'encoche
local arcs: { Arc } = {}
local flash = 0
local flashColor = RED

-- Les quatre bords de l'écran. Renvoie une fonction qui règle leur couleur et leur force (0 à 1).
local function createEdges(depth: number): (color: Color3, strength: number) -> ()
	local frames: { Frame } = {}
	for side = 0, 3 do
		local vertical = side % 2 == 0
		local frame = Instance.new("Frame")
		frame.Size = if vertical then UDim2.fromScale(1, depth) else UDim2.fromScale(depth * 0.7, 1)
		frame.AnchorPoint = Vector2.new(if side == 1 then 1 else 0, if side == 2 then 1 else 0)
		frame.Position = UDim2.fromScale(frame.AnchorPoint.X, frame.AnchorPoint.Y)
		frame.BorderSizePixel = 0
		frame.BackgroundTransparency = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = ({ 90, 180, 270, 0 })[side + 1]
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = frame
		frame.Parent = gui
		table.insert(frames, frame)
	end
	return function(color, strength)
		for _, frame in frames do
			frame.Visible = strength > 0.01
			frame.BackgroundColor3 = color
			frame.BackgroundTransparency = 1 - math.clamp(strength, 0, 1)
		end
	end
end

local function addArc(attacker: Model, color: Color3)
	for i, arc in arcs do
		if arc.Attacker == attacker then
			arc.Frame:Destroy()
			table.remove(arcs, i)
			break
		end
	end
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(ARC_SIZE, ARC_SIZE)
	frame.BackgroundTransparency = 1
	Ui.round(frame, UDim.new(1, 0))
	Ui.autoScale(frame)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 12
	stroke.Parent = frame
	-- Seul le haut du cercle se voit : on le tourne ensuite vers l'attaquant.
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.07, 0.1),
		NumberSequenceKeypoint.new(0.14, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = stroke
	frame.Parent = gui
	table.insert(arcs, {
		Frame = frame,
		Stroke = stroke,
		Attacker = attacker,
		Position = attacker:GetPivot().Position,
		StartedAt = os.clock(),
	})
end

-- Le joueur vient de prendre un coup, ou de le bloquer.
function ScreenEffects.hurt(attacker: Model?, impact: string)
	if impact == "Dodged" then
		return
	end
	local blocked = impact == "Blocked" or impact == "Countered"
	flashColor = if blocked then BLOCK_BLUE else RED
	flash = if blocked or impact == "Light" then 0.35 else 0.6
	if attacker and attacker ~= Players.LocalPlayer.Character then
		addArc(attacker, flashColor)
	end
end

local function updateArcs(camera: Camera)
	for i = #arcs, 1, -1 do
		local arc = arcs[i]
		local age = (os.clock() - arc.StartedAt) / ARC_TIME
		if age >= 1 then
			arc.Frame:Destroy()
			table.remove(arcs, i)
			continue
		end
		if arc.Attacker.Parent then
			arc.Position = arc.Attacker:GetPivot().Position
		end
		local offset = arc.Position - camera.CFrame.Position
		local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
		local forward = Vector3.new(look.X, 0, look.Z)
		arc.Frame.Rotation = math.deg(math.atan2(offset:Dot(right), offset:Dot(forward)))
		arc.Stroke.Transparency = age * age
	end
end

function ScreenEffects.start()
	local danger = createEdges(0.4)
	local hit = createEdges(0.28)
	local guard = createEdges(0.16)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local blur = Instance.new("BlurEffect")
	blur.Name = "VieBasse"
	blur.Size = 0
	blur.Parent = Lighting
	local colors = Instance.new("ColorCorrectionEffect")
	colors.Name = "VieBasse"
	colors.Parent = Lighting

	local low, block = 0, 0
	RunService.RenderStepped:Connect(function(dt: number)
		local current = LocalFighter.current
		local health = if current and not LocalFighter.isKnockedOut() then current.Humanoid.Health else math.huge
		local wanted = math.clamp(1 - health / settings.Threshold, 0, 1)
		low += (wanted - low) * (1 - math.exp(-5 * dt))
		-- Bat lentement comme un cœur. Lent exprès : jamais de flash rapide.
		local beat = 0.8 + 0.2 * math.sin(os.clock() * 2 * math.pi * settings.BeatsPerSecond)
		blur.Size = if low > 0.01 then (settings.MinBlur + (settings.MaxBlur - settings.MinBlur) * low) * beat else 0
		blur.Enabled = low > 0.01
		colors.Enabled = low > 0.01
		colors.Saturation = -0.6 * low
		danger(RED, if low > 0.01 then (0.2 + 0.35 * low) * beat else 0)

		flash *= math.exp(-5 * dt)
		hit(flashColor, flash)
		local raised = if ScreenEffects.blocking and current then 0.7 else 0
		block += (raised - block) * (1 - math.exp(-20 * dt))
		guard(BLOCK_BLUE, block)

		local camera = Workspace.CurrentCamera
		if camera then
			updateArcs(camera)
		end
	end)
end

return ScreenEffects
