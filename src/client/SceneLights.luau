--!strict
-- Projecteurs et lasers. Ils se baladent au-dessus de la map, et au K.O. ils se braquent sur le vainqueur.
-- Ils ne passent jamais devant les yeux : seul le rond de lumière descend jusqu'au sol.
-- Seulement visuel : chaque joueur les calcule chez lui.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local ClientSettings = require(script.Parent.ClientSettings)
local SceneEffects = require(script.Parent.SceneEffects)

local SEARCH_STEP = 1
local LAMP_HEIGHT = 35 -- la lumière d'un projecteur part de cette hauteur au-dessus de ce qu'il éclaire
local WHITE = Color3.new(1, 1, 1)
local TURN = 2 * math.pi

local settings = Config.Scene

-- Une map et son stade
type Scene = { Ground: BasePart, Solid: RaycastParams }

type Fixture = {
	Scene: Scene,
	From: Vector3,
	Phase: number,
	Target: Vector3,
	-- La pièce qui bouge : le rayon d'un laser, ou la source de lumière d'un projecteur.
	Moving: BasePart,
	Light: SpotLight?, -- nil pour un laser
	Beam: Beam?,
	Color: Color3,
}

type Spotlight = { Ground: BasePart, Position: Vector3, Winner: BasePart?, StartedAt: number }

local SceneLights = {}
local fixtures: { [BasePart]: Fixture } = {}
local scenes: { [Instance]: Scene } = {}
local knockOut: Spotlight? = nil

local function sceneOf(part: BasePart): Scene?
	local map = part.Parent
	if not map then
		return nil
	end
	local known = scenes[map]
	if known then
		return known
	end
	local ground = map:FindFirstChild("Sol")
	if not ground or not ground:IsA("BasePart") then
		return nil
	end
	-- La lumière passe à travers les vitres.
	local glass: { Instance } = {}
	for _, child in map:GetChildren() do
		if child.Name == "Vitre" then
			table.insert(glass, child)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = glass
	params.RespectCanCollide = true -- ni les personnages accrochés au décor, ni le décor
	local scene: Scene = { Ground = ground, Solid = params }
	scenes[map] = scene
	return scene
end

local function newPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function createLaser(source: BasePart): BasePart
	local ray = newPart("RayonLaser", source)
	ray.Material = Enum.Material.Neon
	ray.Color = source.Color
	return ray
end

local function createProjector(source: BasePart): (BasePart, SpotLight, Beam)
	local lamp = newPart("Lampe", source)
	lamp.Size = Vector3.one
	lamp.Transparency = 1

	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 60
	light.Angle = 2 * math.deg(math.atan(settings.SpotRadius / LAMP_HEIGHT))
	light.Color = source.Color
	light.Parent = lamp

	local top = Instance.new("Attachment")
	top.Parent = source
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, settings.BeamClearance - LAMP_HEIGHT, 0)
	bottom.Parent = lamp

	local beam = Instance.new("Beam")
	beam.Attachment0 = top
	beam.Attachment1 = bottom
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Width0 = 1.5
	beam.Width1 = settings.SpotRadius * 1.5
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(source.Color)
	beam.Transparency = NumberSequence.new(0.75, 1)
	beam.Parent = lamp
	return lamp, light, beam
end

local function add(source: BasePart, isLaser: boolean)
	local scene = sceneOf(source)
	if not scene then
		return
	end
	local moving: BasePart
	local light: SpotLight? = nil
	local beam: Beam? = nil
	if isLaser then
		moving = createLaser(source)
	else
		moving, light, beam = createProjector(source)
	end
	fixtures[source] = {
		Scene = scene,
		From = source.Position,
		Phase = source:GetAttribute("Phase") :: number? or 0,
		Target = scene.Ground.Position,
		Moving = moving,
		Light = light,
		Beam = beam,
		Color = source.Color,
	}
end

-- Les arènes apparaissent et disparaissent avec les duels : on n'allume que celle où se trouve le joueur.
local function search(from: Vector3)
	for _, tag in { "Projecteur", "Laser" } do
		for _, instance in CollectionService:GetTagged(tag) do
			local source = instance :: BasePart
			local near = source:IsDescendantOf(Workspace)
				and (source.Position - from).Magnitude < settings.ViewDistance
			if near and not fixtures[source] then
				add(source, tag == "Laser")
			end
		end
	end
	for source, fixture in table.clone(fixtures) do
		local near = source:IsDescendantOf(Workspace)
			and (fixture.From - from).Magnitude < settings.ViewDistance
		if not near then
			fixtures[source] = nil
			fixture.Moving:Destroy()
		end
	end
	for map in table.clone(scenes) do
		if not map:IsDescendantOf(Workspace) then
			scenes[map] = nil
		end
	end
end

