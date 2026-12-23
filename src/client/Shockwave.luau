--!strict
-- Les ondes de choc au sol. Tout reste au ras du sol pour ne jamais cacher un adversaire. Seulement visuel.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local CRACKS = 9
local BLOCKS = 10
local CRACK_TIME = 1.6
local WHITE = Color3.fromRGB(245, 245, 250)
local ORANGE = Color3.fromRGB(255, 140, 50)
local DARK = Color3.fromRGB(45, 45, 60)

local Shockwave = {}

function Shockwave.newPart(size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.CFrame = CFrame.new(position)
	return part
end

-- Un cylindre posé debout : sa longueur est sur X.
function Shockwave.newCylinder(height: number, width: number, position: Vector3, color: Color3): Part
	local part = Shockwave.newPart(Vector3.new(height, width, width), position, color)
	part.Shape = Enum.PartType.Cylinder
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	return part
end

-- Un disque plat qui grandit jusqu'à `width` studs en s'effaçant. `parent` : une vitrine, au lieu de la map.
function Shockwave.ring(position: Vector3, width: number, duration: number, color: Color3, parent: Instance?)
	local ring = Shockwave.newCylinder(0.2, 3, position, color)
	ring.Transparency = 0.45
	ring.Parent = parent or Workspace
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(0.2, width, width), Transparency = 1 }):Play()
	Debris:AddItem(ring, duration + 0.1)
end

local function crack(ground: Vector3, angle: number)
	local length = Config.Attacks.GroundSlam.Range * (0.4 + math.random() * 0.4)
	local part = Shockwave.newPart(Vector3.new(0.35, 0.06, length), ground, DARK)
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(ground + Vector3.new(0, 0.04, 0))
		* CFrame.Angles(0, angle, 0)
		* CFrame.new(0, 0, -length / 2)
	part.Parent = Workspace
	local info = TweenInfo.new(CRACK_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(part, info, { Transparency = 1 }):Play()
	Debris:AddItem(part, CRACK_TIME + 0.1)
end

-- Petits morceaux de bloc blanc qui sautent autour de l'impact.
local function block(ground: Vector3, angle: number)
	local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local start = ground + outward * 2
	local part = Shockwave.newPart(Vector3.one * (0.4 + math.random() * 0.5), start, WHITE)
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = Workspace
	local up = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local spin = CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	local top = start + outward * (2 + math.random() * 2) + Vector3.new(0, 1 + math.random(), 0)
	TweenService:Create(part, up, { CFrame = CFrame.new(top) * spin }):Play()
	task.delay(up.Time, function()
		local down = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local rest = Vector3.new(top.X, ground.Y, top.Z) + outward * 2
		TweenService:Create(part, down, { CFrame = CFrame.new(rest), Transparency = 1 }):Play()
	end)
	Debris:AddItem(part, 0.7)
end

-- L'impact d'un coup de pied vers le sol. Le grand disque montre exactement la zone de dégâts.
function Shockwave.slam(ground: Vector3)
	local width = Config.Attacks.GroundSlam.Range * 2
	Shockwave.ring(ground + Vector3.new(0, 0.12, 0), width, 0.45, WHITE)
	Shockwave.ring(ground + Vector3.new(0, 0.24, 0), width * 0.55, 0.35, ORANGE)
	for i = 1, CRACKS do
		crack(ground, (i + math.random() * 0.6) / CRACKS * 2 * math.pi)
	end
	for i = 1, BLOCKS do
		block(ground, (i + math.random() * 0.6) / BLOCKS * 2 * math.pi)
	end
end

return Shockwave
