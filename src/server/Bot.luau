--!strict
-- Le corps du bot : il marche, se tourne vers sa cible et exécute les décisions de BotBrain.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local BotBrain = require(Shared.BotBrain)
local Config = require(Shared.Config)

local CombatService = require(script.Parent.CombatService)
local NpcFactory = require(script.Parent.NpcFactory)

local STEP = 0.05
local STUCK_TIME = 0.5

local Bot = {}

local function flatDirection(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else nil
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

	local random = Random.new()
	local brain = BotBrain.new(function()
		return random:NextNumber()
	end)

	task.spawn(function()
		local stuckFor = 0
		local sideStepUntil = 0
		local side = 1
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
			})

			CombatService.npcSetBlock(model, decision.Block)
			if decision.Dodge then
				CombatService.npcDodge(model, -direction)
			elseif decision.Attack then
				CombatService.npcAttack(model, decision.Attack)
			end

			local movement = Vector3.zero
			if ready and decision.Move == "Approach" then
				movement = direction
				-- Bloqué par un obstacle : on le contourne par le côté.
				if now < sideStepUntil then
					movement = (direction * 0.3 + direction:Cross(Vector3.yAxis) * side).Unit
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
			elseif ready and decision.Move == "Retreat" then
				movement = -direction * 0.6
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
