--!strict
-- Marche, sprint, accroupi, glissade, wall run, saut mural et esquive.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local CombatRules = require(Shared.CombatRules)
local Config = require(Shared.Config)
local GroundSlam = require(Shared.GroundSlam)
local Grips = require(Shared.Grips)
local Hitbox = require(Shared.Hitbox)
local Mover = require(Shared.Mover)

local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local LocalFighter = require(script.Parent.LocalFighter)
local Sounds = require(script.Parent.Sounds)

local settings = Config.Movement
local UP = Vector3.yAxis

local HANDS_HEIGHT = 2.5
local ZIPLINE_END = 3 -- on lâche un peu avant le poteau

type Mode = "Normal" | "Slide" | "WallRun" | "Dodge" | "Bar" | "Zipline" | "Slam"

local MovementController = {
	mode = "Normal" :: Mode,
	combatMultiplier = 1, -- changé par CombatController
	sprintHeld = false,
}

local crouchHeld = false
local slideWantedUntil = 0
local slideReadyAt = 0
local slideVelocity = Vector3.zero
local wallNormal = Vector3.zero
local lastWallNormal: Vector3? = nil -- on ne peut pas reprendre le même mur sans toucher le sol
local wallOnLeft = false
local lastTouchJump = 0
local ziplineVelocity = Vector3.zero
local grabReadyAt = 0

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function endMode(mode: Mode)
	if MovementController.mode == mode then
		MovementController.mode = "Normal"
	end
end

function MovementController.isAirborne(): boolean
	local current = LocalFighter.current
	return current ~= nil and current.Humanoid.FloorMaterial == Enum.Material.Air
end

function MovementController.setCrouch(held: boolean)
	crouchHeld = held
	if held then
		-- Appuyer juste avant d'atterrir lance la glissade à l'atterrissage.
		slideWantedUntil = os.clock() + 0.4
	end
end

local function isSprinting(current: LocalFighter.Current): boolean
	local direction = current.Humanoid.MoveDirection
	local wants = MovementController.sprintHeld
		or ClientSettings.values.AutoSprint
		or UserInputService.PreferredInput == Enum.PreferredInput.Touch
	return wants
		and direction.Magnitude > 0.1
		and direction:Dot(current.Root.CFrame.LookVector) > 0.3
		and MovementController.combatMultiplier > 0.75
end

-- Petite avancée pendant un coup, ajoutée à la marche.
function MovementController.lunge(direction: Vector3, distance: number, duration: number)
	local current = LocalFighter.current
	local forward = flat(direction)
	if not current or distance <= 0 or MovementController.mode ~= "Normal" or forward.Magnitude < 0.05 then
		return
	end
	forward = forward.Unit
	local humanoid = current.Humanoid
	Mover.start(current.Root, {
		Duration = duration,
		Velocity = function(elapsed)
			return humanoid.MoveDirection * humanoid.WalkSpeed
				+ forward * CombatRules.knockbackSpeed(distance, duration, elapsed)
		end,
	})
end

-- Vrai si on est assez haut pour plonger.
function MovementController.canSlam(): boolean
	local current = LocalFighter.current
	return current ~= nil
		and MovementController.isAirborne()
		and GroundSlam.groundBelow(current.Root.Position, Config.Slam.MinHeight, { current.Character })
			== nil
end

-- Plonge là où on vise. `onEnd` reçoit la position à l'atterrissage, ou rien si on a été interrompu.
function MovementController.slam(aim: Vector3, onEnd: (landedAt: Vector3?) -> ())
	local current = LocalFighter.current
	if not current then
		return
	end
	GroundSlam.dive(current.Root, aim, function(landedAt)
		endMode("Slam")
		onEnd(landedAt)
	end)
	MovementController.mode = "Slam"
end