-- Où va la lumière quand il ne se passe rien : une promenade lente sur toute la map.
local function wander(fixture: Fixture, now: number): Vector3
	local ground = fixture.Scene.Ground
	if not fixture.Light then
		-- Vers les gradins d'en face, par-dessus la map.
		local across = if fixture.From.Z > ground.Position.Z then -1 else 1
		local swing = math.sin((now / settings.LaserTime + fixture.Phase) * TURN)
		local rise = 0.5 + 0.5 * math.sin((now / settings.LaserTime * 1.3 + fixture.Phase * 2) * TURN)
		return Vector3.new(
			ground.Position.X + swing * ground.Size.X * 0.8,
			fixture.From.Y + 2 + rise * settings.LaserRise,
			ground.Position.Z + across * (ground.Size.Z / 2 + 20)
		)
	end
	local time = settings.SpotTime
	local x = math.sin((now / time + fixture.Phase) * TURN) * ground.Size.X * 0.42
	local z = math.sin((now / time * 0.7 + fixture.Phase * 0.5) * TURN) * ground.Size.Z * 0.42
	return ground.Position + Vector3.new(x, ground.Size.Y / 2, z)
end

local function aim(fixture: Fixture, now: number, celebration: Spotlight?): Vector3
	if not celebration then
		return wander(fixture, now)
	elseif fixture.Light then
		local winner = celebration.Winner
		return if winner and winner.Parent then winner.Position else celebration.Position
	end
	-- Les lasers forment un cercle qui tourne et s'agrandit, haut au-dessus du K.O.
	local elapsed = now - celebration.StartedAt
	local radius = 3 + 5 * elapsed
	local angle = (fixture.Phase + elapsed * 0.4) * TURN
	local position = celebration.Position
	return Vector3.new(
		position.X + math.cos(angle) * radius,
		math.max(fixture.From.Y, position.Y + settings.BeamClearance),
		position.Z + math.sin(angle) * radius
	)
end

local function updateLaser(fixture: Fixture, strength: number)
	-- Un peu plus loin que la cible : le laser se perd dans le public.
	local length = (fixture.Target - fixture.From).Magnitude * 1.15
	local width = settings.LaserWidth
	fixture.Moving.Transparency = 1 - 0.55 * strength
	fixture.Moving.Size = Vector3.new(width, width, length)
	fixture.Moving.CFrame = CFrame.lookAt(fixture.From, fixture.Target) * CFrame.new(0, 0, -length / 2)
end

local function updateProjector(
	fixture: Fixture,
	light: SpotLight,
	celebrating: boolean,
	eye: Vector3,
	strength: number
)
	local target = fixture.Target
	-- Éclaire le dessus des blocs, pas l'intérieur.
	local above = Vector3.new(target.X, fixture.Scene.Ground.Position.Y + 60, target.Z)
	local hit = Workspace:Raycast(above, Vector3.new(0, -80, 0), fixture.Scene.Solid)
	local height = if hit and not celebrating then hit.Position.Y else target.Y
	fixture.Moving.CFrame = CFrame.new(target.X, height + LAMP_HEIGHT, target.Z)

	local color = if celebrating then WHITE else fixture.Color
	if light.Color ~= color then
		light.Color = color
		if fixture.Beam then
			fixture.Beam.Color = ColorSequence.new(color)
		end
	end
	-- Plus doux près du joueur. Au K.O. tous les projecteurs s'additionnent au même endroit.
	local distance = (target - eye).Magnitude
	local dim = math.clamp(distance / settings.DimDistance, 0.25, 1)
	light.Brightness = settings.SpotBrightness * strength * dim * (if celebrating then 0.5 else 1)
	if fixture.Beam then
		fixture.Beam.Enabled = strength > 0 and distance > settings.DimDistance
	end
end

local function update(now: number, dt: number, eye: Vector3)
	local current = knockOut
	if current and now - current.StartedAt > settings.CelebrationTime then
		current = nil
		knockOut = nil
	end
	local strength = ClientSettings.values.Lights / 100
	for source, fixture in fixtures do
		if not source.Parent then
			continue -- l'arène vient d'être enlevée
		end
		local celebration = if current and current.Ground == fixture.Scene.Ground then current else nil
		local speed = if celebration then 9 else 2.5
		fixture.Target = fixture.Target:Lerp(aim(fixture, now, celebration), 1 - math.exp(-speed * dt))
		local light = fixture.Light
		if light then
			updateProjector(fixture, light, celebration ~= nil, eye, strength)
		else
			updateLaser(fixture, strength)
		end
	end
end

-- Un K.O. : la fête, seulement dans le stade où il a eu lieu.
function SceneLights.knockOut(position: Vector3, winner: Model?)
	for _, fixture in fixtures do
		local ground = fixture.Scene.Ground
		local offset = position - ground.Position
		if math.abs(offset.X) <= ground.Size.X / 2 and math.abs(offset.Z) <= ground.Size.Z / 2 then
			local root = winner and winner:FindFirstChild("HumanoidRootPart")
			knockOut = {
				Ground = ground,
				Position = position,
				Winner = if root and root:IsA("BasePart") then root else nil,
				StartedAt = Workspace:GetServerTimeNow(),
			}
			SceneEffects.celebrate()
			return
		end
	end
end

function SceneLights.start()
	local nextSearch = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local now = Workspace:GetServerTimeNow()
		if now >= nextSearch then
			nextSearch = now + SEARCH_STEP
			search(camera.CFrame.Position)
		end
		update(now, dt, camera.CFrame.Position)
	end)
end

return SceneLights
