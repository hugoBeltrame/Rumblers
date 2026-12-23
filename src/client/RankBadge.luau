--!strict
-- L'écusson d'un rang : un bouclier aux couleurs du rang, avec sa division, ou une couronne pour les Divins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ranks = require(ReplicatedStorage.Shared.Ranks)
local Ui = require(script.Parent.Ui)

local GOLD: Ranks.Tier = { Name = "Top", Color = Color3.fromRGB(255, 160, 20), Light = Color3.fromRGB(255, 246, 190) }
local WHITE = Color3.new(1, 1, 1)

local RankBadge = {}

-- La largeur du bouclier à cette hauteur (0 en haut, 1 en bas)
local function widthAt(y: number): number
	return if y < 0.45 then 1 - 0.06 * math.sin(y / 0.45 * math.pi) else math.sqrt(math.max(0, 1 - ((y - 0.45) / 0.58) ^ 2))
end

-- Le bouclier est fait de lignes empilées : contrairement à une image, rien à importer, et il se découpe bien
-- dans une page qui défile.
local function shield(parent: Instance, share: number, rows: number, top: Color3, bottom: Color3)
	for row = 0, rows - 1 do
		local y = (row + 0.5) / rows
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0)
		line.Position = UDim2.fromScale(0.5, 0.5 + (row / rows - 0.5) * share)
		line.Size = UDim2.new(0.86 * share * widthAt(y), 0, share / rows, 1)
		line.BackgroundColor3 = top:Lerp(bottom, y)
		line.BorderSizePixel = 0
		line.Parent = parent
	end
end

function RankBadge.create(parent: Instance, position: UDim2, size: number, points: number, place: number?): Frame
	local rank = Ranks.of(points)
	local tier = if place then GOLD else rank.Tier
	local badge = Instance.new("Frame")
	badge.Name = "Rang"
	badge.Position = position
	badge.Size = UDim2.fromOffset(size, size)
	badge.BackgroundTransparency = 1
	local rows = math.clamp(math.round(size / 2.5), 12, 30)
	shield(badge, 1, rows, tier.Light, tier.Color)
	shield(badge, 0.84, rows, tier.Color:Lerp(Ui.INK, 0.35), tier.Color:Lerp(Ui.INK, 0.8))
	if place or rank.Division > 0 then
		local text = if place then tostring(place) else Ranks.NUMERALS[rank.Division]
		local label = Ui.title(badge, text, UDim2.fromScale(0, 0.18), UDim2.fromScale(1, 0.52), math.round(size * 0.36))
		label.TextColor3 = WHITE
		label.ZIndex = 2
	else
		Ui.icon(badge, "Chef", UDim2.fromScale(0.24, 0.18), math.round(size * 0.52), tier.Light).ZIndex = 2
	end
	badge.Parent = parent
	return badge
end

-- La couleur du texte pour ce rang
function RankBadge.color(points: number, place: number?): Color3
	return if place then GOLD.Light else Ranks.of(points).Tier.Light
end

return RankBadge