-- Renvoie le nom de l'animation d'esquive.
function MovementController.dodge(): string?
	local current = LocalFighter.current
	if not current then
		return nil
	end
	local root = current.Root
	local direction = flat(current.Humanoid.MoveDirection)
	if direction.Magnitude < 0.1 then
		direction = -flat(root.CFrame.LookVector) -- sans direction, on recule
	end
	if direction.Magnitude < 0.01 then
		return nil
	end
	direction = direction.Unit

	Mover.start(root, {
		Duration = settings.DodgeDuration,
		Velocity = function(elapsed)
			return direction
				* CombatRules.knockbackSpeed(settings.DodgeDistance, settings.DodgeDuration, elapsed)
		end,
		OnEnd = function()
			endMode("Dodge")
		end,
	})
	MovementController.mode = "Dodge"

	local forward = direction:Dot(root.CFrame.LookVector)
	local right = direction:Dot(root.CFrame.RightVector)
	if math.abs(forward) >= math.abs(right) then
		return if forward > 0 then "DodgeForward" else "DodgeBack"
	end
	return if right > 0 then "DodgeRight" else "DodgeLeft"
end

local function startSlide(current: LocalFighter.Current)
	local direction = flat(current.Humanoid.MoveDirection)
	if direction.Magnitude < 0.1 then
		return
	end
	direction = direction.Unit
	slideWantedUntil = 0

	Mover.start(current.Root, {
		Duration = settings.SlideDuration,
		Velocity = function(elapsed)
			local alpha = elapsed / settings.SlideDuration
			slideVelocity = direction
				* (settings.SlideSpeed + (settings.SlideEndSpeed - settings.SlideSpeed) * alpha)
			return slideVelocity
		end,
		OnEnd = function()
			endMode("Slide")
			slideReadyAt = os.clock() + settings.SlideCooldown
		end,
	})
	MovementController.mode = "Slide"
	Sounds.play("Slide")
end

local function wallParams(current: LocalFighter.Current): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { current.Character }
	params.RespectCanCollide = true
	return params
end

local function findWall(current: LocalFighter.Current, direction: Vector3): Vector3?
	local hit =
		Workspace:Raycast(current.Root.Position, direction * settings.WallRunDistance, wallParams(current))
	if hit and math.abs(hit.Normal.Y) < 0.2 and not Hitbox.fighterFrom(hit.Instance) then
		return flat(hit.Normal).Unit
	end
	return nil
end

local function tryWallRun(current: LocalFighter.Current)
	local root = current.Root
	local moving = current.Humanoid.MoveDirection
	if moving.Magnitude < 0.1 or moving:Dot(root.CFrame.LookVector) < 0.3 then
		return
	end

	local right = flat(root.CFrame.RightVector).Unit
	local left = findWall(current, -right)
	local normal = left or findWall(current, right)
	if not normal or (lastWallNormal and lastWallNormal:Dot(normal) > 0.9) then
		return
	end
	local along = normal:Cross(UP)
	if along:Dot(moving) < 0 then
		along = -along
	end
	-- Il faut longer le mur, pas foncer dedans, et être assez haut.
	if along:Dot(moving) < 0.4 then
		return
	end
	if Workspace:Raycast(root.Position, -UP * settings.WallRunMinHeight, wallParams(current)) then
		return
	end

	Mover.start(root, {
		Duration = settings.WallRunDuration,
		Vertical = true,
		Velocity = function(elapsed)
			if not findWall(current, -normal) or current.Humanoid.MoveDirection:Dot(along) < 0.1 then
				return nil
			end
			local rise = settings.WallRunRise * (1 - 2 * elapsed / settings.WallRunDuration)
			return along * settings.WallRunSpeed - normal * 3 + UP * rise
		end,
		OnEnd = function()
			endMode("WallRun")
		end,
	})
	MovementController.mode = "WallRun"
	wallNormal = normal
	lastWallNormal = normal
	wallOnLeft = left ~= nil
end

-- Propulse le personnage en l'air.
local function launch(current: LocalFighter.Current, horizontal: Vector3, up: number)
	Mover.launch(current.Root, horizontal, up, settings.WallJumpPushTime)
	grabReadyAt = os.clock() + settings.GrabCooldown
