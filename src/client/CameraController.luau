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
	camera.CFrame *= CFrame.Angles(math.rad(punch.X), math.rad(punch.Y), math.rad(punch.Z + tilt))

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

function CameraController.start()
	local player = Players.LocalPlayer
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = settings.ThirdPersonDistance
		player.CameraMinZoomDistance = settings.ThirdPersonDistance
	end
	local priority = Enum.RenderPriority.Camera.Value
	RunService:BindToRenderStep("RumblersBeforeCamera", priority - 1, beforeCamera)
	RunService:BindToRenderStep("RumblersAfterCamera", priority + 1, afterCamera)
end

return CameraController
