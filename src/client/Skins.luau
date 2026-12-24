--!strict
-- Met les gants 3D sur les mains de tous les combattants. Le serveur écrit le skin porté dans l'attribut « Gants »
-- du personnage. S'occupe aussi des skins arc-en-ciel et des petites vitrines 3D des menus.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Config = require(ReplicatedStorage.Shared.Config)
local Models = require(ReplicatedStorage.Shared.Models)

local HAND = Vector3.new(0.984, 0.316, 1.028) -- la main pour laquelle les gants sont dessinés
-- En première personne, nos propres gants (et les bras dedans) sont plus petits pour ne pas cacher l'écran.
-- Les autres joueurs les voient en taille normale : une taille changée sur ce client n'est pas envoyée au serveur.
local OWN_SCALE = 0.68
local OWN_SCALES: { [string]: number } = { -- les gants les plus gros
	GantBeta = 0.6,
	GantRoi = 0.58,
	GantAnge = 0.6,
	GantFauve = 0.6,
	GantCristal = 0.62,
	GantDragon = 0.62,
	GantPunk = 0.62,
}
local COLOR_STEP = 1 / 15
local RAINBOW_TIME = 4

local Skins = {}
Skins.FOLDER = "GantsPortes"

local rainbow: { [BasePart]: number } = {}

local function addRainbow(model: Model)
	for index, part in model:GetChildren() do
		if part:IsA("BasePart") and (part.Material == Enum.Material.Neon or part.Name == "Gemme") then
			rainbow[part] = index * 0.13
			part.Destroying:Once(function()
				rainbow[part] = nil
			end)
		end
	end
end

function Skins.glove(item: Cosmetics.Item, side: string): Model
	local model = Models.glove(item, side)
	if item.Arc then
		addRainbow(model)
	end
	return model
end

-- L'avant-bras et sa place par rapport à la main quand le poignet est droit.
local function forearm(character: Model, hand: BasePart, side: string): (BasePart?, CFrame)
	local lower = character:WaitForChild(side .. "LowerArm", 5)
	local ours = hand:FindFirstChild(side .. "WristRigAttachment")
	local theirs = lower and lower:FindFirstChild(side .. "WristRigAttachment")
	if lower and lower:IsA("BasePart") and ours and ours:IsA("Attachment") and theirs and theirs:IsA("Attachment") then
		return lower, ours.CFrame * theirs.CFrame:Inverse()
	end
	return nil, CFrame.identity
end

-- Affine les bras de ce personnage ; 1 leur rend leur taille. L'épaisseur change, pas la longueur : les coups restent à leur place.
local function slimArms(character: Model, scale: number)
	for _, side in { "Left", "Right" } do
		for _, name in { "UpperArm", "LowerArm", "Hand" } do
			local limb = character:WaitForChild(side .. name, 5)
			if limb and limb:IsA("BasePart") then
				local normal, slim = limb:GetAttribute("TailleNormale"), limb:GetAttribute("TailleFine")
				-- Le serveur a pu redonner une taille au personnage entre-temps.
				local size = if typeof(normal) == "Vector3" and typeof(slim) == "Vector3" and limb.Size:FuzzyEq(slim, 1e-3) then normal else limb.Size
				limb.Size = size * (if name == "Hand" then Vector3.one * scale else Vector3.new(scale, 1, scale))
				limb:SetAttribute("TailleNormale", size)
				limb:SetAttribute("TailleFine", limb.Size)
			end
		end
	end
end

