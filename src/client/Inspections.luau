--!strict
-- L'inspection des gants. Les mouvements viennent de Blender (AnimationIds : Inspect...) ; ici, il y a les effets des gants
-- premium : le feu des dragons, les ailes des anges, les cristaux. Tout le monde les voit. Seulement visuel.
-- Les instants sont ceux des animations (Rumblers-animations/inspections.py).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimationIds = require(ReplicatedStorage.Shared.AnimationIds)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local CameraController = require(script.Parent.CameraController)
local Shockwave = require(script.Parent.Shockwave)
local Sounds = require(script.Parent.Sounds)
local Streaks = require(script.Parent.Streaks)

local MAX_DISTANCE = 90
local WHITE = Color3.new(1, 1, 1)
local TAU = 2 * math.pi

-- Le modèle de gant -> son inspection, et la peinture qui donne la couleur des effets.
local SPECIAL: { [string]: { Animation: string, Paint: string } } = {
	GantDragon = { Animation = "InspectDragon", Paint = "Ecailles" },
	GantAnge = { Animation = "InspectAnge", Paint = "Plumes" },
	GantCristal = { Animation = "InspectCristal", Paint = "Cristal" },
}

type Scene = {
	Root: BasePart,
	Right: BasePart,
	Left: BasePart,
	Folder: Folder,
	Main: Color3,
	Glow: Color3,
	Arc: boolean,
	Mine: boolean, -- c'est notre propre personnage
}
type Script = {
	Cues: { { At: number, Run: (scene: Scene) -> () } },
	Update: ((scene: Scene, time: number, dt: number) -> ())?,
}

local function gloveOf(model: Model): Cosmetics.Item?
	local id = model:GetAttribute("Gants")
	return if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
end

-- La couleur des effets ; elle change sans arrêt pour des gants arc-en-ciel.
local function glow(scene: Scene, phase: number): Color3
	return if scene.Arc then Color3.fromHSV((os.clock() / 3 + phase) % 1, 0.65, 1) else scene.Glow
end

local function middle(scene: Scene): Vector3
	return (scene.Right.Position + scene.Left.Position) / 2
end

local function part(scene: Scene, size: Vector3, color: Color3, round: boolean?): Part
	local item = Shockwave.newPart(size, scene.Root.Position, color)
	if round then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = item
	end
	item.Parent = scene.Folder
	return item
end

local function emitter(parent: Instance, texture: string, colors: { Color3 }, properties: { [string]: any }): ParticleEmitter
	local item = Instance.new("ParticleEmitter")
	item.Texture = `rbxasset://textures/particles/{texture}_main.dds`
	item.Color = ColorSequence.new(colors[1], colors[2])
	item.LightEmission = 0.9
	item.LightInfluence = 0
	item.RotSpeed = NumberRange.new(-120, 120)
	item.Rotation = NumberRange.new(0, 360)
	item.Enabled = false
	for name, value in properties do
		(item :: any)[name] = value
	end
	item.Parent = parent
	return item
end

-- Un éclair de lumière qui s'éteint.
local function flash(scene: Scene, position: Vector3, color: Color3, brightness: number, duration: number)
	local source = part(scene, Vector3.one * 0.1, color)
	source.Transparency = 1
	source.Position = position
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = brightness
	light.Parent = source
	TweenService:Create(light, TweenInfo.new(duration), { Brightness = 0 }):Play()
	Debris:AddItem(source, duration)
end

-- Des étincelles aspirées vers un point.
local function gather(scene: Scene, target: Vector3, radius: number, phase: number)
	local from = target + Random.new():NextUnitVector() * radius
	Streaks.leaf(from, target - from, 0.35, 0.06, radius * 0.85, 0.22, glow(scene, phase), scene.Folder)
end

local function sparks(scene: Scene, position: Vector3, count: number, reach: number)
	for index = 1, count do
		local direction = Random.new():NextUnitVector()
		local color = if index % 3 == 0 then WHITE else glow(scene, index / count)
		Streaks.leaf(position + direction * 0.3, direction, reach * 0.3, 0.08, reach, 0.45, color, scene.Folder)
	end
end

local SCRIPTS: { [string]: (scene: Scene) -> Script } = {}

-- Classique : les deux poings se cognent.
function SCRIPTS.Inspect()
	return {
		Cues = {
			{
				At = 2.02,
				Run = function(scene)
					Streaks.star(middle(scene) + Vector3.new(0, 0.2, 0), 1.8, nil)
					if scene.Mine then
						Sounds.play("Light", 0.35)
						CameraController.shake(0.6)
					end
				end,
			},
		},
	}
