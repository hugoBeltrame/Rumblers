--!strict
-- Mannequins pour s'entraîner seul. Vide la liste DUMMIES pour les enlever.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)

type Dummy = { Name: string, Position: Vector3, Behavior: "Idle" | "Block" | "Attack" }

local DUMMIES: { Dummy } = {
	{ Name = "Mannequin", Position = Vector3.new(-14, 3.5, -20), Behavior = "Idle" },
	{ Name = "Bloqueur", Position = Vector3.new(0, 3.5, -20), Behavior = "Block" },
	{ Name = "Boxeur", Position = Vector3.new(14, 3.5, -20), Behavior = "Attack" },
	-- Juste devant le mur orange, pour tester le stun du frontkick
	{ Name = "Teste le frontkick", Position = Vector3.new(0, 3.5, -40), Behavior = "Idle" },
}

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
	local model = Players:CreateHumanoidModelFromDescriptionAsync(
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15
	)
	model.Name = dummy.Name
	-- Tourné vers le point de départ des joueurs
	model:PivotTo(CFrame.lookAt(dummy.Position, Vector3.new(dummy.Position.X, dummy.Position.Y, 0)))
	model.Parent = Workspace
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root:SetNetworkOwner(nil)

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
				CombatService.npcBlock(model)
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
	for _, dummy in DUMMIES do
		task.spawn(spawnDummy, dummy)
	end
end

return TrainingDummies
