--!strict
-- L'écusson d'un rang : une image rendue dans Blender (tools/blender/rangs.py), avec le numéro de division écrit dessus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ranks = require(ReplicatedStorage.Shared.Ranks)
local Ui = require(script.Parent.Ui)

-- Dans l'ordre de Ranks.TIERS
local IMAGES = { 92128920192407, 77338011911182, 124134550184334, 93642617587918, 124515357839314, 135623045597504, 128375205527551, 86048603203530 }
local TOP_IMAGE = 92679812255812
local TOP_LIGHT = Color3.fromRGB(255, 246, 190)
local WHITE = Color3.new(1, 1, 1)

local RankBadge = {}

-- `place` : la place dans le top des Divins.
function RankBadge.create(parent: Instance, position: UDim2, size: number, points: number, place: number?): ImageLabel
	local rank = Ranks.of(points)
	local badge = Instance.new("ImageLabel")
	badge.Name = "Rang"
	-- L'image a des ailes et des rayons autour du bouclier : elle dépasse un peu de sa place.
	local grown = math.round(size * 1.16)
	badge.Position = position - UDim2.fromOffset((grown - size) / 2, (grown - size) / 2)
	badge.Size = UDim2.fromOffset(grown, grown)
	badge.BackgroundTransparency = 1
	badge.Image = `rbxassetid://{if place then TOP_IMAGE else IMAGES[rank.Index]}`
	if place or rank.Division > 0 then
		local text = if place then tostring(place) else Ranks.NUMERALS[rank.Division]
		local label = Ui.title(badge, text, UDim2.fromScale(0, 0.3), UDim2.fromScale(1, 0.42), math.round(size * 0.3))
		label.TextColor3 = WHITE
		label.ZIndex = 2
	end
	badge.Parent = parent
	return badge
end

-- La couleur du texte pour ce rang
function RankBadge.color(points: number, place: number?): Color3
	return if place then TOP_LIGHT else Ranks.of(points).Tier.Light
end

return RankBadge
