--!strict
-- Le spectacle autour d'un K.O. : onde de choc, colonne de lumière, confettis, et le corps qui reste au sol
-- sous les projecteurs. Seulement visuel.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Finishers = require(script.Parent.Finishers)
local Shockwave = require(script.Parent.Shockwave)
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

local function shockwave(position: Vector3)
	for i = 0, 2 do
		local ground = position - Vector3.new(0, 2.6 - i * 0.15, 0)
		Shockwave.ring(ground, 26 + i * 10, 0.7 + i * 0.25, CONFETTI[i + 1])
	end
end

local function lightColumn(position: Vector3)
	local column = Shockwave.newCylinder(90, 5, position + Vector3.new(0, 42, 0), Color3.new(1, 1, 1))
	column.Transparency = 0.6
	column.Parent = Workspace
	local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(column, info, { Size = Vector3.new(90, 0.5, 0.5), Transparency = 1 }):Play()
	Debris:AddItem(column, 1.6)
end

-- Tombent d'au-dessus du K.O., pour ne pas cacher les autres joueurs.
local function confetti(position: Vector3)
	local source =
		Shockwave.newPart(Vector3.new(24, 1, 24), position + Vector3.new(0, 26, 0), Color3.new(1, 1, 1))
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
		elseif item:IsA("LuaSourceContainer") or item:IsA("BillboardGui") or item:IsA("Constraint") or item:IsA("JointInstance") or item:IsA("WeldConstraint") then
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
	local expiresAt = os.clock() + remaining
	Debris:AddItem(body, remaining)
	model.AncestryChanged:Once(function()
		-- Dans la map : il disparaît avec elle à la fin du duel.
		-- Trop tard (duel quitté longtemps après) : la copie est déjà supprimée.
		if os.clock() < expiresAt - 0.1 and ground.Parent and ground:IsDescendantOf(Workspace) then
			body.Parent = ground.Parent
		end
	end)
end

-- Donne au finisher une copie du corps, et cache le vrai jusqu'à ce qu'il réapparaisse.
local function handOver(model: Model, knockedAt: number): Model?
	if not model:IsDescendantOf(Workspace) then
		return nil
	end
	local body = copyBody(model)
	local shown: { BasePart | Decal } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			table.insert(shown, item)
		end
	end
	local function hide(amount: number)
		for _, item in shown do
			item.LocalTransparencyModifier = amount
		end
	end
	hide(1)
	-- À chaque image : la caméra du jeu remet sans arrêt la transparence de son propre personnage.
	local connection = RunService.RenderStepped:Connect(function()
		hide(1)
	end)
	task.delay(math.max(0, knockedAt + Config.Combat.KnockoutDuration - 0.1 - os.clock()), function()
		connection:Disconnect()
		hide(0)
	end)
	return body
end

function KnockOutEffects.play(position: Vector3, victim: Model, attacker: Model?)
	local ground = Stadium.groundAt(position)
	if not ground then
		return
	end
	shockwave(position)
	lightColumn(position)
	confetti(position)
	local knockedAt = os.clock()
	local played = attacker ~= nil
		and attacker ~= victim
		and Finishers.play(attacker:GetAttribute("Finisher"), position, nil, function()
			return handOver(victim, knockedAt)
		end)
	if not played then
		task.spawn(keepBody, victim, ground)
	end
end

return KnockOutEffects
