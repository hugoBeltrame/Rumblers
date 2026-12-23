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

-- L'objet 3D d'un finisher, d'un effet ou d'un titre. Le nom d'un titre est écrit des deux côtés de sa plaque.
function Models.object(item: Cosmetics.Item): Model
	local model = Models.build(item.Model :: string, item.Paint :: any)
	local screen = model:FindFirstChild("Ecran")
	if item.Kind == "Titre" and screen and screen:IsA("BasePart") then
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(400, 104)
			gui.LightInfluence = 0
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(0.94, 0.8)
			label.Position = UDim2.fromScale(0.03, 0.1)
			label.BackgroundTransparency = 1
			label.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy)
			label.TextScaled = true
			label.TextColor3 = (item.Colors :: { Color3 })[1]
			label.Text = item.Name
			label.Parent = gui
			gui.Parent = screen
		end
	end
	return model
end

function Models.crate(crate: Cosmetics.Crate): Model
	return Models.build(crate.Model, crate.Paint)
end

return Models
