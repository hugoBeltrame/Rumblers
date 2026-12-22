--!strict
-- Crée un personnage R15 contrôlé par le serveur (mannequins et bots).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local NpcFactory = {}

function NpcFactory.create(name: string, cframe: CFrame): (Model, BasePart)
	local description = Instance.new("HumanoidDescription")
	local model = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	model.Name = name
	model:PivotTo(cframe)
	model.Parent = Workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)
	return model, root
end

return NpcFactory
