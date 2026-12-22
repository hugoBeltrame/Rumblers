--!strict
-- Le spectacle autour d'un K.O. : onde de choc, colonne de lumière, confettis, et le corps qui reste au sol
-- sous les projecteurs. Seulement visuel.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Stadium = require(script.Parent.Stadium)

local CONFETTI = {
	Color3.fromRGB(255, 80, 180),
	Color3.fromRGB(60, 210, 255),
	Color3.fromRGB(255, 225, 70),
	Color3.fromRGB(120, 255, 140),
}
-- Le corps est copié juste avant que le joueur réapparaisse, une fois qu'il est tombé.
local COPY_DELAY = math.min(Config.Combat.KnockoutDuration, Config.Match.RoundEndTime) - 0.3

local settings = Config.Scene

local KnockOutEffects = {}

local function newPart(size: Vector3, position: Vector3, color: Color3): Part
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
local function newCylinder(height: number, width: number, position: Vector3, color: Color3): Part
	local part = newPart(Vector3.new(height, width, width), position, color)
	part.Shape = Enum.PartType.Cylinder
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	return part
end

local function shockwave(position: Vector3)
	for i = 0, 2 do
		local ring = newCylinder(0.2, 3, position - Vector3.new(0, 2.6 - i * 0.15, 0), CONFETTI[i + 1])
		ring.Transparency = 0.45
		ring.Parent = Workspace
		local width = 26 + i * 10
		local info = TweenInfo.new(0.7 + i * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ring, info, { Size = Vector3.new(0.2, width, width), Transparency = 1 }):Play()
		Debris:AddItem(ring, 1.5)
	end
end

local function lightColumn(position: Vector3)
	local column = newCylinder(90, 5, position + Vector3.new(0, 42, 0), Color3.new(1, 1, 1))
	column.Transparency = 0.6
	column.Parent = Workspace
	local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(column, info, { Size = Vector3.new(90, 0.5, 0.5), Transparency = 1 }):Play()
	Debris:AddItem(column, 1.6)
end

-- Tombent d'au-dessus du K.O., pour ne pas cacher les autres joueurs.
local function confetti(position: Vector3)
	local source = newPart(Vector3.new(24, 1, 24), position + Vector3.new(0, 26, 0), Color3.new(1, 1, 1))
	source.Transparency = 1
	source.Parent = Workspace
	for _, color in CONFETTI do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Color = ColorSequence.new(color)
		emitter.Size = NumberSequence.new(0.5)
		emitter.Transparency = NumberSequence.new(0, 1)
		emitter.Lifetime = NumberRange.new(3, 4.5)
		emitter.Speed = NumberRange.new(2, 8)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-200, 200)
		emitter.Acceleration = Vector3.new(0, -7, 0)
		emitter.LightEmission = 0.4
		emitter.Parent = source
		emitter:Emit(settings.ConfettiCount / #CONFETTI)
	end
	Debris:AddItem(source, 5)
end

local function copyBody(model: Model): Model
	model.Archivable = true
	local body = model:Clone()
	body.Name = "Corps"
	-- Ce n'est plus un combattant : on ne peut ni le toucher, ni le frapper.
	for name in body:GetAttributes() do
		body:SetAttribute(name, nil)
	end
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		elseif item:IsA("LuaSourceContainer") or item:IsA("BillboardGui") or item:IsA("Constraint") then
			item:Destroy()
		elseif item:IsA("Humanoid") then
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	return body
end

-- Quand le joueur réapparaît, une copie de son corps prend la place au sol jusqu'à la fin des projecteurs.
local function keepBody(model: Model, ground: BasePart)
	task.wait(COPY_DELAY)
	if not model:IsDescendantOf(Workspace) then
		return
	end
	local body = copyBody(model)
	local remaining = settings.BodyLightTime - COPY_DELAY
	Debris:AddItem(body, remaining)
	model.AncestryChanged:Once(function()
		-- Dans la map : il disparaît avec elle à la fin du duel.
		if ground.Parent and ground:IsDescendantOf(Workspace) then
			body.Parent = ground.Parent
		end
	end)
end

function KnockOutEffects.play(position: Vector3, victim: Model)
	local ground = Stadium.groundAt(position)
	if not ground then
		return
	end
	shockwave(position)
	lightColumn(position)
	confetti(position)
	task.spawn(keepBody, victim, ground)
end

return KnockOutEffects