end

-- Dragon : des griffes dans l'air, des braises aspirées, puis un souffle de feu.
function SCRIPTS.InspectDragon(scene)
	local fire = { scene.Glow:Lerp(WHITE, 0.35), scene.Main }
	local mouth = part(scene, Vector3.one * 0.2, WHITE)
	mouth.Transparency = 1
	local flames = emitter(mouth, "fire", fire, {
		EmissionDirection = Enum.NormalId.Front,
		Rate = 260,
		Speed = NumberRange.new(20, 30),
		SpreadAngle = Vector2.new(9, 9),
		Lifetime = NumberRange.new(0.3, 0.55),
		Size = NumberSequence.new(0.9, 3.8),
		Transparency = NumberSequence.new(0, 1),
		Drag = 0.8,
	})
	local embers = emitter(mouth, "sparkles", { scene.Glow, scene.Glow }, {
		EmissionDirection = Enum.NormalId.Front,
		Rate = 70,
		Speed = NumberRange.new(14, 34),
		SpreadAngle = Vector2.new(22, 22),
		Lifetime = NumberRange.new(0.5, 1),
		Size = NumberSequence.new(0.22, 0),
		Acceleration = Vector3.new(0, 7, 0),
	})
	local light = Instance.new("PointLight")
	light.Color = scene.Glow
	light.Range = 18
	light.Brightness = 0
	light.Parent = mouth
	local wisp = part(scene, Vector3.one * 0.2, WHITE)
	wisp.Transparency = 1
	local smoke = emitter(wisp, "fire", fire, {
		Rate = 26,
		Speed = NumberRange.new(1, 2.2),
		SpreadAngle = Vector2.new(25, 25),
		Lifetime = NumberRange.new(0.4, 0.8),
		Size = NumberSequence.new(0.45, 0),
		Transparency = NumberSequence.new(0.35, 1),
		LockedToPart = true,
	})

	local function claws(side: number)
		return function()
			local frame = scene.Root.CFrame
			local direction = frame:VectorToWorldSpace(Vector3.new(-side, -0.75, 0)).Unit
			local across = frame:VectorToWorldSpace(Vector3.new(-side * 0.6, 0.8, 0))
			for index = -1.5, 1.5 do
				local start = frame * Vector3.new(side * 0.7, 1.7, -4) + across * index * 0.42
				Streaks.leaf(start, direction, 3.2, 0.2, 1.6, 0.42, scene.Glow, scene.Folder)
				Streaks.leaf(start, direction, 2.4, 0.09, 1.7, 0.42, WHITE, scene.Folder)
			end
			if scene.Mine then
				Sounds.play("HeavySwing")
			end
		end
	end

	local nextEmber = 0
	local nextFlame = 0
	return {
		Cues = {
			{ At = 0.2, Run = claws(1) },
			{ At = 0.46, Run = claws(-1) },
			{
				At = 1.54,
				Run = function()
					flames.Enabled, embers.Enabled = true, true
					sparks(scene, middle(scene) + scene.Root.CFrame.LookVector, 14, 3)
					if scene.Mine then
						Sounds.play("SlamDive")
						Sounds.play("Heavy", 0.4)
						CameraController.tremble(1.1, 1.3)
					end
				end,
			},
			{
				At = 2.58,
				Run = function()
					flames.Enabled, embers.Enabled = false, false
					smoke.Enabled = true
				end,
			},
			{
				At = 3.7,
				Run = function()
					smoke.Enabled = false
				end,
			},
		},
		Update = function(_, time)
			local look = scene.Root.CFrame.LookVector
			local breath = (look + Vector3.new(0, 0.16, 0)).Unit -- un peu vers le haut : les poings ne le cachent pas
			mouth.CFrame = CFrame.lookAlong(middle(scene) + look * 0.8 + Vector3.new(0, 0.35, 0), breath)
			wisp.CFrame = CFrame.new(scene.Right.Position + Vector3.new(0, 0.4, 0))
			if time > 0.8 and time < 1.5 and time >= nextEmber then
				nextEmber = time + 0.02
				gather(scene, scene.Right.Position, 1.5, 0)
				gather(scene, scene.Left.Position, 1.5, 0)
			end
			-- Des langues de feu dessinées, comme les traits des coups
			if time > 1.54 and time < 2.55 and time >= nextFlame then
				nextFlame = time + 0.022
				local away = (breath + Random.new():NextUnitVector() * 0.2).Unit
				local color = if math.random() < 0.25 then WHITE elseif math.random() < 0.6 then scene.Glow else scene.Main
				Streaks.leaf(mouth.Position + away * 1.4, away, 2.4, 0.42, 8, 0.34, color, scene.Folder)
			end
			light.Brightness = if time > 1.54 and time < 2.58
				then 3 + math.random() * 1.5
				elseif time > 0.8 and time < 1.54 then (time - 0.8) * 2
				else 0
		end,
	}
