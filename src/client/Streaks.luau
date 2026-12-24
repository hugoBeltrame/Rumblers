--!strict
-- Le style cartoon : traînées blanches derrière les mains et les pieds, traits de vitesse, étoiles d'impact.
-- Suit les animations jouées par tous les combattants. Seulement visuel.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimationIds = require(ReplicatedStorage.Shared.AnimationIds)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Shockwave = require(script.Parent.Shockwave)
local Skins = require(script.Parent.Skins)

local WHITE = Color3.fromRGB(250, 250, 255)
local YELLOW = Color3.fromRGB(255, 205, 70)
local BRUSHES = 5 -- traits fins par main ou par pied, comme des coups de pinceau
local MAX_DISTANCE = 150
local LINES_EVERY = 0.04

local HANDS = { "LeftHand", "RightHand" }
local FEET = { "LeftFoot", "RightFoot" }
local ALL = { "LeftHand", "RightHand", "LeftFoot", "RightFoot" }

type Window = { From: number, To: number, Limbs: { string } }
type Lines = { Direction: Vector3, From: number, To: number, Low: number, High: number }
type Style = { Windows: { Window }?, Lines: Lines?, Ring: number? }

-- Moments (en secondes dans l'animation) où le membre va si vite qu'il devient une traînée.
local STYLES: { [string]: Style } = {
	Run = { Windows = { { From = 0.19, To = 0.25, Limbs = ALL }, { From = 0.42, To = 0.467, Limbs = ALL } } },
	Punch1 = { Windows = { { From = 0.02, To = 0.09, Limbs = { "LeftHand" } } } },
	Punch2 = { Windows = { { From = 0.02, To = 0.09, Limbs = { "RightHand" } } } },
	Punch3 = { Windows = { { From = 0.04, To = 0.12, Limbs = { "LeftHand" } } } },
	Punch4 = { Windows = { { From = 0.06, To = 0.14, Limbs = { "RightHand" } } } },
	FrontKick = { Windows = { { From = 0.06, To = 0.14, Limbs = { "RightFoot" } } } },
	Jump = { Ring = 7, Lines = { Direction = -Vector3.yAxis, From = 0, To = 0.1, Low = -4.5, High = -1.5 } },
	DoubleJump = {
		Windows = { { From = 0.08, To = 0.15, Limbs = ALL } },
		Ring = 8,
		Lines = { Direction = -Vector3.yAxis, From = 0.05, To = 0.17, Low = -4.5, High = -2 },
	},
	WallJump = {
		Windows = { { From = 0, To = 0.07, Limbs = FEET } },
		Lines = { Direction = Vector3.new(0, -0.6, 1), From = 0, To = 0.12, Low = -3.5, High = 0 },
	},
	ChargedPunch = { Windows = { { From = 0.03, To = 0.12, Limbs = { "RightHand" } } }, Ring = 5 },
	DodgeForward = { Lines = { Direction = Vector3.zAxis, From = 0, To = 0.15, Low = -2.4, High = 1.4 } },
	DodgeBack = { Lines = { Direction = -Vector3.zAxis, From = 0, To = 0.15, Low = -2.4, High = 1.4 } },
	DodgeLeft = { Lines = { Direction = Vector3.xAxis, From = 0, To = 0.15, Low = -2.4, High = 1.4 } },
	DodgeRight = { Lines = { Direction = -Vector3.xAxis, From = 0, To = 0.15, Low = -2.4, High = 1.4 } },
	Zipline = { Lines = { Direction = Vector3.zAxis, From = 0, To = math.huge, Low = -2.5, High = 1.5 } },
	Slide = { Lines = { Direction = Vector3.zAxis, From = 0, To = math.huge, Low = -2.8, High = -0.6 } },
	WallRunLeft = {
		Windows = { { From = 0.16, To = 0.21, Limbs = FEET }, { From = 0.36, To = 0.4, Limbs = FEET } },
		Lines = { Direction = Vector3.zAxis, From = 0, To = math.huge, Low = -2.5, High = 1.5 },
	},
	GroundSlam = {
		Windows = { { From = 0.07, To = 0.14, Limbs = FEET } },
		Lines = { Direction = Vector3.yAxis, From = 0.1, To = math.huge, Low = -3, High = 0.5 },
	},
	GroundSlamLand = { Windows = { { From = 0, To = 0.06, Limbs = HANDS } } },
}
STYLES.WallRunRight = STYLES.WallRunLeft

-- Les effets de coup qui lancent aussi des petits cubes
local pixels: { [{ Color3 }]: boolean } = {}
for _, item in Cosmetics.LIST do
	if item.Pixels and item.Colors then
		pixels[item.Colors] = true
	end
end

local names: { [string]: string } = {}
for name, id in AnimationIds do
	if id ~= 0 then
		names[tostring(id)] = name
	end
end

type Rig = { [string]: { Trail } }
local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any

local Streaks = {}

-- Ce que d'autres modules ajoutent à une animation : nom de l'animation -> fonction (voir Inspections).
Streaks.extras = {} :: { [string]: (model: Model, time: () -> number?) -> () }

-- Un trait en forme de feuille, qui glisse vers l'avant puis s'efface. `parent` : une vitrine, au lieu de la map.
function Streaks.leaf(
	from: Vector3,
	direction: Vector3,
	length: number,
	width: number,
	travel: number,
	life: number,
	color: Color3,
	parent: Instance?
)
	local part = Shockwave.newPart(Vector3.new(width, width, length), from, color)
	part.CFrame = CFrame.lookAlong(from, direction)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = parent or Workspace
	local info = TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(part, info, {
		CFrame = part.CFrame + direction.Unit * travel,
		Size = Vector3.new(0.05, 0.05, length * 0.4),
		Transparency = 0.6,
	}):Play()
	Debris:AddItem(part, life)
end

-- Les deux couleurs de l'effet de coup que porte ce combattant (attribut « Effet »), s'il en a un.
function Streaks.colorsOf(model: Model?): { Color3 }?
	local id = model and model:GetAttribute("Effet")
	local item = if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
	return if item then Skins.colors(item) else nil
end

-- Un petit cube qui saute du coup, puis rétrécit.
function Streaks.pixel(position: Vector3, size: number, color: Color3, parent: Instance?)
	local direction = Random.new():NextUnitVector()
	local cube = Shockwave.newPart(Vector3.one * size * (0.05 + math.random() * 0.05), position + direction * size * 0.12, color)
	cube.Parent = parent or Workspace
	local life = 0.3 + math.random() * 0.2
	TweenService:Create(cube, TweenInfo.new(life, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Position = position + direction * size * (0.35 + math.random() * 0.25),
	}):Play()
	TweenService:Create(cube, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 0.03 }):Play()
	Debris:AddItem(cube, life)
