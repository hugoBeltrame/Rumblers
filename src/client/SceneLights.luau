--!strict
-- Projecteurs et lasers. Ils se baladent au-dessus de la map, et au K.O. ils se braquent sur le corps.
-- Ils ne passent jamais devant les yeux : seul le rond de lumière descend jusqu'au sol.
-- Seulement visuel : chaque joueur les calcule chez lui.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local ClientSettings = require(script.Parent.ClientSettings)
local SceneEffects = require(script.Parent.SceneEffects)
local Stadium = require(script.Parent.Stadium)

local SEARCH_STEP = 1
local LAMP_HEIGHT = 35 -- la lumière d'un projecteur part de cette hauteur au-dessus de ce qu'il éclaire
local WHITE = Color3.new(1, 1, 1)
local WANDER_FADE = NumberSequence.new(0.75, 1)
local BODY_FADE = NumberSequence.new(0.7, 0.88)
local TURN = 2 * math.pi

local settings = Config.Scene

-- Une map et son stade
type Scene = { Ground: BasePart, Solid: RaycastParams, Projectors: number }

type Fixture = {
	Scene: Scene,
	From: Vector3,
	Phase: number,
	Target: Vector3,
	-- La pièce qui bouge : le rayon d'un laser, ou la source de lumière d'un projecteur.
	Moving: BasePart,
	Light: SpotLight?, -- nil pour un laser
	Beam: Beam?,
	BeamEnd: Attachment?,
	Number: number, -- son numéro parmi les projecteurs de la map
	Color: Color3,
}

type KnockOut = { Ground: BasePart, Position: Vector3, Body: BasePart?, StartedAt: number }

local SceneLights = {}
local fixtures: { [BasePart]: Fixture } = {}
local scenes: { [Instance]: Scene } = {}
local knockOuts: { KnockOut } = {} -- du plus récent au plus ancien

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
	local scene: Scene = { Ground = ground, Solid = params, Projectors = 0 }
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

local function createProjector(source: BasePart): (BasePart, SpotLight, Beam, Attachment)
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
	beam.Transparency = WANDER_FADE
	beam.Parent = lamp
	return lamp, light, beam, bottom
end

local function add(source: BasePart, isLaser: boolean)
	local scene = sceneOf(source)
	if not scene then
		return
	end
	local moving: BasePart
	local light: SpotLight? = nil
	local beam: Beam? = nil
	local beamEnd: Attachment? = nil
	if isLaser then
		moving = createLaser(source)
	else
		moving, light, beam, beamEnd = createProjector(source)
		scene.Projectors += 1
	end
	fixtures[source] = {
		Scene = scene,
		From = source.Position,
		Phase = source:GetAttribute("Phase") :: number? or 0,
		Target = scene.Ground.Position,
		Moving = moving,
		Light = light,
		Beam = beam,
		BeamEnd = beamEnd,
		Number = scene.Projectors,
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
			if fixture.Light then
				fixture.Scene.Projectors -= 1
			end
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

local function aim(fixture: Fixture, now: number, celebration: KnockOut?): Vector3
	if not celebration then
		return wander(fixture, now)
	elseif fixture.Light then
		return celebration.Position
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
			fixture.Beam.Transparency = if celebrating then BODY_FADE else WANDER_FADE
		end
	end
	local distance = (target - eye).Magnitude
	if celebrating then
		-- Tous les projecteurs s'additionnent au même endroit.
		light.Brightness = settings.BodyLightBrightness / math.max(1, fixture.Scene.Projectors) * strength
	else
		-- Plus doux près du joueur.
		light.Brightness = settings.SpotBrightness
			* strength
			* math.clamp(distance / settings.DimDistance, 0.25, 1)
	end
	local beam, beamEnd = fixture.Beam, fixture.BeamEnd
	if beam and beamEnd then
		-- Sur un corps, le faisceau descend jusqu'à lui, sauf si le joueur est juste à côté.
		local clearance = if celebrating then 0 else settings.BeamClearance
		beamEnd.Position = Vector3.new(0, clearance - LAMP_HEIGHT, 0)
		beam.Enabled = strength > 0
			and distance > (if celebrating then settings.SpotRadius + 4 else settings.DimDistance)
	end
end

-- Les projecteurs se partagent les corps au sol. Les lasers ne suivent que le début du dernier K.O.
local function knockOutFor(fixture: Fixture, now: number): KnockOut?
	local here: { KnockOut } = {}
	for _, current in knockOuts do
		if current.Ground == fixture.Scene.Ground then
			table.insert(here, current)
		end
	end
	if #here == 0 then
		return nil
	elseif fixture.Light then
		return here[(fixture.Number - 1) % #here + 1]
	end
	return if now - here[1].StartedAt <= settings.CelebrationTime then here[1] else nil
end

local function update(now: number, dt: number, eye: Vector3)
	for index = #knockOuts, 1, -1 do
		local current = knockOuts[index]
		local body = current.Body
		if now - current.StartedAt > settings.BodyLightTime then
			table.remove(knockOuts, index)
		elseif body and body:IsDescendantOf(Workspace) then
			-- Le corps peut encore glisser ; quand il disparaît, la lumière reste à sa dernière place.
			current.Position = body.Position
		end
	end
	local strength = ClientSettings.values.Lights / 100
	for source, fixture in fixtures do
		if not source.Parent then
			continue -- l'arène vient d'être enlevée
		end
		local celebration = knockOutFor(fixture, now)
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

-- Un K.O. : les projecteurs vont sur le corps et y restent.
function SceneLights.knockOut(position: Vector3, victim: Model)
	local ground = Stadium.groundAt(position)
	if not ground then
		return
	end
	local root = victim:FindFirstChild("HumanoidRootPart")
	table.insert(knockOuts, 1, {
		Ground = ground,
		Position = position,
		Body = if root and root:IsA("BasePart") then root else nil,
		StartedAt = Workspace:GetServerTimeNow(),
	})
	SceneEffects.celebrate()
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