end

local function grabBar(current: LocalFighter.Current, grip: Grips.Grip)
	local root = current.Root
	local hang = grip.Point - UP * HANDS_HEIGHT
	Mover.start(root, {
		Duration = settings.BarSwingTime + 1,
		Vertical = true,
		Velocity = function(elapsed)
			if elapsed >= settings.BarSwingTime then
				local direction = flat(current.Humanoid.MoveDirection)
				launch(current, direction * settings.BarLaunchForward, settings.BarLaunchUp)
				return nil
			end
			return (hang - root.Position) * 14
		end,
		OnEnd = function()
			endMode("Bar")
		end,
	})
	MovementController.mode = "Bar"
	lastWallNormal = nil -- une barre permet de reprendre le même mur
	current.Animations:play("BarSwing")
	Sounds.play("Bar")
end

local function grabZipline(current: LocalFighter.Current, grip: Grips.Grip)
	local root = current.Root
	-- On part vers le bout que l'on regarde, sauf si on y est déjà.
	local target, from = grip.End, grip.Start
	if CameraController.look():Dot(target - from) < 0 then
		target, from = from, target
	end
	if (target - grip.Point).Magnitude < ZIPLINE_END * 2 then
		target, from = from, target
	end
	local direction = (target - from).Unit
	ziplineVelocity = direction * settings.ZiplineSpeed
	local travelled = 0
	local length = (target - grip.Point).Magnitude - ZIPLINE_END
	Mover.start(root, {
		Duration = length / settings.ZiplineSpeed + 1,
		Vertical = true,
		Velocity = function()
			travelled = (root.Position + UP * settings.ZiplineHang - grip.Point):Dot(direction)
			if travelled >= length then
				launch(current, flat(ziplineVelocity) * 0.7, settings.ZiplineJumpUp * 0.5)
				return nil
			end
			local hang = grip.Point + direction * travelled - UP * settings.ZiplineHang
			return ziplineVelocity + (hang - root.Position) * 12
		end,
		OnEnd = function()
			endMode("Zipline")
		end,
	})
	MovementController.mode = "Zipline"
	lastWallNormal = nil
	Sounds.play("Zipline")
end

-- S'accroche à la barre ou à la tyrolienne la plus proche. Renvoie false s'il n'y en a pas.
local function tryGrab(current: LocalFighter.Current): boolean
	if os.clock() < grabReadyAt then
		return false
	end
	local hands = current.Root.Position + UP * HANDS_HEIGHT
	if MovementController.isAirborne() then
		local bar = Grips.nearest("Barre", hands, settings.BarGrabDistance)
		if bar then
			grabBar(current, bar)
			return true
		end
	end
	local zipline = Grips.nearest("Tyrolienne", hands, settings.ZiplineGrabDistance)
	if zipline then
		grabZipline(current, zipline)
		return true
	end
	return false
end

-- Un nouvel appui sur saut, pas une touche maintenue.
local function onJumpPressed()
	local current = LocalFighter.current
	if not current or LocalFighter.isStunned() or LocalFighter.isKnockedOut() or LocalFighter.isFrozen() then
		return
	end
	local root = current.Root
	if MovementController.mode == "Bar" or MovementController.mode == "Slam" then
		return
	elseif MovementController.mode == "Zipline" then
		launch(current, ziplineVelocity, settings.ZiplineJumpUp)
		Sounds.play("Jump")
	elseif tryGrab(current) then
		return
	elseif MovementController.mode == "WallRun" then
		local forward = flat(root.AssemblyLinearVelocity) * 0.8
		launch(current, forward + wallNormal * settings.WallJumpPush, settings.WallJumpUp)
		current.Animations:play("WallJump")
		Sounds.play("Jump")
	elseif not MovementController.isAirborne() then
		if MovementController.mode == "Slide" then
			-- Sauter en glissant garde l'élan.
			local velocity = slideVelocity
			Mover.start(root, {
				Duration = 0.35,
				Velocity = function()
					return velocity
				end,
			})
		end
		current.Animations:play("Jump")
		Sounds.play("Jump")
	end
