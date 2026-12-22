--!strict
-- Le plongeon du coup de pied vers le sol : une courte pause en l'air, puis une chute très rapide là où on vise.
-- Comme Mover, à appeler là où la physique du personnage est calculée.

local Workspace = game:GetService("Workspace")

local Config = require("./Config")
local Mover = require("./Mover")

local UP = Vector3.yAxis
local ROOT_HEIGHT = 3 -- du sol au centre d'un personnage debout
local MIN_REACH = 1 -- marge, augmentée avec la vitesse pour ne pas traverser le sol entre deux images

local settings = Config.Slam

local GroundSlam = {}

-- Le sol sous une position, à `distance` studs au maximum en dessous des pieds.
function GroundSlam.groundBelow(position: Vector3, distance: number, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(position, -UP * (ROOT_HEIGHT + distance), params)
	return if hit then hit.Position else nil
end

-- `onEnd` reçoit la position du personnage à l'atterrissage, ou rien si le plongeon a été interrompu.
function GroundSlam.dive(root: BasePart, aim: Vector3, onEnd: (landedAt: Vector3?) -> ())
	local attack = Config.Attacks.GroundSlam
	local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	local ignore = { root.Parent :: Instance }

	local flat = Vector3.new(aim.X, 0, aim.Z)
	local forward = Vector3.zero
	if flat.Magnitude > 0.01 then
		local slope = if aim.Y < -0.01 then flat.Magnitude / -aim.Y else math.huge
		forward = flat.Unit * math.min(settings.MaxForwardSpeed, settings.DiveSpeed * slope)
	end
	local reach = MIN_REACH + settings.DiveSpeed / 60

	local landedAt: Vector3? = nil
	Mover.start(root, {
		Duration = attack.Windup + attack.Active,
		Vertical = true,
		Velocity = function(elapsed)
			if elapsed < attack.Windup then
				return forward * 0.3
			end
			local onFloor = humanoid and humanoid.FloorMaterial ~= Enum.Material.Air
			if onFloor or GroundSlam.groundBelow(root.Position, reach, ignore) then
				landedAt = root.Position
				return nil
			end
			return forward - UP * settings.DiveSpeed
		end,
		OnEnd = function()
			if landedAt then
				root.AssemblyLinearVelocity = -UP * 30 -- se pose sans rebondir ni glisser
			end
			onEnd(landedAt)
		end,
	})
end

return GroundSlam
