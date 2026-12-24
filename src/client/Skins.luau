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

local WRIST = 0.1316 -- les gants sont dessinés pour un bras de 1 stud de large, avec le poignet à cette hauteur au-dessus de leur centre
-- En première personne, nos propres gants (et les bras dedans) sont plus petits pour ne pas cacher l'écran.
-- Les autres joueurs les voient en taille normale : une taille changée sur ce client n'est pas envoyée au serveur.
local OWN_SCALE = 0.76
local OWN_SCALES: { [string]: number } = { -- les gants les plus gros
	GantBeta = 0.67,
	GantRoi = 0.65,
	GantAnge = 0.67,
	GantFauve = 0.67,
	GantCristal = 0.69,
	GantDragon = 0.69,
	GantPunk = 0.69,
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

-- Vrai si la taille de ce morceau de bras est celle qu'on lui a donnée, et pas une nouvelle venue du serveur.
local function isOurs(limb: BasePart): boolean
	local slim = limb:GetAttribute("TailleFine")
	return typeof(slim) == "Vector3" and limb.Size:FuzzyEq(slim, 1e-3)
end

local function normalSize(limb: BasePart): Vector3
	local normal = limb:GetAttribute("TailleNormale")
	return if typeof(normal) == "Vector3" and isOurs(limb) then normal else limb.Size
end

-- Affine les bras de ce personnage jusqu'à cette épaisseur ; nil leur rend leur taille.
-- La longueur ne change pas : les coups restent à leur place.
local function slimArms(character: Model, width: number?)
	for _, side in { "Left", "Right" } do
		for _, name in { "UpperArm", "LowerArm" } do
			local limb = character:WaitForChild(side .. name, 5)
			if limb and limb:IsA("BasePart") then
				local size = normalSize(limb)
				local scale = if width then math.min(1, width / math.max(size.X, size.Z)) else 1
				limb.Size = size * Vector3.new(scale, 1, scale)
				limb:SetAttribute("TailleNormale", size)
				limb:SetAttribute("TailleFine", limb.Size)
			end
		end
	end
end

local function showHands(character: Model, shown: boolean)
	for _, name in { "LeftHand", "RightHand" } do
		local hand = character:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			hand.Transparency = if shown then 0 else 1
		end
	end
end

-- Le milieu de l'avant-bras à cet endroit, vu depuis `place` (repère du bras) : il est rarement pile sur l'articulation.
local function armCentre(lower: BasePart, place: CFrame): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lower }
	local queried = lower.CanQuery
	lower.CanQuery = true
	local world = lower.CFrame * place
	local centre = Vector3.zero
	for _, axis in { Vector3.xAxis, Vector3.zAxis } do
		local plus = Workspace:Raycast(world * (axis * 2), world:VectorToWorldSpace(axis * -4), params)
		local minus = Workspace:Raycast(world * (axis * -2), world:VectorToWorldSpace(axis * 4), params)
		if plus and minus then
			centre += axis * (minus.Distance - plus.Distance) / 2
		end
	end
	lower.CanQuery = queried
	return centre
end

-- Le gant se place d'après le poignet et la direction de l'avant-bras, jamais d'après la main : sa forme et son centre
-- changent beaucoup d'un avatar à l'autre. La main est cachée, elle dépasserait du gant.
local function wearSide(character: Model, item: Cosmetics.Item, side: string, name: string, own: boolean): Model?
	local hand = character:WaitForChild(name .. "Hand", 5)
	local lower = character:WaitForChild(name .. "LowerArm", 5)
	if not hand or not lower or not hand:IsA("BasePart") or not lower:IsA("BasePart") then
		return nil
	end
	local ours = hand:WaitForChild(name .. "WristRigAttachment", 5)
	local theirs = lower:WaitForChild(name .. "WristRigAttachment", 5)
	local elbow = lower:WaitForChild(name .. "ElbowRigAttachment", 5)
	if not ours or not theirs or not elbow or not ours:IsA("Attachment") or not theirs:IsA("Attachment") or not elbow:IsA("Attachment") then
		return nil
	end
	local size = normalSize(lower)
	local scale = if own
		then OWN_SCALES[item.Model :: string] or OWN_SCALE
		else math.clamp(math.max(size.X, size.Z), 0.7, 1.5)
	-- Sur beaucoup d'avatars, l'avant-bras est dessiné en biais : le gant suit le bras.
	local along = CFrame.fromRotationBetweenVectors(-Vector3.yAxis, (theirs.Position - elbow.Position).Unit)
	local centre = armCentre(lower, CFrame.new(theirs.Position) * along * CFrame.new(0, 0.1, 0))
	local place = along * CFrame.new(centre.X, -WRIST * scale, centre.Z)
	local fromHand = CFrame.new(ours.Position) * place
	local fromLower = CFrame.new(theirs.Position) * place

	local model = Skins.glove(item, side)
	model:ScaleTo(scale)
	model:PivotTo(hand.CFrame * fromHand)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CastShadow = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = hand, part
			-- Le poignet du gant suit l'avant-bras : sinon la peau le traverse dès que la main se plie.
			if string.find(part.Name, "^Poignet_") then
				part.CFrame = lower.CFrame * fromLower * (hand.CFrame * fromHand):ToObjectSpace(part.CFrame)
				weld.Part0 = lower
			end
			weld.Parent = part
			part.Anchored = false
		end
	end
	return model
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
			slimArms(character, nil)
		end
		showHands(character, true)
		return
	end
	if own then
		slimArms(character, (OWN_SCALES[item.Model :: string] or OWN_SCALE) * 0.92) -- un peu de jeu dans le gant
	end
	local folder = Instance.new("Folder")
	folder.Name = Skins.FOLDER
	for side, name in { D = "Right", G = "Left" } do
		local model = wearSide(character, item, side, name, own)
		if not model then
			folder:Destroy()
			return
		end
		model.Parent = folder
	end
	-- Le skin a pu changer, ou le personnage disparaître, pendant l'attente des mains.
	if character:GetAttribute("Gants") == id and character.Parent then
		local other = character:FindFirstChild(Skins.FOLDER)
		if other then
			other:Destroy()
		end
		folder.Parent = character
		showHands(character, false)
	else
		folder:Destroy()
	end
end

-- L'avatar peut arriver ou changer après le personnage : ses bras changent alors de forme, et les gants se replacent.
local function watchArms(model: Model, refresh: () -> ())
	local function follow(limb: Instance)
		if limb:IsA("BasePart") and (string.find(limb.Name, "LowerArm$") or string.find(limb.Name, "UpperArm$") or string.find(limb.Name, "Hand$")) then
			limb:GetPropertyChangedSignal("Size"):Connect(function()
				if not isOurs(limb) then
					refresh()
				end
			end)
			return true
		end
		return false
	end
	model.ChildAdded:Connect(function(child)
		if follow(child) then
			refresh()
		end
	end)
	for _, child in model:GetChildren() do
		follow(child)
	end
end

local function watch(model: Instance)
	if model:IsA("Model") and model:WaitForChild("Humanoid", 5) then
		model:GetAttributeChangedSignal("Gants"):Connect(function()
			wear(model)
		end)
		wear(model)
		local waiting = false
		watchArms(model, function()
			if not waiting then
				waiting = true
				task.delay(0.1, function() -- tous les morceaux changent en même temps
					waiting = false
					if model.Parent then
						wear(model)
					end
				end)
			end
		end)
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