local function wear(character: Model)
	local own = Config.Camera.Mode == "FirstPerson" and character.Name == Players.LocalPlayer.Name -- LocalPlayer.Character peut arriver après le personnage
	local old = character:FindFirstChild(Skins.FOLDER)
	if old then
		old:Destroy()
	end
	local id = character:GetAttribute("Gants")
	local item = if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
	if not item or item.Kind ~= "Gants" then
		if own then
			slimArms(character, 1)
		end
		return
	end
	if own then
		slimArms(character, OWN_SCALES[item.Model :: string] or OWN_SCALE)
	end
	local folder = Instance.new("Folder")
	folder.Name = Skins.FOLDER
	for side, name in { D = "RightHand", G = "LeftHand" } do
		local hand = character:WaitForChild(name, 5)
		if not hand or not hand:IsA("BasePart") then
			folder:Destroy()
			return
		end
		local lower, straight = forearm(character, hand, if side == "D" then "Right" else "Left")
		local model = Skins.glove(item, side)
		model:ScaleTo(math.clamp((hand.Size.X / HAND.X + hand.Size.Z / HAND.Z) / 2, if own then 0.45 else 0.7, 1.5))
		model:PivotTo(hand.CFrame)
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.CastShadow = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = hand, part
				-- Le poignet du gant suit l'avant-bras : sinon la peau le traverse dès que la main se plie.
				if lower and string.find(part.Name, "^Poignet_") then
					part.CFrame = lower.CFrame * (hand.CFrame * straight):ToObjectSpace(part.CFrame)
					weld.Part0 = lower
				end
				weld.Parent = part
				part.Anchored = false
			end
		end
		model.Parent = folder
	end
	-- Le skin a pu changer, ou le personnage disparaître, pendant l'attente des mains.
	if character:GetAttribute("Gants") == id and character.Parent then
		folder.Parent = character
	else
		folder:Destroy()
	end
end

local function watch(model: Instance)
	if model:IsA("Model") and model:WaitForChild("Humanoid", 5) then
		model:GetAttributeChangedSignal("Gants"):Connect(function()
			wear(model)
		end)
		wear(model)
	end
end

-- La couleur d'un objet dans les menus et les effets ; elle change sans arrêt pour un arc-en-ciel.
function Skins.colors(item: Cosmetics.Item): { Color3 }
	if item.Arc then
		local hue = os.clock() / RAINBOW_TIME
		return { Color3.fromHSV(hue % 1, 0.75, 1), Color3.fromHSV((hue + 0.3) % 1, 0.75, 1) }
	end
	return item.Colors or { Color3.new(1, 1, 1), Color3.new(1, 1, 1) }
end

-- Une petite fenêtre 3D avec le modèle dedans. `dark` : en silhouette, pour ce que le joueur n'a pas.
function Skins.viewport(parent: Instance, model: Model, position: UDim2, size: UDim2, turn: CFrame, dark: boolean?): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(150, 155, 190)
	frame.LightColor = Color3.new(1, 1, 1)
	frame.LightDirection = Vector3.new(-1, -1.4, -1)
	if dark then
		frame.ImageColor3 = Color3.fromRGB(38, 44, 84)
	end
	model:PivotTo(turn)
	model.Parent = frame
	local box, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = extents.Magnitude / 2 / math.tan(math.rad(15)) * 0.92
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0, 0, distance), box.Position)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

-- Le gant droit, poing vers le haut et dos de la main vers nous.
Skins.GLOVE_TURN = CFrame.Angles(math.rad(12), math.rad(-62), 0) * CFrame.Angles(math.rad(180), 0, 0)
-- Un objet de finisher ou d'effet, de face et un peu tourné
Skins.OBJECT_TURN = CFrame.Angles(math.rad(12), 0, 0) * CFrame.Angles(0, math.rad(180 + 18), 0)
Skins.CRATE_TURN = CFrame.Angles(math.rad(16), 0, 0) * CFrame.Angles(0, math.rad(180 + 28), 0)

function Skins.start()
	Workspace.ChildAdded:Connect(watch)
	for _, child in Workspace:GetChildren() do
		if child:FindFirstChildOfClass("Humanoid") then
			task.spawn(watch, child)
		end
	end
	local nextStep = 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now < nextStep then
			return
		end
		nextStep = now + COLOR_STEP
		for part, phase in rainbow do
			part.Color = Color3.fromHSV((now / RAINBOW_TIME + phase) % 1, 0.75, 1)
		end
	end)
end

return Skins
