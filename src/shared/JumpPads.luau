--!strict
-- Les jump pads de la map (repérés par leur tag « JumpPad »). Leur attribut « Hauteur » dit de combien ils font monter.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local FEET = 3 -- du centre du personnage jusqu'au sol
local REACH = 0.4 -- on n'a pas besoin d'être pile au-dessus

local JumpPads = {}
local pads: { [BasePart]: boolean } = {}

local function add(instance: Instance)
	if instance:IsA("BasePart") then
		pads[instance] = true
	end
end
for _, instance in CollectionService:GetTagged("JumpPad") do
	add(instance)
end
CollectionService:GetInstanceAddedSignal("JumpPad"):Connect(add)
CollectionService:GetInstanceRemovedSignal("JumpPad"):Connect(function(instance)
	pads[instance :: BasePart] = nil
end)

-- Le jump pad sous les pieds d'un personnage. `root` : le centre du personnage.
function JumpPads.under(root: Vector3): BasePart?
	for pad in pads do
		local offset = root - pad.Position
		local radius = pad.Size.Y / 2 + REACH
		if
			offset.Y > 1
			and offset.Y < FEET + 1.3
			and offset.X * offset.X + offset.Z * offset.Z < radius * radius
			and pad:IsDescendantOf(Workspace)
		then
			return pad
		end
	end
	return nil
end

function JumpPads.nearest(position: Vector3, maxDistance: number): BasePart?
	local best: BasePart? = nil
	local bestDistance = maxDistance
	for pad in pads do
		local distance = (pad.Position - position).Magnitude
		if distance < bestDistance and pad:IsDescendantOf(Workspace) then
			best, bestDistance = pad, distance
		end
	end
	return best
end

-- La vitesse vers le haut qui fait monter d'autant.
function JumpPads.speed(pad: BasePart): number
	local rise: number = pad:GetAttribute("Hauteur") :: any or 15
	return math.sqrt(2 * Workspace.Gravity * rise)
end

return JumpPads
