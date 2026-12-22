--!strict
-- Mannequins de la zone d'entraînement. Leur place est dans la map (pièces "DepartMannequin").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local CombatService = require(script.Parent.CombatService)
local NpcFactory = require(script.Parent.NpcFactory)

type Dummy = { Name: string, CFrame: CFrame, Behavior: string } -- "Idle", "Block" ou "Attack"

local ATTACK_DISTANCE = 7
local ATTACK_DELAY = 1.5

local TrainingDummies = {}

local function closestPlayer(position: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDistance = ATTACK_DISTANCE
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and not character:GetAttribute("KO") then
			local distance = (root.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = root, distance
			end
		end
	end
	return best
end

local function spawnDummy(dummy: Dummy)
	local model, root = NpcFactory.create(dummy.Name, dummy.CFrame)

	local alive = true
	local function respawn()
		if alive then
			alive = false
			model:Destroy()
			spawnDummy(dummy)
		end
	end
	CombatService.register(model, nil, respawn)

	task.spawn(function()
		while alive do
			task.wait(if dummy.Behavior == "Attack" then ATTACK_DELAY else 0.3)
			if not alive or not model.Parent then
				-- Tombé hors de la carte
				respawn()
				return
			end
			if not CombatService.isReady(model) then
				continue
			end
			if dummy.Behavior == "Block" then
				CombatService.npcSetBlock(model, true)
			elseif dummy.Behavior == "Attack" then
				local target = closestPlayer(root.Position)
				if target then
					local at = Vector3.new(target.Position.X, root.Position.Y, target.Position.Z)
					if (at - root.Position).Magnitude > 0.1 then
						root.CFrame = CFrame.lookAt(root.Position, at)
					end
					CombatService.npcAttack(model, "Punch1")
				end
			end
		end
	end)
end

function TrainingDummies.start()
	for _, point in CollectionService:GetTagged("DepartMannequin") do
		task.spawn(spawnDummy, {
			Name = point:GetAttribute("Nom") :: string,
			CFrame = (point :: BasePart).CFrame,
			Behavior = point:GetAttribute("Comportement") :: string,
		})
	end
end

return TrainingDummies
