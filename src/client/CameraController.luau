--!strict
-- Première ou troisième personne (Config.Camera.Mode), secousses, inclinaison et champ de vision.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local ClientSettings = require(script.Parent.ClientSettings)
local LocalFighter = require(script.Parent.LocalFighter)

local settings = Config.Camera
local firstPerson = settings.Mode == "FirstPerson"
-- En première personne, Roblox laisse la caméra un peu derrière la tête : on verrait nos propres épaules.
local EYE = CFrame.new(0, 0, if firstPerson then -0.5 else 0)

-- Bras et jambes visibles en première personne ; la tête et le torse gêneraient la vue.
local VISIBLE_LIMBS = {
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local CameraController = {
	-- Valeurs voulues, changées par MovementController
	tilt = 0,
	drop = 0,
	fieldOfView = ClientSettings.values.FieldOfView,
}

local tilt = 0
local drop = 0
local punch = Vector3.zero -- secousse en degrés (haut/bas, gauche/droite, inclinaison)
local cleanCFrame: CFrame? = nil
local armsDrop = 0

function CameraController.shake(amount: number)
	local strength = amount * ClientSettings.values.Shake / 100
	local side = if math.random() < 0.5 then -1 else 1
	punch += Vector3.new(strength, side * strength * 0.4, side * strength * 0.6)
end

-- Direction visée. Ne tient pas compte des secousses.
function CameraController.look(): Vector3
	return (cleanCFrame or (Workspace.CurrentCamera :: Camera).CFrame).LookVector
end

local function beforeCamera()
	-- Enlève nos effets avant que Roblox calcule la nouvelle vue, sinon ils s'accumuleraient.
	local camera = Workspace.CurrentCamera
	if camera and cleanCFrame then
		camera.CFrame = cleanCFrame
	end
end

local function afterCamera(dt: number)
	local camera = Workspace.CurrentCamera
	local current = LocalFighter.current
	if not camera then
		return
	end

	local smooth = 1 - math.exp(-14 * dt)
	tilt += (CameraController.tilt - tilt) * smooth
	drop += (CameraController.drop - drop) * smooth
	punch *= math.exp(-12 * dt)
	camera.FieldOfView += (CameraController.fieldOfView - camera.FieldOfView) * smooth

	cleanCFrame = camera.CFrame
	camera.CFrame *= EYE * CFrame.Angles(math.rad(punch.X), math.rad(punch.Y), math.rad(punch.Z + tilt))
	if firstPerson then
		-- Le moteur tourne le personnage d'après ces deux points : ils ne doivent jamais se toucher.
		camera.Focus = cleanCFrame * EYE * EYE
	end

	if not current then
		return
	end
	if firstPerson then
		current.Humanoid.CameraOffset = Vector3.new(0, -drop, 0)
		for _, name in VISIBLE_LIMBS do
			local limb = current.Character:FindFirstChild(name)
			if limb and limb:IsA("BasePart") then
				limb.LocalTransparencyModifier = 0
			end
		end
	else
		current.Humanoid.CameraOffset = Vector3.new(settings.ThirdPersonShoulder, -drop, 0)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserSettings():GetService("UserGameSettings").RotationType = Enum.RotationType.CameraRelative
	end
end

-- Baisse le buste et les bras pendant la course. Seul ce joueur le voit : les autres voient l'animation entière.
local function lowerArms(dt: number)
	local current = LocalFighter.current
	local waist = current and current.Character:FindFirstChild("Waist", true)
	if not current or not waist then
		return
	end
	local wanted = if current.Animations:isOnlyLoop("Run") then settings.RunArmsDrop else 0
	armsDrop += (wanted - armsDrop) * (1 - math.exp(-18 * dt))
	if armsDrop > 0.01 and (waist:IsA("AnimationConstraint") or waist:IsA("Motor6D")) then
		local joint = waist :: AnimationConstraint
		joint.Transform = CFrame.new(0, -armsDrop, 0) * joint.Transform
	end
end

function CameraController.start()
	local player = Players.LocalPlayer
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = settings.ThirdPersonDistance
		player.CameraMinZoomDistance = settings.ThirdPersonDistance
	end
	if firstPerson then
		RunService.PreSimulation:Connect(lowerArms)
	end
	local priority = Enum.RenderPriority.Camera.Value
	RunService:BindToRenderStep("RumblersBeforeCamera", priority - 1, beforeCamera)
	RunService:BindToRenderStep("RumblersAfterCamera", priority + 1, afterCamera)
end

return CameraController