end

-- L'étoile d'un coup qui touche : des feuilles face à la caméra, blanches et jaunes ou aux couleurs de l'effet.
function Streaks.star(position: Vector3, size: number, colors: { Color3 }?)
	local first, second = WHITE, YELLOW
	if colors then
		first, second = colors[2], colors[1]
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local count = 11
	for i = 1, count do
		local angle = (i + (math.random() - 0.5) * 0.5) / count * 2 * math.pi
		local direction = camera.CFrame.RightVector * math.cos(angle) + camera.CFrame.UpVector * math.sin(angle)
		local length = size * (0.25 + math.random() * 0.2)
		local color = if i % 2 == 0 then second else first
		Streaks.leaf(position + direction * size * 0.25, direction, length, size * 0.07, size * 0.45, 0.16, color)
	end
	if colors and pixels[colors] then
		for index = 1, 12 do
			Streaks.pixel(position, size, colors[index % #colors + 1])
		end
	end
end

local function getRig(model: Model): Rig
	local existing = rigs[model]
	if existing then
		return existing
	end
	local rig: Rig = {}
	for _, name in ALL do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local trails = {}
			for i = 1, BRUSHES do
				local at = ((i - 0.5) / BRUSHES - 0.5) * 1.1
				local width = 0.05 + math.random() * 0.06
				local depth = (math.random() - 0.5) * 0.5
				local a, b = Instance.new("Attachment"), Instance.new("Attachment")
				a.Position = Vector3.new(at - width, depth, depth)
				b.Position = Vector3.new(at + width, depth + 0.06, depth)
				a.Parent, b.Parent = limb, limb
				local trail = Instance.new("Trail")
				trail.Attachment0, trail.Attachment1 = a, b
				trail.Color = ColorSequence.new(WHITE)
				trail.LightInfluence = 0
				trail.FaceCamera = true
				trail.Lifetime = 0.07 + math.random() * 0.06
				trail.WidthScale = NumberSequence.new(1.4, 0)
				trail.Transparency = NumberSequence.new(0.05, 0.35)
				trail.Enabled = false
				trail.Parent = limb
				table.insert(trails, trail)
			end
			rig[name] = trails
		end
	end
	rigs[model] = rig
	return rig
end

local function speedLine(root: BasePart, lines: Lines)
	local angle = math.random() * 2 * math.pi
	local height = lines.Low + math.random() * (lines.High - lines.Low)
	local offset = Vector3.new(math.cos(angle) * 1.9, height, math.sin(angle) * 1.4)
	local direction = root.CFrame:VectorToWorldSpace(lines.Direction)
	local length = 1.2 + math.random() * 1.8
	Streaks.leaf(root.CFrame:PointToWorldSpace(offset), direction, length, 0.1, 1, 0.14, WHITE)
end

-- Suit une animation tant qu'elle joue. `time` donne la position dans l'animation, ou rien quand elle est finie.
function Streaks.follow(model: Model, name: string, time: () -> number?)
	local style = STYLES[name]
	local root = model:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not style or not root or not root:IsA("BasePart") or not camera then
		return
	end
	if (root.Position - camera.CFrame.Position).Magnitude > MAX_DISTANCE then
		return
	end
	local ringWidth = style.Ring
	if ringWidth then
		Shockwave.ring(root.Position - Vector3.new(0, 2.7, 0), ringWidth, 0.2, WHITE)
	end
	local rig = getRig(model)
	local colors = Streaks.colorsOf(model)
	local paint = if colors then ColorSequence.new(colors[1], colors[2]) else ColorSequence.new(WHITE)
	for _, trails in rig do
		for _, trail in trails do
			trail.Color = paint
		end
	end
	-- Sur son propre écran, les traits des mains cacheraient la vue pendant la course.
	local hideHands = name == "Run" and model == Players.LocalPlayer.Character
	local nextLine = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local now = if model.Parent then time() else nil
		for _, window in style.Windows or {} do
			local on = now ~= nil and now >= window.From and now < window.To
			for _, limb in window.Limbs do
				local shown = on and not (hideHands and table.find(HANDS, limb) ~= nil)
				for _, trail in rig[limb] or {} do
					if shown then
						trail:SetAttribute("On", os.clock())
						trail.Enabled = true
					elseif trail.Enabled and os.clock() - (trail:GetAttribute("On") or 0) > 0.012 then
						trail.Enabled = false
					end
				end
			end
		end
		if not now then
			connection:Disconnect()
			return
		end
		local lines = style.Lines
		if lines and now >= lines.From and now < lines.To and os.clock() >= nextLine then
			nextLine = os.clock() + LINES_EVERY
			speedLine(root, lines)
			speedLine(root, lines)
		end
	end)
end

local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local humanoid = model:WaitForChild("Humanoid", 5)
	local animator = humanoid and humanoid:WaitForChild("Animator", 5)
	if not animator or not animator:IsA("Animator") then
		return
	end
	animator.AnimationPlayed:Connect(function(track)
		local animation = track.Animation
		local name = animation and names[string.match(animation.AnimationId, "%d+") or ""]
		if name then
			local function time(): number?
				return if track.IsPlaying then track.TimePosition else nil
			end
			Streaks.follow(model, name, time)
			local extra = Streaks.extras[name]
			if extra then
				task.spawn(extra, model, time)
			end
		end
	end)
end

function Streaks.start()
	-- Joueurs, bots et mannequins sont tous posés directement dans le Workspace.
	Workspace.ChildAdded:Connect(watch)
	for _, child in Workspace:GetChildren() do
		if child:FindFirstChildOfClass("Humanoid") then
			task.spawn(watch, child)
		end
	end
end

return Streaks
