--!strict
-- Le corps du bot : il marche, se tourne vers sa cible et exécute les décisions de BotBrain.

local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local BotBrain = require(Shared.BotBrain)
local Config = require(Shared.Config)
local GroundSlam = require(Shared.GroundSlam)
local JumpPads = require(Shared.JumpPads)
local Mover = require(Shared.Mover)

local CombatService = require(script.Parent.CombatService)
local NpcFactory = require(script.Parent.NpcFactory)

local STEP = 0.05
local STUCK_TIME = 0.5
local PATH_TIME = 0.5 -- temps entre deux calculs de chemin
local PAD_SEARCH_DISTANCE = 60
local PAD_FLIGHT_TIME = 0.55
local PAD_MAX_SPEED = 58
local SLIDE_LENGTH = 20

local Bot = {}

local function flatDirection(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else nil
end

local function isClear(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return Workspace:Raycast(from, to - from, params) == nil
end

-- Renvoie une fonction qui donne la direction à suivre pour rejoindre la cible :
-- tout droit si c'est dégagé, sinon par le chemin calculé, sinon en montant par un jump pad.
local function createNavigator(model: Model, humanoid: Humanoid, root: BasePart)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local waypoints: { PathWaypoint } = {}
	local index = 1
	local nextPathAt = 0
	local pad: BasePart? = nil
	local dropDirection: Vector3? = nil

	local function computePath(goal: Vector3): boolean
		local ok = pcall(function()
			path:ComputeAsync(root.Position, goal)
		end)
		local found = ok and path.Status == Enum.PathStatus.Success
		waypoints = if found then path:GetWaypoints() else {}
		index = 2 -- le premier point est la position actuelle
		return found
	end

	return function(target: Model, targetRoot: BasePart, now: number): Vector3?
		local offset = targetRoot.Position - root.Position
		if humanoid.FloorMaterial == Enum.Material.Air then
			return dropDirection or flatDirection(offset)
		end
		if offset.Y < -5 and Vector3.new(offset.X, 0, offset.Z).Magnitude < 4 then
			-- Cible juste en dessous : on garde la même direction pour tomber du bord.
			dropDirection = dropDirection or flatDirection(root.CFrame.LookVector)
			return dropDirection
		end
		dropDirection = nil
		if math.abs(offset.Y) < 3 and isClear(root.Position, targetRoot.Position, { model, target }) then
			nextPathAt = 0
			return flatDirection(offset)
		end

		-- Cible plus haute et un jump pad sous les pieds : il s'envole vers elle, comme un joueur.
		local under = if offset.Y > 3 then JumpPads.under(root.Position) else nil
		if under then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			local direction = flatDirection(offset) or Vector3.zero
			local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
			local speed = math.min(distance / PAD_FLIGHT_TIME, PAD_MAX_SPEED)
			Mover.launch(root, direction * speed, JumpPads.speed(under), PAD_FLIGHT_TIME)
			return direction
		end

		if now >= nextPathAt then
			nextPathAt = now + PATH_TIME
			pad = nil
			-- Cible perchée et aucun chemin : le bot va chercher un jump pad.
			if not computePath(targetRoot.Position) and offset.Y > 5 then
				pad = JumpPads.nearest(targetRoot.Position, PAD_SEARCH_DISTANCE)
				if pad then
					computePath(pad.Position + Vector3.yAxis)
				end
			end
		end
		while waypoints[index] do
			local waypoint = waypoints[index]
			local step = waypoint.Position - root.Position
			if Vector3.new(step.X, 0, step.Z).Magnitude > 2 then
				if waypoint.Action == Enum.PathWaypointAction.Jump then
					humanoid.Jump = true
				end
				return flatDirection(step)
			end
			index += 1
		end
		return flatDirection(if pad then pad.Position - root.Position else offset)
	end
end

-- Glisse seulement en ligne droite vers sa cible, et jamais vers un trou.
local function canSlide(
	model: Model,
	root: BasePart,
	target: Model,
	targetRoot: BasePart,
	direction: Vector3
): boolean
	local offset = targetRoot.Position - root.Position
	if
		offset.Magnitude < Config.Bot.SlideDistance
		or math.abs(offset.Y) > 3
		or direction:Dot(offset.Unit) < 0.9
	then
		return false
	end
	local ahead = root.Position + direction * SLIDE_LENGTH
	return isClear(root.Position, targetRoot.Position, { model, target })
		and GroundSlam.groundBelow(root.Position, 1, { model }) ~= nil
		and GroundSlam.groundBelow(root.Position + direction * SLIDE_LENGTH / 2, 2, { model }) ~= nil
		and GroundSlam.groundBelow(ahead, 2, { model }) ~= nil
end

local function slide(root: BasePart, direction: Vector3, distance: number)
	local settings = Config.Movement
	local duration = math.min(SLIDE_LENGTH, distance - 6) / settings.SlideSpeed
	Mover.start(root, {
		Duration = duration,
		Velocity = function()
			return direction * settings.SlideSpeed
		end,
	})
end

-- Saute vers la cible, puis plonge dessus.
local function leapAndSlam(model: Model, humanoid: Humanoid, root: BasePart, targetRoot: BasePart)
	local settings = Config.Bot
	local offset = targetRoot.Position - root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	Mover.launch(root, flat * (0.5 / settings.SlamJumpTime), settings.SlamJumpUp, settings.SlamJumpTime)
	task.delay(settings.SlamJumpTime, function()
		if model.Parent and targetRoot.Parent then
			CombatService.npcSlam(model, targetRoot.Position - root.Position)
		end
	end)
end

-- `findTarget` donne le personnage à attaquer. `isActive` est faux pendant le décompte.
function Bot.spawn(name: string, cframe: CFrame, findTarget: () -> Model?, isActive: () -> boolean): Model
	local model, root = NpcFactory.create(name, cframe)
	CombatService.register(model, nil, function() end)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = Config.Bot.WalkSpeed

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.MaxTorque = 100000
	turn.Responsiveness = 40
	turn.CFrame = cframe.Rotation
	turn.Parent = root

	local navigate = createNavigator(model, humanoid, root)
	local random = Random.new()
	local brain = BotBrain.new(function()
		return random:NextNumber()
	end)

	task.spawn(function()
		local stuckFor = 0
		local sideStepUntil = 0
		local side = 1
		local strafe = 1
		local strafeAt = 0
		local slideAt = 0
		while model.Parent and not model:GetAttribute("KO") do
			task.wait(STEP)
			local now = Workspace:GetServerTimeNow()
			local target = findTarget()
			local targetRoot = target and target:FindFirstChild("HumanoidRootPart")
			if not isActive() or not target or not targetRoot or not targetRoot:IsA("BasePart") then
				humanoid:Move(Vector3.zero)
				CombatService.npcSetBlock(model, false)
				CombatService.npcLoop(model, "Idle")
				continue
			end

			local offset = targetRoot.Position - root.Position
			local direction = flatDirection(offset) or root.CFrame.LookVector
			turn.CFrame = CFrame.lookAlong(Vector3.zero, direction)

			local attackUntil: number = target:GetAttribute("AttackUntil") :: any or 0
			local ready = CombatService.isReady(model)
			local decision = brain:decide(now, {
				Distance = offset.Magnitude,
				TargetAttacking = now < attackUntil,
				Ready = ready,
				CanBlock = CombatService.canBlock(model),
			})

			CombatService.npcSetBlock(model, decision.Block)
			if decision.Dodge then
				CombatService.npcDodge(model, -direction)
			elseif decision.Attack then
				CombatService.npcAttack(model, decision.Attack)
			elseif decision.Slam and humanoid.FloorMaterial ~= Enum.Material.Air then
				leapAndSlam(model, humanoid, root, targetRoot)
			end

			local movement = Vector3.zero
			if ready and decision.Move == "Approach" then
				movement = navigate(target, targetRoot, now) or direction
				-- Toujours bloqué : on fait un pas de côté.
				if now < sideStepUntil then
					movement = (movement * 0.3 + movement:Cross(Vector3.yAxis) * side).Unit
				elseif root.AssemblyLinearVelocity.Magnitude < 3 then
					stuckFor += STEP
					if stuckFor > STUCK_TIME then
						stuckFor = 0
						side = -side
						sideStepUntil = now + 0.7
					end
				else
					stuckFor = 0
				end
				if now >= slideAt and canSlide(model, root, target, targetRoot, movement) then
					slideAt = now + Config.Bot.SlidePause * (0.7 + random:NextNumber())
					slide(root, movement, offset.Magnitude)
				end
			elseif ready then
				-- Au contact, il tourne autour de sa cible au lieu de rester planté.
				if now >= strafeAt then
					strafeAt = now + 0.3 + random:NextNumber() * 0.7
					strafe = -strafe
					humanoid.Jump = random:NextNumber() < Config.Bot.JumpChance
				end
				movement = direction:Cross(Vector3.yAxis) * strafe * 0.8
				if decision.Move == "Retreat" then
					movement -= direction * 0.5
				end
			end
			humanoid:Move(movement * (if decision.Block then Config.Combat.BlockMoveMultiplier else 1))
			CombatService.npcLoop(model, if movement.Magnitude > 0.1 then "Run" else "Idle")
		end
		humanoid:Move(Vector3.zero)
		CombatService.npcLoop(model, nil)
	end)
	return model
end

return Bot
