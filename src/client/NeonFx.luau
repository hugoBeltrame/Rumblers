--!strict
-- Le spectacle des menus : lasers qui balaient l'écran, grille néon qui défile, étincelles et bords qui tournent.
-- Suit le réglage « Lasers et lumières » du joueur, et s'arrête si Roblox demande moins d'animations.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ClientSettings = require(script.Parent.ClientSettings)

local WHITE = Color3.new(1, 1, 1)
local BEAMS_PER_SOURCE = 4
local GRID_LINES, GRID_COLUMNS = 9, 15
local SPARKS = 18
local HORIZON = 0.64 -- hauteur de l'horizon de la grille

export type Show = {
	setOpen: (open: boolean) -> (),
	setColors: (first: Color3, second: Color3) -> (),
	flash: () -> (),
}

-- D'où partent les lasers (en part d'écran), vers où ils visent et de combien ils balaient, en degrés.
local SOURCES = {
	{ X = -0.02, Y = 1.02, Aim = 38, Swing = 20 },
	{ X = 1.02, Y = 1.02, Aim = -38, Swing = 20 },
	{ X = 0.12, Y = -0.02, Aim = 160, Swing = 14 },
	{ X = 0.88, Y = -0.02, Aim = 200, Swing = 14 },
}

type Beam = { Glow: Frame, Core: Frame, Source: number, Index: number }
type Spark = { Item: Frame, X: number, Speed: number, Phase: number }

local NeonFx = {}
local borders: { [UIGradient]: number } = {}

function NeonFx.isCalm(): boolean
	return GuiService.ReducedMotionEnabled
end

local function strength(): number
	return ClientSettings.values.Lights / 100
end

local function plain(parent: Instance, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

local function fade(parent: Instance, rotation: number, points: { { number } })
	local keys = {}
	for _, point in points do
		table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new(keys)
	gradient.Parent = parent
end

-- Une lumière qui fait le tour d'un bord.
function NeonFx.runBorder(stroke: UIStroke, first: Color3, second: Color3, speed: number?)
	stroke.Color = WHITE
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, first),
		ColorSequenceKeypoint.new(0.42, first),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.58, second),
		ColorSequenceKeypoint.new(1, second),
	})
	gradient.Parent = stroke
	borders[gradient] = speed or 110
	gradient.Destroying:Once(function()
		borders[gradient] = nil
	end)
end

RunService.RenderStepped:Connect(function()
	if NeonFx.isCalm() then
		return
	end
	for gradient, speed in borders do
		gradient.Rotation = (os.clock() * speed) % 360
	end
end)

