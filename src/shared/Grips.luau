--!strict
-- Trouve les tyroliennes de la map (repérées par leur tag « Tyrolienne »).

local CollectionService = game:GetService("CollectionService")

export type Grip = {
	Part: BasePart,
	Start: Vector3,
	End: Vector3,
	Point: Vector3, -- point le plus proche
	Distance: number,
}

local Grips = {}

-- Les câbles sont longs sur leur axe Z.
local function ends(part: BasePart): (Vector3, Vector3)
	local half = part.CFrame.LookVector * (part.Size.Z / 2)
	return part.Position - half, part.Position + half
end

function Grips.nearest(tag: string, position: Vector3, maxDistance: number): Grip?
	local best: Grip? = nil
	local bestDistance = maxDistance
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") then
			local first, last = ends(part)
			local along = last - first
			local alpha = math.clamp((position - first):Dot(along) / along:Dot(along), 0, 1)
			local point = first + along * alpha
			local distance = (point - position).Magnitude
			if distance <= bestDistance then
				best = { Part = part, Start = first, End = last, Point = point, Distance = distance }
				bestDistance = distance
			end
		end
	end
	return best
end

return Grips
