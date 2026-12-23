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

local FOLDED = 0.35 -- 1 : bras tendu ; 0 : coude à angle droit
local FOLDED_GLOVED = 0.9 -- avec un gant, le haut du bras rentre dans le poignet du gant dès que le coude plie un peu

local CameraController = {
	-- Valeurs voulues, changées par MovementController
	tilt = 0,
	drop = 0,
	fieldOfView = ClientSettings.values.FieldOfView,
	dizzy = 0, -- de 0 à 1 : la vue tangue doucement, quand on est étourdi (changé par ScreenEffects)
	paused = false, -- vrai pendant l'ouverture d'une caisse
	spectating = false, -- vrai quand Spectator place la caméra
}

local tilt = 0
local drop = 0
local punch = Vector3.zero -- secousse en degrés (haut/bas, gauche/droite, inclinaison)
local tremor = { Amount = 0, Duration = 1, StartedAt = 0 }
local cleanCFrame: CFrame? = nil
local armsDrop = 0

function CameraController.shake(amount: number)
	local strength = amount * ClientSettings.values.Shake / 100
	local side = if math.random() < 0.5 then -1 else 1
	punch += Vector3.new(strength, side * strength * 0.4, side * strength * 0.6)
end

local function tremorStrength(): number
	local left = 1 - (os.clock() - tremor.StartedAt) / tremor.Duration
	return if left > 0 then tremor.Amount * left * left else 0
end

-- L'écran tremble pendant `duration` secondes, de moins en moins fort. `amount` : en degrés, au début.
function CameraController.tremble(amount: number, duration: number)
	local strength = amount * ClientSettings.values.Shake / 100
	-- Un petit coup ne calme pas un gros tremblement déjà en cours.
	if strength > tremorStrength() then
		tremor = { Amount = strength, Duration = duration, StartedAt = os.clock() }
	end
end

-- Direction visée. Ne tient pas compte des secousses.
function CameraController.look(): Vector3
	return (cleanCFrame or (Workspace.CurrentCamera :: Camera).CFrame).LookVector
end

-- Tourne la vue vers cette direction, tout de suite.
function CameraController.face(direction: Vector3)
	local camera = Workspace.CurrentCamera
	if camera then
		cleanCFrame = CFrame.lookAlong(camera.CFrame.Position, direction)
		camera.CFrame = cleanCFrame :: CFrame
	end
end

local function beforeCamera()
	-- Enlève nos effets avant que Roblox calcule la nouvelle vue, sinon ils s'accumuleraient.
	local camera = Workspace.CurrentCamera
	if not camera or CameraController.paused then
		return
	end
	-- En arrivant sur le serveur d'un match, Roblox laisse parfois la caméra en « Fixed » : elle part dans le vide.
	if not CameraController.spectating and camera.CameraType ~= Enum.CameraType.Custom then
		camera.CameraType = Enum.CameraType.Custom
	end
	if cleanCFrame then
		camera.CFrame = cleanCFrame
	end
end

local function afterCamera(dt: number)
	local camera = Workspace.CurrentCamera
	local current = LocalFighter.current
	if not camera or CameraController.paused or CameraController.spectating then
		return
	end

	local smooth = 1 - math.exp(-14 * dt)
	tilt += (CameraController.tilt - tilt) * smooth
	drop += (CameraController.drop - drop) * smooth
	punch *= math.exp(-12 * dt)
	camera.FieldOfView += (CameraController.fieldOfView - camera.FieldOfView) * smooth

	local strength = tremorStrength()
	local time = os.clock() * 24
	local wobble = Vector3.new(math.noise(time, 0.5), math.noise(time, 10.5), math.noise(time, 20.5)) * 2 * strength
	-- Lent exprès : on se sent sonné, sans avoir le mal de mer.
	local sway = CameraController.dizzy * ClientSettings.values.Shake / 100
	local turn = punch
		+ wobble
		+ Vector3.new(math.sin(os.clock() * 4.2) * 1.2, math.sin(os.clock() * 2.6) * 2, math.sin(os.clock() * 3.3) * 5) * sway

	cleanCFrame = camera.CFrame
	camera.CFrame *= EYE
		* CFrame.new(wobble.Y * 0.04, wobble.X * 0.04, 0)
		* CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z + tilt))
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
		local gloves = current.Character:FindFirstChild("GantsPortes") -- posés par Skins
		-- Bras replié : le haut du bras passerait devant le gant, comme si la main le tenait.
		for _, side in { "Left", "Right" } do
			local upper = current.Character:FindFirstChild(side .. "UpperArm")
			local lower = current.Character:FindFirstChild(side .. "LowerArm")
			if upper and lower and upper:IsA("BasePart") and lower:IsA("BasePart") then
				local folded = upper.CFrame.UpVector:Dot(lower.CFrame.UpVector) < (if gloves then FOLDED_GLOVED else FOLDED)
				upper.LocalTransparencyModifier = if folded then 1 else 0
			end
		end
		for _, part in if gloves then gloves:GetDescendants() else {} do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 0
			end
		end
	else
		current.Humanoid.CameraOffset = Vector3.new(settings.ThirdPersonShoulder, -drop, 0)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserSettings():GetService("UserGameSettings").RotationType = Enum.RotationType.CameraRelative
	end
end

-- Baisse le buste et les bras pendant la course, et quand on se tient la tête : sinon ils cachent tout l'écran. Seul ce joueur le voit : les autres voient l'animation entière.
local function lowerArms(dt: number)
	local current = LocalFighter.current
	local waist = current and current.Character:FindFirstChild("Waist", true)
	if not current or not waist then
		return
	end
	local wanted = if current.Animations:isOnlyLoop("Run") then settings.RunArmsDrop
		elseif CameraController.dizzy > 0.1 then settings.StunArmsDrop
		else 0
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
