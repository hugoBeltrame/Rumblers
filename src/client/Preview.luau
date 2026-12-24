--!strict
-- Les démonstrations de finishers et d'effets : un mannequin les joue en boucle, dans une carte de menu ou sur la scène
-- d'ouverture des caisses. Ses mouvements viennent de Blender (Shared/PreviewPoses).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local PreviewPoses = require(ReplicatedStorage.Shared.PreviewPoses)
local Finishers = require(script.Parent.Finishers)
local Shockwave = require(script.Parent.Shockwave)
local Skins = require(script.Parent.Skins)
local Streaks = require(script.Parent.Streaks)

local FRAMES = 30 -- images par seconde de PreviewPoses
local FINISHER_LOOP = 4.4
local EFFECT_LOOP = 2.3
local FADE = 0.35
local SKIN = Color3.fromRGB(235, 235, 242)
local EYES = Color3.fromRGB(20, 20, 30)
local SHIRTS = { Finisher = Color3.fromRGB(110, 115, 135), Effet = Color3.fromRGB(40, 110, 235) }
local HIT_COLORS = { Color3.fromRGB(255, 205, 70), Color3.fromRGB(250, 250, 255) }

type Clip = { { CFrame } } -- pour chaque image, la place de chaque morceau

local function decode(text: string): Clip
	local clip = {}
	for _, line in string.split(text, "|") do
		local values = string.split(line, " ")
		local frame = {}
		for index = 1, #values, 6 do
			local x, y, z = tonumber(values[index]) :: number, tonumber(values[index + 1]) :: number, tonumber(values[index + 2]) :: number
			local a, b, c = tonumber(values[index + 3]) :: number, tonumber(values[index + 4]) :: number, tonumber(values[index + 5]) :: number
			a, b, c = a / 1000, b / 1000, c / 1000
			local w = math.sqrt(math.max(0, 1 - a * a - b * b - c * c))
			table.insert(frame, CFrame.new(x / 1000, y / 1000, z / 1000, a, b, c, w))
		end
		table.insert(clip, frame)
	end
	return clip
end

local clips = { Finisher = decode(PreviewPoses.Victime), Effet = decode(PreviewPoses.Combo) }

local partIndex: { [string]: number } = {}
for index, info in PreviewPoses.Parts :: { any } do
	partIndex[info[1]] = index
end

