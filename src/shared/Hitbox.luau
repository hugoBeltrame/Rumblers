--!strict
-- Trouve les combattants dans la zone d'un coup.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require("./Config")

local Hitbox = {}

-- Le serveur met l'attribut "Fighter" sur chaque joueur et chaque mannequin.
function Hitbox.fighterFrom(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	while model and not model:GetAttribute("Fighter") do
		model = model:FindFirstAncestorOfClass("Model")
	end
	return model
end

function Hitbox.find(attacker: Model, origin: Vector3, look: Vector3, attack: Config.Attack): { Model }
	local center = CFrame.lookAlong(origin, look) * CFrame.new(0, 0, -attack.Range / 2)
	local size = Vector3.new(attack.Width, attack.Height, attack.Range)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { attacker }

	local found: { Model } = {}
	for _, part in Workspace:GetPartBoundsInBox(center, size, params) do
		local model = Hitbox.fighterFrom(part)
		if model and not table.find(found, model) then
			table.insert(found, model)
		end
	end
	return found
end

function Hitbox.showDebug(origin: Vector3, look: Vector3, attack: Config.Attack)
	if not Config.Debug.ShowHitboxes or not RunService:IsStudio() then
		return
	end
	local box = Instance.new("Part")
	box.Name = "HitboxDebug"
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Material = Enum.Material.ForceField
	box.Color = Color3.fromRGB(255, 60, 60)
	box.Size = Vector3.new(attack.Width, attack.Height, attack.Range)
	box.CFrame = CFrame.lookAlong(origin, look) * CFrame.new(0, 0, -attack.Range / 2)
	box.Parent = Workspace
	Debris:AddItem(box, attack.Active + 0.1)
end

return Hitbox