end

local function chooseLoop(current: LocalFighter.Current, sprinting: boolean): string
	if MovementController.mode == "Slide" then
		return "Slide"
	elseif MovementController.mode == "WallRun" then
		return if wallOnLeft then "WallRunLeft" else "WallRunRight"
	elseif MovementController.mode == "Zipline" then
		return "Zipline"
	elseif MovementController.isAirborne() then
		return "Fall"
	end
	local moving = current.Humanoid.MoveDirection.Magnitude > 0.1
	if crouchHeld then
		return if moving then "CrouchWalk" else "CrouchIdle"
	elseif moving then
		return if sprinting then "Run" else "Walk"
	end
	return "Idle"
end

local function update()
	local current = LocalFighter.current
	if not current then
		return
	end
	local humanoid = current.Humanoid

	if LocalFighter.isKnockedOut() then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		if MovementController.mode ~= "Normal" then
			Mover.stop(current.Root)
		end
		current.Animations:setLoop(nil)
		return
	end

	local frozen = LocalFighter.isFrozen()
	local stunned = LocalFighter.isStunned() or frozen
	local airborne = MovementController.isAirborne()
	if not airborne then
		lastWallNormal = nil
	end
	if stunned and MovementController.mode ~= "Normal" then
		Mover.stop(current.Root)
	end

	local sprinting = isSprinting(current)
	if MovementController.mode == "Normal" and not stunned then
		local now = os.clock()
		if airborne then
			tryWallRun(current)
		elseif sprinting and not (crouchHeld and now > slideWantedUntil) then
			if now < slideWantedUntil and now >= slideReadyAt then
				startSlide(current)
			end
		end
	end

	local crouched = crouchHeld and not airborne
	local speed = settings.WalkSpeed
	if crouched then
		speed = settings.CrouchSpeed
	elseif sprinting then
		speed = settings.SprintSpeed
	end
	if frozen or LocalFighter.isHeavilyStunned() then
		speed = 0
	elseif stunned then
		speed *= Config.Combat.StunMoveMultiplier
	else
		speed *= MovementController.combatMultiplier
	end
	humanoid.WalkSpeed = speed
	humanoid.JumpPower = if stunned then 0 else settings.JumpPower

	local camera = Config.Camera
	local sliding = MovementController.mode == "Slide"
	CameraController.drop = if sliding or crouched then camera.CrouchDrop else 0
	CameraController.tilt = if MovementController.mode == "WallRun"
		then (if wallOnLeft then -camera.WallRunTilt else camera.WallRunTilt)
		else 0
	local bonus = 0
	if sliding or MovementController.mode == "Zipline" then
		bonus = camera.SlideFieldOfViewBonus
	elseif sprinting or MovementController.mode == "WallRun" then
		bonus = camera.SprintFieldOfViewBonus
	end
	CameraController.fieldOfView = ClientSettings.values.FieldOfView + bonus

	current.Animations:setLoop(chooseLoop(current, sprinting and not crouched))
end

function MovementController.reset()
	MovementController.mode = "Normal"
	MovementController.combatMultiplier = 1
	lastWallNormal = nil
	slideWantedUntil = 0
end

function MovementController.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		local jumpKey = input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA
		if jumpKey and not (processed and UserInputService:GetFocusedTextBox()) then
			onJumpPressed()
		end
	end)
	-- Sur téléphone, le bouton de saut n'est pas une touche. Il peut répéter tant qu'on appuie.
	UserInputService.JumpRequest:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			local now = os.clock()
			if now - lastTouchJump > 0.15 then
				onJumpPressed()
			end
			lastTouchJump = now
		end
	end)
	RunService.Heartbeat:Connect(update)
end

return MovementController
