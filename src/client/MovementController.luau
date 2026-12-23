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
local JumpPads = require(Shared.JumpPads)
local Mover = require(Shared.Mover)

local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local LocalFighter = require(script.Parent.LocalFighter)
local Shockwave = require(script.Parent.Shockwave)
local Sounds = require(script.Parent.Sounds)

local settings = Config.Movement
local UP = Vector3.yAxis

local HANDS_HEIGHT = 2.5
local ZIPLINE_END = 3 -- on lâche un peu avant le poteau
local PAD_COLOR = Color3.fromRGB(255, 160, 60)

type Mode = "Normal" | "Slide" | "WallRun" | "Dodge" | "Zipline" | "Slam"

local MovementController = {
	mode = "Normal" :: Mode,
	combatMultiplier = 1, -- changé par CombatController
	sprintHeld = false,
}

local crouchHeld = false
local slideWantedUntil = 0
local slideBoostAt = 0 -- prochain départ à pleine vitesse
local slideVelocity = Vector3.zero
local wallNormal = Vector3.zero
local lastWallNormal: Vector3? = nil -- on ne peut pas reprendre le même mur sans toucher le sol
local wallOnLeft = false
local lastTouchJump = 0
local ziplineVelocity = Vector3.zero
local grabReadyAt = 0
local padReadyAt = 0
local momentum = 0 -- vitesse gardée au-dessus de la course
local momentumSetAt = 0
local canDoubleJump = false
local jumpWantedUntil = 0
local wasAirborne = false
local landedAt = 0
local knockedUntil = 0

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function giveMomentum(speed: number)
	momentum = math.min(settings.MaxSpeed, speed)
	momentumSetAt = os.clock()
	local current = LocalFighter.current
	if current then
		-- Tout de suite, sinon on perdrait l'élan pendant une image.
		current.Humanoid.WalkSpeed = math.max(current.Humanoid.WalkSpeed, momentum)
	end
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
		slideWantedUntil = os.clock() + 0.25
	end
end

local function isSprinting(current: LocalFighter.Current): boolean
	local direction = current.Humanoid.MoveDirection
	local wants = MovementController.sprintHeld
		or ClientSettings.values.AutoSprint
		or UserInputService.PreferredInput == Enum.PreferredInput.Touch
	return wants and direction.Magnitude > 0.1 and MovementController.combatMultiplier > 0.75
end

-- On court aussi vite devant, un peu moins sur les côtés et en reculant.
local function sprintSpeed(current: LocalFighter.Current): number
	local forward = current.Humanoid.MoveDirection:Dot(current.Root.CFrame.LookVector)
	local share = if forward > 0.3
		then 1
		elseif forward > -0.3 then settings.SideSprintShare
		else settings.BackSprintShare
	return settings.SprintSpeed * share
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

