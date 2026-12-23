--!strict
-- Fabrique un modèle Blender (ReplicatedStorage.Modeles) avec ses couleurs.
-- Les sources des modèles sont dans tools/blender.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(script.Parent.Cosmetics)

-- Morceaux qui n'apparaissent que si le skin les demande
local OPTIONAL = { Pointes = true, MotifA = true, MotifB = true, MotifC = true }

local Models = {}

function Models.paint(part: BasePart, paint: Cosmetics.Paint)
	part.Color = Color3.fromHex(paint[1])
	part.Material = if paint[2] then (Enum.Material :: any)[paint[2]] else Enum.Material.SmoothPlastic
	part.Transparency = paint[3] or 0
	if paint[2] == "Metal" or paint[2] == "Foil" or paint[2] == "Glass" then
		part.Reflectance = 0.08
	end
end

-- « Corps_Metal » et « Couvercle_Metal » suivent tous les deux la peinture « Metal ».
function Models.build(name: string, paints: { [string]: Cosmetics.Paint }, options: { string }?): Model
	local model = ReplicatedStorage:WaitForChild("Modeles"):WaitForChild(name):Clone() :: Model
	for _, part in model:GetChildren() do
		local material = string.match(part.Name, "[^_]+$") :: string
		if OPTIONAL[material] and not (options and table.find(options, material)) then
			part:Destroy()
		elseif part:IsA("BasePart") and paints[material] then
			Models.paint(part, paints[material])
		end
	end
	return model
end

-- Le gant d'un skin. `side` : « D » (droite) ou « G » (gauche).
function Models.glove(item: Cosmetics.Item, side: string): Model
	return Models.build((item.Model :: string) .. side, item.Paint :: any, item.Options)
end

function Models.crate(crate: Cosmetics.Crate): Model
	return Models.build(crate.Model, crate.Paint)
end

return Models