end

-- Ange : la lumière se rassemble, les ailes s'ouvrent, puis une auréole descend sur le poing.
function SCRIPTS.InspectAnge(scene)
	local feathers = {}
	for side = -1, 1, 2 do
		for index = 1, 8 do
			local length = 3 - math.abs(index - 3) * 0.24
			local color = if index % 3 == 0 then scene.Glow else scene.Main
			local item = part(scene, Vector3.new(0.5, 0.08, length), color, true)
			item.Material = if index % 3 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			item.Transparency = 1
			table.insert(feathers, { Part = item, Side = side, Angle = math.rad(index * 17 - 22), Length = length })
		end
	end
	local halo = {}
	for index = 1, 20 do
		local item = part(scene, Vector3.new(0.27, 0.09, 0.09), scene.Glow)
		item.Transparency = 1
		halo[index] = item
	end
	local dust = part(scene, Vector3.one * 0.6, WHITE)
	dust.Transparency = 1
	local shine = emitter(dust, "sparkles", { WHITE, scene.Glow }, {
		Rate = 30,
		Speed = NumberRange.new(0.6, 1.8),
		SpreadAngle = Vector2.new(180, 180),
		Lifetime = NumberRange.new(0.5, 1),
		Size = NumberSequence.new(0.22, 0),
	})

	-- Des plumes tombent en se balançant.
	local function fall()
		for _ = 1, 18 do
			local spot = Vector3.new(math.random() * 9 - 4.5, 3 + math.random() * 2.5, -3 - math.random() * 5)
			local start = scene.Root.CFrame * spot
			local item = part(scene, Vector3.new(0.2, 0.05, 0.62), if math.random() < 0.3 then scene.Glow else scene.Main, true)
			item.Material = Enum.Material.SmoothPlastic
			item.CFrame = CFrame.new(start) * CFrame.Angles(0.4, math.random() * TAU, 0.5)
			local info = TweenInfo.new(1.8 + math.random() * 0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
			TweenService:Create(item, info, {
				CFrame = CFrame.new(start + Vector3.new(math.random() * 2 - 1, -6, math.random() * 2 - 1))
					* CFrame.Angles(-0.4, math.random() * TAU, -0.5),
				Transparency = 1,
			}):Play()
			Debris:AddItem(item, info.Time)
		end
	end

	local nextSpark = 0
	return {
		Cues = {
			{
				At = 1.24,
				Run = function()
					flash(scene, middle(scene), scene.Glow, 5, 0.8)
					sparks(scene, middle(scene), 20, 3.5)
					fall()
					if scene.Mine then
						Sounds.play("SlamDive")
						Sounds.play("Victory", 0.35)
					end
				end,
			},
			{
				At = 2.95,
				Run = function()
					shine.Enabled = true
					local column = Shockwave.newCylinder(16, 1.7, scene.Right.Position + Vector3.new(0, 5, 0), scene.Glow)
					column.Transparency = 0.55
					column.Parent = scene.Folder
					TweenService:Create(column, TweenInfo.new(0.6), { Size = Vector3.new(16, 0.1, 0.1), Transparency = 1 }):Play()
					Debris:AddItem(column, 0.6)
					flash(scene, scene.Right.Position, scene.Glow, 4, 0.7)
					if scene.Mine then
						Sounds.play("RoundStart", 0.3)
					end
				end,
			},
			{
				At = 4,
				Run = function()
					shine.Enabled = false
				end,
			},
		},
		Update = function(_, time)
			if time > 0.4 and time < 1.2 and time >= nextSpark then
				nextSpark = time + 0.02
				gather(scene, middle(scene), 1.9, 0)
			end
			dust.CFrame = CFrame.new(scene.Right.Position + Vector3.new(0, 0.6, 0))

			-- Les ailes, accrochées aux deux mains
			local open = math.clamp((time - 1.24) / 0.3, 0, 1)
			open = TweenService:GetValue(open, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			local close = math.clamp((time - 2.25) / 0.3, 0, 1)
			local shown = time > 1.24 and close < 1
			for _, feather in feathers do
				feather.Part.Transparency = if shown then close else 1
				if shown then
					local hand = if feather.Side > 0 then scene.Right else scene.Left
					local angle = feather.Angle * open + math.sin(time * 7) * 0.07
					local way = Vector3.new(feather.Side * math.sin(angle), math.cos(angle), 0.18)
					local direction = scene.Root.CFrame:VectorToWorldSpace(way).Unit
					local reach = (0.5 + feather.Length / 2) * math.max(open, 0.1)
					local size = feather.Length * math.max(open, 0.05)
					feather.Part.Size = Vector3.new(0.5, 0.08, size)
					feather.Part.CFrame = CFrame.lookAlong(hand.Position + direction * reach, direction, scene.Root.CFrame.LookVector)
				end
			end

			-- L'auréole descend et tourne au-dessus du poing
			local arrive = math.clamp((time - 2.8) / 0.35, 0, 1)
			local leave = math.clamp((time - 3.85) / 0.25, 0, 1)
			local center = scene.Right.Position + Vector3.new(0, 0.95 + (1 - arrive) * 1.4, 0)
			for index, item in halo do
				item.Transparency = if arrive > 0 then math.max(1 - arrive, leave) else 1
				item.CFrame = CFrame.new(center)
					* CFrame.Angles(0.12, index / #halo * TAU + time * 2.5, 0)
					* CFrame.new(0, 0, 0.78 + leave * 0.8)
			end
		end,
	}
end

-- Cristal : des éclats tournent autour des poings, l'énergie s'étire entre les mains, puis tout explose.
function SCRIPTS.InspectCristal(scene)
	local shards = {}
	for index = 1, 14 do
		local size = 0.13 + index % 3 * 0.05
		local item = part(scene, Vector3.new(size * 0.7, size * 3.4, size * 1.2), if index % 2 == 0 then scene.Main else scene.Glow)
		item.Shape = Enum.PartType.Wedge -- un éclat pointu
		item.Transparency = 1
		shards[index] = { Part = item, Way = Random.new():NextUnitVector() }
	end
	local bolts = {}
	for index = 1, 7 do
		local item = part(scene, Vector3.new(0.07, 0.07, 0.5), scene.Glow)
		item.Transparency = 1
		bolts[index] = item
	end
	local stars = {}
	for index = 1, if scene.Arc then 40 else 0 do -- la galaxie, pour les gants arc-en-ciel
		local item = part(scene, Vector3.one * (0.05 + index % 3 * 0.025), WHITE, true)
		item.Transparency = 1
		stars[index] = item
	end
	local core = part(scene, Vector3.one * 0.1, WHITE, true)
	core.Transparency = 1
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 0
	light.Parent = core
	local blast = Vector3.zero

	return {
		Cues = {
			{
				At = 0.31,
				Run = function()
					Streaks.star(middle(scene), 2.6, { scene.Main, scene.Glow })
					flash(scene, middle(scene), scene.Glow, 4, 0.4)
					sparks(scene, middle(scene), 12, 2.5)
					if scene.Mine then
						Sounds.play("Blocked", 0.7)
						CameraController.shake(0.9)
					end
				end,
			},
			{
				At = 2.5,
				Run = function()
					if scene.Mine then
						Sounds.play("SlamDive")
					end
				end,
			},
			{
				At = 3.09,
				Run = function()
					blast = middle(scene)
					Streaks.star(blast, 5, { scene.Main, scene.Glow })
					flash(scene, blast, scene.Glow, 8, 0.6)
					sparks(scene, blast, 34, 6)
					if scene.Mine then
						Sounds.play("Slam", 0.4)
						CameraController.tremble(1.6, 0.4)
					end
				end,
			},
		},
		Update = function(_, time)
			local frame = scene.Root.CFrame.Rotation
			local center = middle(scene)
			local left, right = scene.Left.Position, scene.Right.Position
			local spread = math.clamp((time - 0.31) / 0.3, 0, 1)
			local stretch = math.clamp((time - 2.4) / 0.2, 0, 1) -- 0 : autour des poings ; 1 : entre les mains
			local burst = time - 3.09
			for index, shard in shards do
				local share = index / #shards
				local item = shard.Part
				if time < 0.31 or burst > 1.2 then
					item.Transparency = 1
				elseif burst > 0 then
					local far = 1 - math.exp(-5 * burst)
					item.Transparency = math.clamp(burst / 1.1, 0, 1)
					item.CFrame = CFrame.new(blast + shard.Way * (0.4 + far * 5)) * CFrame.Angles(burst * 9, index, burst * 7)
				else
					local angle = share * TAU + time * 4.5
					local orbit = Vector3.new(math.cos(angle) * 1.5, math.sin(angle) * 0.95, math.sin(angle * 2 + index) * 0.35)
					local round = center + frame * orbit * spread
					local between = left:Lerp(right, 0.12 + share * 0.76)
						+ frame * Vector3.new(0, math.sin(time * 13 + index * 2) * 0.28, 0)
					item.Transparency = 0.1
					item.CFrame = CFrame.new(round:Lerp(between, stretch)) * frame * CFrame.Angles(time * 3, index, angle)
				end
				if scene.Arc then
					item.Color = glow(scene, share)
				end
			end

			-- Le cœur d'énergie et ses éclairs, quand les mains s'écartent
			local charge = if time > 2.4 and burst < 0 then stretch else 0
			local size = charge * (0.62 + math.sin(time * 40) * 0.08)
			core.Transparency = if charge > 0 then 0 else 1
			core.Size = Vector3.one * math.max(size, 0.05)
			core.CFrame = CFrame.new(center)
			light.Color = glow(scene, 0)
			light.Brightness = charge * 4
			local from = left
			for index, bolt in bolts do
				bolt.Transparency = if charge > 0 then 0.1 else 1
				local jitter = if index == #bolts then Vector3.zero else Random.new():NextUnitVector() * 0.24
				local to = left:Lerp(right, index / #bolts) + jitter
				bolt.Size = Vector3.new(0.07, 0.07, (to - from).Magnitude)
				bolt.CFrame = CFrame.lookAt((from + to) / 2, to)
				bolt.Color = glow(scene, index / #bolts)
				from = to
			end
			for index, star in stars do
				local share = index / #stars
				local out = math.clamp((time - 0.6) / 0.8, 0, 1) * (0.25 + share * 1.6)
				local angle = share * TAU * 1.5 + index % 2 * math.pi + time * (5 - share * 2.5)
				star.Transparency = if time > 0.6 and burst < 0 then 0 else 1
				star.Color = glow(scene, share)
				star.CFrame = CFrame.new(center)
					* frame
					* CFrame.Angles(math.rad(58), 0, 0.35)
					* CFrame.new(math.cos(angle) * out, 0, math.sin(angle) * out)
			end
		end,
	}
end

local Inspections = {}
Inspections.active = false -- vrai pendant que le joueur regarde ses propres gants

-- L'inspection qui va avec les gants de ce personnage, ou ses mains nues.
function Inspections.nameFor(model: Model): string
	local item = gloveOf(model)
	local special = item and item.Model and SPECIAL[item.Model]
	return if special and AnimationIds[special.Animation] ~= 0 then special.Animation else "Inspect"
end

local function follow(name: string, model: Model, time: () -> number?)
	local root = model:FindFirstChild("HumanoidRootPart")
	local right, left = model:FindFirstChild("RightHand"), model:FindFirstChild("LeftHand")
	local camera = Workspace.CurrentCamera
	if not root or not right or not left or not camera then
		return
	elseif not root:IsA("BasePart") or not right:IsA("BasePart") or not left:IsA("BasePart") then
		return
	elseif (root.Position - camera.CFrame.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local item = gloveOf(model)
	local special = item and item.Model and SPECIAL[item.Model]
	local paint: any = item and item.Paint
	local folder = Instance.new("Folder")
	folder.Name = "Inspection"
	folder.Parent = Workspace
	local scene: Scene = {
		Root = root,
		Right = right,
		Left = left,
		Folder = folder,
		Main = if special then Color3.fromHex(paint[special.Paint][1]) else WHITE,
		Glow = if special then Color3.fromHex(paint.Lueur[1]) else WHITE,
		Arc = item ~= nil and item.Arc == true,
		Mine = model == Players.LocalPlayer.Character,
	}
	local play = SCRIPTS[name](scene)
	if scene.Mine then
		Inspections.active = true
	end
	local nextCue = 1
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(dt)
		local now = if model.Parent then time() else nil
		if not now then
			connection:Disconnect()
			folder:Destroy()
			if scene.Mine then
				Inspections.active = false
			end
			return
		end
		local cue = play.Cues[nextCue]
		while cue and now >= cue.At do
			nextCue += 1
			cue.Run(scene)
			cue = play.Cues[nextCue]
		end
		if play.Update then
			play.Update(scene, now, dt)
		end
	end)
end

function Inspections.start()
	for name in SCRIPTS do
		Streaks.extras[name] = function(model, time)
			follow(name, model, time)
		end
	end
end

return Inspections