-- Recul d'un gros coup : on perd son élan, et on ne peut pas l'annuler en glissant ou en sautant.
function MovementController.knockback(direction: Vector3, distance: number, duration: number)
	local current = LocalFighter.current
	if current then
		Mover.knockback(current.Root, direction, distance, duration)
		momentum = 0
		knockedUntil = os.clock() + duration
	end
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

	-- En l'air, le dash arrête la chute.
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, math.max(velocity.Y, 0), velocity.Z)
	Mover.start(root, {
		Duration = settings.DodgeDuration,
		Velocity = function()
			return direction * (settings.DodgeDistance / settings.DodgeDuration)
		end,
		OnEnd = function()
			endMode("Dodge")
			giveMomentum(settings.DodgeExitSpeed)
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
	local root = current.Root
	local direction = flat(current.Humanoid.MoveDirection)
	if direction.Magnitude < 0.1 then
		return
	end
	direction = direction.Unit
	slideWantedUntil = 0

	local now = os.clock()
	local speed = math.max(momentum, settings.SprintSpeed)
	if now >= slideBoostAt then
		speed = math.max(speed, settings.SlideSpeed)
		slideBoostAt = now + settings.SlideBoostPause
	end

	local before = 0
	Mover.start(root, {
		Duration = settings.SlideMaxTime,
		Velocity = function(elapsed)
			local dt = elapsed - before
			before = elapsed
			local downhill = root.AssemblyLinearVelocity.Y < -4
			speed += (if downhill then settings.SlideDownhillGain else -settings.SlideFriction) * dt
			speed = math.min(speed, settings.MaxSpeed)

			local wanted = flat(current.Humanoid.MoveDirection)
			local turned = direction + wanted * (settings.SlideSteering * dt)
			if turned.Magnitude > 0.01 then
				direction = turned.Unit
			end
			slideVelocity = direction * speed
			-- Freiner dans l'autre sens, ou quitter un bord, termine la glissade.
			local braking = wanted.Magnitude > 0.1 and wanted:Dot(direction) < -0.5
			local fell = elapsed > 0.1 and MovementController.isAirborne()
			if braking or fell or speed < settings.SlideEndSpeed then
				return nil
			end
			return slideVelocity
		end,
		OnEnd = function()
			endMode("Slide")
			giveMomentum(speed)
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

	local speed = math.max(settings.WallRunSpeed, momentum)
	Mover.start(root, {
		Duration = settings.WallRunDuration,
		Vertical = true,
		Velocity = function(elapsed)
			if not findWall(current, -normal) or current.Humanoid.MoveDirection:Dot(along) < 0.1 then
				return nil
			end
			local rise = settings.WallRunRise * (1 - 2 * elapsed / settings.WallRunDuration)
			return along * speed - normal * 3 + UP * rise
		end,
		OnEnd = function()
			endMode("WallRun")
			giveMomentum(speed)
		end,
	})
	if not Mover.isActive(root) then
		return -- au bord d'un mur, la course s'arrête aussitôt
	end
	MovementController.mode = "WallRun"
	wallNormal = normal
	lastWallNormal = normal
	canDoubleJump = true
	wallOnLeft = left ~= nil
end

-- Propulse le personnage en l'air.
local function launch(current: LocalFighter.Current, horizontal: Vector3, up: number)
	Mover.launch(current.Root, horizontal, up, settings.WallJumpPushTime)
	giveMomentum(horizontal.Magnitude)
	canDoubleJump = true
	grabReadyAt = os.clock() + settings.GrabCooldown
end

-- Marcher ou atterrir sur un jump pad propulse tout de suite, vers là où on avance.
local function tryPad(current: LocalFighter.Current, now: number)
	if now < padReadyAt or MovementController.mode == "Slam" or MovementController.mode == "Zipline" then
		return
	end
	local pad = JumpPads.under(current.Root.Position)
	if not pad then
		return
	end
	padReadyAt = now + settings.PadCooldown
	lastWallNormal = nil -- permet de reprendre le même mur
	jumpWantedUntil = 0
	slideWantedUntil = 0
	current.Humanoid:ChangeState(Enum.HumanoidStateType.Freefall) -- sinon il reste collé au sol
	launch(current, flat(current.Humanoid.MoveDirection) * settings.PadForward, JumpPads.speed(pad))
	current.Animations:play(if current.Animations:has("DoubleJump") then "DoubleJump" else "Jump")
	Sounds.play("JumpPad")
	Shockwave.ring(pad.Position + UP * 0.5, pad.Size.Y * 2.2, 0.45, PAD_COLOR)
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

-- S'accroche à la tyrolienne la plus proche. Renvoie false s'il n'y en a pas.
local function tryGrab(current: LocalFighter.Current): boolean
	if os.clock() < grabReadyAt then
		return false
	end
	local hands = current.Root.Position + UP * HANDS_HEIGHT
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
	if
		not current
		or LocalFighter.isHeavilyStunned()
		or os.clock() < knockedUntil
		or LocalFighter.isKnockedOut()
		or LocalFighter.isFrozen()
	then
		return
	end
	local root = current.Root
	if MovementController.mode == "Slam" then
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
			local speed = slideVelocity.Magnitude
			Mover.stop(root)
			giveMomentum(math.max(speed, settings.SlideJumpSpeed))
		end
		current.Animations:play("Jump")
		Sounds.play("Jump")
	elseif
		root.AssemblyLinearVelocity.Y < 0
		and GroundSlam.groundBelow(root.Position, 2, { current.Character })
	then
		jumpWantedUntil = os.clock() + settings.JumpBuffer -- presque au sol : on garde le double saut
	elseif canDoubleJump and os.clock() >= grabReadyAt then
		-- grabReadyAt : juste après un jump pad ou un mur, un appui en trop ne casse pas la propulsion.
		canDoubleJump = false
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity =
			Vector3.new(velocity.X, math.max(velocity.Y, settings.DoubleJumpPower), velocity.Z)
		giveMomentum(math.max(momentum, settings.DoubleJumpSpeed))
		current.Animations:play(if current.Animations:has("DoubleJump") then "DoubleJump" else "Jump")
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

-- L'élan baisse doucement en l'air et vite au sol. Il s'arrête d'un coup contre un mur ou en faisant demi-tour.
local function updateMomentum(current: LocalFighter.Current, airborne: boolean, now: number, dt: number)
	if airborne then
		momentum -= settings.AirDrag * dt
	elseif now - landedAt > settings.LandingGrace then
		momentum -= settings.GroundDrag * dt
	end
	if now - momentumSetAt > 0.15 then
		local velocity = flat(current.Root.AssemblyLinearVelocity)
		if velocity:Dot(current.Humanoid.MoveDirection) < momentum * 0.4 then
			momentum = 0
		end
	end
	momentum = math.max(0, momentum)
end

local function land(current: LocalFighter.Current, now: number)
	landedAt = now
	lastWallNormal = nil
	if crouchHeld then
		slideWantedUntil = now + 0.1 -- accroupi maintenu en l'air : on repart en glissade
	elseif now < jumpWantedUntil then
		current.Humanoid.Jump = true
	end
	jumpWantedUntil = 0
end

local function update(dt: number)
	local current = LocalFighter.current
	if not current then
		return
	end
	local humanoid = current.Humanoid
	local now = os.clock()

	-- Un mode sans mouvement resterait bloqué pour toujours, avec la caméra penchée.
	if not Mover.isActive(current.Root) then
		MovementController.mode = "Normal"
	end

	if LocalFighter.isKnockedOut() then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		momentum = 0
		if MovementController.mode ~= "Normal" then
			Mover.stop(current.Root)
		end
		current.Animations:setLoop(nil)
		return
	end

	local frozen = LocalFighter.isFrozen()
	-- Les petits coups ne cassent ni la glissade ni le saut : seuls les gros étourdissements arrêtent.
	local stopped = frozen or LocalFighter.isHeavilyStunned()
	local airborne = MovementController.isAirborne()
	if wasAirborne and not airborne then
		land(current, now)
	end
	if not airborne then
		canDoubleJump = true
	end
	wasAirborne = airborne
	if stopped then
		momentum = 0
		if MovementController.mode ~= "Normal" then
			Mover.stop(current.Root)
		end
	elseif MovementController.mode == "Slam" and LocalFighter.isStunned() then
		Mover.stop(current.Root) -- le moindre coup annule le plongeon
	end

	if not stopped and now >= knockedUntil then
		tryPad(current, now)
	end
	if MovementController.mode == "Normal" and now >= knockedUntil then
		updateMomentum(current, airborne, now, dt)
		if stopped then
			slideWantedUntil = 0
		elseif airborne then
			tryWallRun(current)
		elseif now < slideWantedUntil then
			startSlide(current)
		end
	end

	local sprinting = isSprinting(current)
	local crouched = crouchHeld and not airborne
	local speed = settings.WalkSpeed
	if crouched then
		speed = settings.CrouchSpeed
	elseif sprinting then
		speed = sprintSpeed(current)
	end
	speed = math.max(speed, momentum)
	if stopped then
		speed = 0
	elseif LocalFighter.isStunned() then
		speed *= Config.Combat.StunMoveMultiplier
	else
		speed *= MovementController.combatMultiplier
	end
	humanoid.WalkSpeed = speed
	humanoid.JumpPower = if stopped then 0 else settings.JumpPower

	local camera = Config.Camera
	local sliding = MovementController.mode == "Slide"
	CameraController.drop = if sliding or crouched then camera.CrouchDrop else 0
	CameraController.tilt = if MovementController.mode == "WallRun"
		then (if wallOnLeft then -camera.WallRunTilt else camera.WallRunTilt)
		elseif sliding then camera.SlideTilt
		else 0
	-- Plus on va vite, plus le champ de vision s'ouvre.
	local moving = flat(current.Root.AssemblyLinearVelocity).Magnitude
	local bonus = (moving - settings.WalkSpeed) * camera.FieldOfViewPerSpeed
	CameraController.fieldOfView = ClientSettings.values.FieldOfView
		+ math.clamp(bonus, 0, camera.MaxFieldOfViewBonus)

	current.Animations:setLoop(chooseLoop(current, sprinting and not crouched))
end

function MovementController.reset()
	MovementController.mode = "Normal"
	MovementController.combatMultiplier = 1
	lastWallNormal = nil
	slideWantedUntil = 0
	slideBoostAt = 0
	momentum = 0
	jumpWantedUntil = 0
	canDoubleJump = false
	knockedUntil = 0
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
