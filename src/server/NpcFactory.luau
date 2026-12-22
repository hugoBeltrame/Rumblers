--!strict
-- Crée un personnage R15 contrôlé par le serveur (mannequins et bots).

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SKIN = Color3.fromRGB(235, 235, 242)
local SHIRT = Color3.fromRGB(110, 115, 135)

local NpcFactory = {}

function NpcFactory.create(name: string, cframe: CFrame): (Model, BasePart)
	local description = Instance.new("HumanoidDescription")
	-- Sans couleurs, Roblox crée un personnage tout noir.
	description.HeadColor = SKIN
	description.LeftArmColor, description.RightArmColor = SKIN, SKIN
	description.LeftLegColor, description.RightLegColor = SKIN, SKIN
	description.TorsoColor = SHIRT
	local model = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	model.Name = name
	model:PivotTo(cframe)
	model.Parent = Workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)
	return model, root
end

return NpcFactory