-- La place d'un morceau à cet instant.
local function sample(clip: Clip, index: number, time: number): CFrame
	local frame = math.clamp(time * FRAMES, 0, #clip - 1)
	local before = math.floor(frame)
	local from = clip[before + 1][index]
	local to = clip[math.min(before + 2, #clip)][index]
	return from:Lerp(to, frame - before)
end

local function buildDummy(kind: string): (Model, { BasePart }, { BasePart })
	local model = Instance.new("Model")
	model.Name = "Demonstration"
	local parts, eyes = {}, {}
	for index, info in PreviewPoses.Parts :: { any } do
		local name: string = info[1]
		local shirt = string.find(name, "Torso") or string.find(name, "UpperArm")
		local part = Shockwave.newPart(info[2], Vector3.zero, if shirt then (SHIRTS :: any)[kind] else SKIN)
		part.Name = name
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
		parts[index] = part
	end
	for side = -1, 1, 2 do
		local eye = Shockwave.newPart(Vector3.new(0.14, 0.34, 0.05), Vector3.new(side * 0.22, 0.05, -0.6), EYES)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Parent = model
		table.insert(eyes, eye)
	end
	return model, parts, eyes
end

local Preview = {}
Preview.HEIGHT = -PreviewPoses.Ground -- du sol au milieu du mannequin

-- Lance la démonstration. Elle s'arrête quand `world` est détruit. `base` : le milieu du mannequin, qui regarde vers -z.
-- `isShown` : pour ne rien calculer quand la carte n'est pas à l'écran.
function Preview.run(world: Instance, base: CFrame, item: Cosmetics.Item, eye: CFrame, isShown: (() -> boolean)?)
	local kind = item.Kind
	local clip: Clip = (clips :: any)[kind]
	local length = if kind == "Finisher" then FINISHER_LOOP else EFFECT_LOOP
	local model, parts, eyes = buildDummy(kind)
	if not world:IsA("ViewportFrame") then
		for _, part in parts do
			part.Color = part.Color:Lerp(Color3.new(), 0.3) -- sur la scène des caisses, la lumière du jeu le rendrait tout blanc
		end
	end
	model.Parent = world

	-- Des feuilles qui partent du coup, face à celui qui regarde.
	local function burst(position: Vector3, size: number, colors: { Color3 })
		for index = 1, 13 do
			local angle = (index + math.random() * 0.4) / 13 * 2 * math.pi
			local direction = eye.RightVector * math.cos(angle) + eye.UpVector * math.sin(angle)
			local reach = size * (0.3 + math.random() * 0.25)
			Streaks.leaf(position + direction * size * 0.25, direction, reach, size * 0.12, size * 0.5, 0.45, colors[index % 2 + 1], world)
		end
	end

	-- Un coup de poing : les traits suivent le chemin de la main, puis l'étoile éclate.
	local function punch(time: number, hand: string)
		local colors = Skins.colors(item)
		local index = partIndex[hand]
		local from = base * sample(clip, index, time - 0.1).Position
		local to = base * sample(clip, index, time).Position
		local path = to - from
		if path.Magnitude > 0.3 then
			for stroke = 1, 6 do
				local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.1
				Streaks.leaf(from + path * 0.45 + offset, path, path.Magnitude * 1.4, 0.34, 0.7, 0.4, colors[stroke % 2 + 1], world)
			end
		end
		burst(to + base.LookVector * 0.8, 4.2, colors)
		if item.Pixels then
			for index = 1, 12 do
				Streaks.pixel(to + base.LookVector * 0.8, 5, colors[index % #colors + 1], world)
			end
		end
	end

	-- Le finisher emporte une copie du mannequin ; le vrai reste caché jusqu'à la boucle suivante.
	local taken = false
	local function handOver(): Model?
		if not model.Parent then
			return nil
		end
		taken = true
		local copy = model:Clone()
		for _, part in copy:GetChildren() do
			(part :: BasePart).Transparency = 0
		end
		return copy
	end

	local events: { { At: number, Run: () -> () } } = {}
	if kind == "Finisher" then
		table.insert(events, {
			At = PreviewPoses.Hit,
			Run = function()
				burst(base.Position + base.LookVector * 0.8 + Vector3.new(0, 1, 0), 3.4, HIT_COLORS)
				Finishers.play(item.Id, base.Position - Vector3.new(0, 0.45, 0) - base.LookVector * 0.6, world, handOver)
			end,
		})
	else
		for _, info in PreviewPoses.Punches :: { any } do
			table.insert(events, {
				At = info[1],
				Run = function()
					punch(info[1], info[2])
				end,
			})
		end
	end

	local time, before = 0, -1
	local connection = RunService.RenderStepped:Connect(function(dt)
		if isShown and not isShown() then
			time, before, taken = 0, -1, false -- elle recommencera du début quand on la reverra
			return
		end
		time += math.min(dt, 0.1)
		if time >= length then
			time, before, taken = 0, -1, false
		end
		for _, event in events do
			if before < event.At and time >= event.At then
				event.Run()
			end
		end
		before = time
		for index, part in parts do
			part.CFrame = base * sample(clip, index, time)
		end
		for index, part in eyes do
			part.CFrame = parts[partIndex.Head].CFrame * CFrame.new((index * 2 - 3) * 0.22, 0.05, -0.6)
		end
		-- La victime disparaît avant que la scène recommence.
		local hidden = if taken then 1 elseif kind == "Finisher"
			then math.max(1 - time / FADE, 1 - (length - time) / FADE, 0)
			else 0
		for _, list in { parts, eyes } do
			for _, part in list do
				part.Transparency = hidden
			end
		end
	end)
	world.Destroying:Once(function()
		connection:Disconnect()
	end)
end

-- La démonstration dans une carte de menu. `dark` : un peu plus sombre, pour ce que le joueur n'a pas.
function Preview.viewport(parent: Instance, item: Cosmetics.Item, position: UDim2, size: UDim2, dark: boolean?)
	local frame = Instance.new("ViewportFrame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(150, 155, 190)
	frame.LightColor = Color3.new(1, 1, 1)
	frame.LightDirection = Vector3.new(-1, -1.4, 1)
	if dark then
		frame.ImageColor3 = Color3.fromRGB(205, 208, 225)
	end
	local finisher = item.Kind == "Finisher"
	local target = if finisher then Vector3.new(0, 1.7, 0.8) else Vector3.new(0, 0.1, -0.9)
	local away = if finisher then Vector3.new(10, 3.4, -16.6) else Vector3.new(7.6, 1.6, -6.4)
	local camera = Instance.new("Camera")
	camera.FieldOfView = if finisher then 36 else 40
	camera.CFrame = CFrame.lookAt(target + away, target)
	camera.Parent = frame
	frame.CurrentCamera = camera

	-- Le sol, pour voir les ondes de choc
	local ground = Vector3.new(0, PreviewPoses.Ground - 0.1, 0)
	local floor = Shockwave.newCylinder(0.2, if finisher then 17 else 8, ground, Color3.fromRGB(26, 28, 58))
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = frame
	frame.Parent = parent

	local list = parent:FindFirstAncestorWhichIsA("ScrollingFrame")
	Preview.run(frame, CFrame.identity, item, camera.CFrame, function()
		if not list then
			return true
		end
		local top = frame.AbsolutePosition.Y - list.AbsolutePosition.Y
		return top < list.AbsoluteSize.Y and top + frame.AbsoluteSize.Y > 0
	end)
end

return Preview
