--!strict
-- Le spectacle : vagues de lumière sur les néons et faisceaux qui se balancent. Seulement visuel.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local WHITE = Color3.new(1, 1, 1)
local NEON_STEP = 1 / 15 -- inutile de changer les couleurs à chaque image
local SEARCH_STEP = 1 -- les arènes apparaissent et disparaissent avec les duels

type Neon = { Part: BasePart, Color: Color3, Dark: Color3, Phase: number }
type Fan = { Part: BasePart, Base: CFrame, Phase: number }
type Beam = { Part: BasePart, Base: CFrame, Offset: CFrame, Phase: number }

local SceneEffects = {}
local settings = Config.Scene
local neons: { [BasePart]: Neon } = {}
local beams: { [BasePart]: Beam } = {}
local nearNeons: { Neon } = {}
local nearBeams: { Beam } = {}
local nearFans: { Fan } = {}
local fans: { [BasePart]: Fan } = {}
local celebrationEnd = 0
local pulseAt = -math.huge
local fansSeated = true

local function phaseOf(part: BasePart): number
	return part:GetAttribute("Phase") :: number? or 0
end

-- Garde la couleur et la position d'origine de chaque pièce, et ne retient que celles qui sont proches.
local function search(from: Vector3)
	local knownNeons, knownBeams, knownFans = neons, beams, fans
	neons, beams, fans = {}, {}, {}
	nearNeons, nearBeams, nearFans = {}, {}, {}
	for _, instance in CollectionService:GetTagged("NeonAnime") do
		local part = instance :: BasePart
		if not part:IsDescendantOf(Workspace) then
			continue
		end
		local neon: Neon = knownNeons[part]
			or {
				Part = part,
				Color = part.Color,
				Dark = Color3.new():Lerp(part.Color, settings.DimLevel),
				Phase = phaseOf(part),
			}
		neons[part] = neon
		if (part.Position - from).Magnitude < settings.ViewDistance then
			table.insert(nearNeons, neon)
		end
	end
	for _, instance in CollectionService:GetTagged("Public") do
		local part = instance :: BasePart
		if not part:IsDescendantOf(Workspace) then
			continue
		end
		local fan: Fan = knownFans[part] or { Part = part, Base = part.CFrame, Phase = phaseOf(part) }
		fans[part] = fan
		if (fan.Base.Position - from).Magnitude < settings.ViewDistance then
			table.insert(nearFans, fan)
		end
	end
	for _, instance in CollectionService:GetTagged("Faisceau") do
		local part = instance :: BasePart
		if not part:IsDescendantOf(Workspace) then
			continue
		end
		local toBase = CFrame.new(0, 0, -part.Size.Z / 2)
		local beam: Beam = knownBeams[part]
			or {
				Part = part,
				Base = part.CFrame * toBase,
				Offset = toBase:Inverse(),
				Phase = phaseOf(part),
			}
		beams[part] = beam
		if (beam.Base.Position - from).Magnitude < settings.ViewDistance then
			table.insert(nearBeams, beam)
		end
	end
end

local function updateNeons(now: number)
	-- Après un K.O. tout s'allume, vire au blanc un instant, puis redescend doucement.
	local boost = math.clamp(celebrationEnd - now, 0, 1)
	local white = 0.7 * math.clamp(1 - (now - celebrationEnd + settings.CelebrationTime), 0, 1) * boost
	-- Un gros coup donne une petite vague.
	boost = math.max(boost, 0.7 * math.clamp(1 - (now - pulseAt), 0, 1))
	for _, neon in nearNeons do
		local wave = 0.5 + 0.5 * math.cos((now / settings.WaveTime - neon.Phase) * 2 * math.pi)
		local color = neon.Dark:Lerp(neon.Color, math.max(wave, boost))
		neon.Part.Color = if white > 0 then color:Lerp(WHITE, white) else color
	end
end

local function updateBeams(now: number)
	local swing = math.rad(settings.BeamSwing)
	for _, beam in nearBeams do
		local angle = (now / settings.BeamTime + beam.Phase) * 2 * math.pi
		local tilt = CFrame.Angles(math.sin(angle) * swing, math.cos(angle) * swing, 0)
		beam.Part.CFrame = beam.Base * tilt * beam.Offset
	end
end

-- Le public saute au K.O., chacun à son rythme, et se rassoit à la fin.
local function updateFans(now: number)
	local energy = math.clamp(celebrationEnd - now, 0, 1)
	if energy == 0 and fansSeated then
		return
	end
	fansSeated = energy == 0
	local parts: { BasePart } = {}
	local places: { CFrame } = {}
	for _, fan in nearFans do
		local jump = math.abs(math.sin((now * 1.3 + fan.Phase) * math.pi * 2)) * settings.JumpHeight * energy
		table.insert(parts, fan.Part)
		table.insert(places, fan.Base + Vector3.new(0, jump, 0))
	end
	Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Jamais plus d'une fois par seconde, pour ne pas faire clignoter le stade.
function SceneEffects.pulse()
	local now = Workspace:GetServerTimeNow()
	if now - pulseAt >= 1 then
		pulseAt = now
	end
end

function SceneEffects.celebrate()
	celebrationEnd = Workspace:GetServerTimeNow() + settings.CelebrationTime
end

function SceneEffects.start()
	local nextSearch, nextNeon = 0, 0
	RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		-- L'heure du serveur : tout le monde voit le même spectacle.
		local now = Workspace:GetServerTimeNow()
		if now >= nextSearch then
			nextSearch = now + SEARCH_STEP
			search(camera.CFrame.Position)
		end
		if now >= nextNeon then
			nextNeon = now + NEON_STEP
			updateNeons(now)
			updateFans(now)
		end
		updateBeams(now)
	end)
end

return SceneEffects