-- Un trait de laser qui traverse un élément (à l'ouverture d'une page ou au survol d'un bouton).
function NeonFx.sweep(parent: GuiObject, color: Color3, duration: number, width: number)
	if NeonFx.isCalm() then
		return
	end
	local clip = Instance.new("Frame")
	clip.Name = "Balayage"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = 20
	clip.Parent = parent
	local light = plain(clip, color, 1)
	light.Size = UDim2.new(0, width, 1, 0)
	light.Position = UDim2.new(0, -width, 0.5, 0)
	fade(light, 0, { { 0, 1 }, { 0.5, 0.55 }, { 1, 1 } })
	local core = plain(light, WHITE, 2)
	core.Size = UDim2.new(0, 2, 1, 0)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.BackgroundTransparency = 0.25
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(light, info, { Position = UDim2.new(1, width, 0.5, 0) })
	tween.Completed:Once(function()
		clip:Destroy()
	end)
	tween:Play()
end

-- Remplit le fond d'un menu. Rien ne tourne tant que le menu est fermé.
function NeonFx.backdrop(parent: GuiObject, first: Color3, second: Color3): Show
	local stage = Instance.new("Frame")
	stage.Name = "Lasers"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.ClipsDescendants = true
	stage.ZIndex = 0
	stage.Parent = parent

	local colorsOf: { [Frame]: boolean } = {} -- vrai : première couleur
	local function piece(isFirst: boolean, zIndex: number): Frame
		local frame = plain(stage, if isFirst then first else second, zIndex)
		colorsOf[frame] = isFirst
		return frame
	end

	local beams: { Beam } = {}
	for source = 1, #SOURCES do
		for index = 1, BEAMS_PER_SOURCE do
			local glow = piece((source + index) % 2 == 0, 2)
			fade(glow, 90, { { 0, 1 }, { 0.55, 0.45 }, { 1, 0 } })
			local core = plain(glow, WHITE, 3)
			core.Position = UDim2.fromScale(0.5, 0.5)
			core.Size = UDim2.new(0, 2, 1, 0)
			fade(core, 90, { { 0, 1 }, { 0.6, 0.35 }, { 1, 0 } })
			table.insert(beams, { Glow = glow, Core = core, Source = source, Index = index })
		end
	end
	local rows: { Frame } = {}
	for index = 1, GRID_LINES do
		rows[index] = piece(true, 1)
	end
	local columns: { Frame } = {}
	for index = 1, GRID_COLUMNS do
		columns[index] = piece(false, 1)
		fade(columns[index], 90, { { 0, 1 }, { 1, 0 } })
	end
	local horizon = piece(false, 1)
	fade(horizon, 0, { { 0, 1 }, { 0.5, 0 }, { 1, 1 } })
	local sparks: { Spark } = {}
	for index = 1, SPARKS do
		local item = piece(index % 2 == 0, 4)
		item.Size = UDim2.fromOffset(2, 6 + index % 4 * 5)
		sparks[index] = {
			Item = item,
			X = math.random(),
			Speed = 0.08 + math.random() * 0.16,
			Phase = math.random(),
		}
	end
	-- Le trait qui traverse tout l'écran à l'ouverture
	local line = plain(stage, WHITE, 5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.BackgroundTransparency = 1
	fade(line, 0, { { 0, 1 }, { 0.3, 0 }, { 0.7, 0 }, { 1, 1 } })

	local openedAt = 0
	local connection: RBXScriptConnection? = nil

	local function update()
		local size = stage.AbsoluteSize
		local width, height = size.X, size.Y
		local now = if NeonFx.isCalm() then 0 else os.clock()
		local power = strength() * math.clamp((os.clock() - openedAt) / 0.45, 0, 1)
		stage.Visible = power > 0
		if power <= 0 or width == 0 then
			return
		end

		local length = math.sqrt(width * width + height * height) * 0.95
		for _, beam in beams do
			local source = SOURCES[beam.Source]
			local spread = (beam.Index - (BEAMS_PER_SOURCE + 1) / 2) * 9
			local wave = math.sin(now * 0.75 + beam.Source * 1.7 + beam.Index * 0.35)
			local angle = source.Aim + spread + wave * source.Swing
			local radians = math.rad(angle)
			-- À l'ouverture, les lasers jaillissent de leur source.
			local reach = length * power / math.max(strength(), 0.01)
			beam.Glow.Position = UDim2.fromOffset(
				source.X * width + math.sin(radians) * reach / 2,
				source.Y * height - math.cos(radians) * reach / 2
			)
			beam.Glow.Size = UDim2.fromOffset(12, reach)
			beam.Glow.Rotation = angle
			local breath = 0.75 + 0.25 * math.sin(now * 2 + beam.Index * 1.3 + beam.Source)
			beam.Glow.BackgroundTransparency = 1 - 0.4 * power * breath
			beam.Core.BackgroundTransparency = 1 - 0.85 * power * breath
		end

		local top = height * HORIZON
		for index, row in rows do
			local depth = ((index - 1) / GRID_LINES + now * 0.12) % 1
			row.Position = UDim2.fromOffset(width / 2, top + (height - top) * depth ^ 2.4)
			row.Size = UDim2.new(1, 0, 0, 1 + math.round(depth * 2))
			row.BackgroundTransparency = 1 - 0.55 * power * depth
		end
		for index, column in columns do
			local reach = (index - (GRID_COLUMNS + 1) / 2) * width * 0.17
			local down = height - top
			local size2 = math.sqrt(reach * reach + down * down)
			column.Position = UDim2.fromOffset(width / 2 + reach / 2, top + down / 2)
			column.Size = UDim2.fromOffset(2, size2)
			column.Rotation = -math.deg(math.atan2(reach, down))
			column.BackgroundTransparency = 1 - 0.5 * power
		end
		horizon.Position = UDim2.fromOffset(width / 2, top)
		horizon.Size = UDim2.new(1, 0, 0, 3)
		horizon.BackgroundTransparency = 1 - 0.8 * power

		for _, spark in sparks do
			local rise = (now * spark.Speed + spark.Phase) % 1
			local drift = math.sin(now + spark.Phase * 9) * 0.01
			spark.Item.Position = UDim2.fromScale(spark.X + drift, 1.05 - rise * 1.1)
			spark.Item.BackgroundTransparency = 1 - 0.9 * power * math.sin(rise * math.pi)
		end
	end

	local show = {} :: Show

	function show.flash()
		if NeonFx.isCalm() or strength() == 0 then
			return
		end
		line.Size = UDim2.new(0, 0, 0, 5)
		line.BackgroundTransparency = 0
		local info = TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(line, info, { Size = UDim2.new(1.4, 0, 0, 2), BackgroundTransparency = 1 }):Play()
	end

	function show.setColors(newFirst, newSecond)
		for frame, isFirst in colorsOf do
			frame.BackgroundColor3 = if isFirst then newFirst else newSecond
		end
	end

	function show.setOpen(open)
		if open and not connection then
			openedAt = os.clock()
			update()
			connection = RunService.RenderStepped:Connect(update)
			show.flash()
		elseif not open and connection then
			connection:Disconnect()
			connection = nil
		end
	end

	return show
end

return NeonFx
