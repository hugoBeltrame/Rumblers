--!strict
-- Le serveur décide de tout : qui a touché qui, les dégâts, le recul, les étourdissements et les K.O.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local AnimationPlayer = require(Shared.AnimationPlayer)
local CombatRules = require(Shared.CombatRules)
local Config = require(Shared.Config)
local Fighter = require(Shared.Fighter)
local GroundSlam = require(Shared.GroundSlam)
local Hitbox = require(Shared.Hitbox)
local Mover = require(Shared.Mover)

local CombatRequest = ReplicatedStorage.Remotes.CombatRequest
local CombatEvent = ReplicatedStorage.Remotes.CombatEvent

type Entry = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Fighter: Fighter.Fighter,
	Player: Player?,
	-- Seulement pour les mannequins : le client d'un joueur joue ses propres animations.
	Animations: AnimationPlayer.AnimationPlayer?,
	OnKnockOut: () -> (),
}

local CombatService = {}
local entries: { [Model]: Entry } = {}
local npcSeq = 0

-- Changés par MatchService pour appliquer les règles du duel.
CombatService.canHit = function(_attacker: Model, _target: Model): boolean
	return true
end
CombatService.canRespawn = function(_player: Player): boolean
	return true
end

local knockOutListeners: { (victim: Model, attacker: Model?) -> () } = {}

local blockListeners: { (blocker: Model) -> () } = {}

local damageListeners: { (attacker: Model, amount: number, attackId: string) -> () } = {}

function CombatService.onDamage(listener: (attacker: Model, amount: number, attackId: string) -> ())
	table.insert(damageListeners, listener)
end

function CombatService.onBlock(listener: (blocker: Model) -> ())
	table.insert(blockListeners, listener)
end

function CombatService.onKnockOut(listener: (victim: Model, attacker: Model?) -> ())
	table.insert(knockOutListeners, listener)
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Les attributs sont visibles par tous les clients (interface, effets, animations).
local function publish(entry: Entry)
	local fighter = entry.Fighter
	local model = entry.Model
	model:SetAttribute("Blocking", fighter:isBlocking(now()))
	model:SetAttribute("Charging", fighter:isCharging())
	model:SetAttribute("AttackUntil", fighter:attackUntil())
	model:SetAttribute("StunnedUntil", fighter.stunnedUntil)
	model:SetAttribute("HeavyStun", fighter.heavyStun)
	model:SetAttribute("KO", fighter.knockedOut)
	local shield = model:FindFirstChildOfClass("ForceField")
	if shield and now() >= fighter.protectedUntil then
		shield:Destroy()
	end
end

-- Roblox annonce un personnage avant de le mettre dans le Workspace.
local function waitInWorkspace(model: Model): boolean
	local deadline = os.clock() + 10
	while not model:IsDescendantOf(Workspace) and os.clock() < deadline do
		task.wait()
	end
	return model:IsDescendantOf(Workspace)
end

function CombatService.register(model: Model, player: Player?, onKnockOut: () -> ())
	if not waitInWorkspace(model) then
		return
	end
	local humanoid = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not root or not model.Parent then
		return
	end

	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = Config.Combat.MaxHealth
	humanoid.Health = Config.Combat.MaxHealth
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Movement.JumpPower

	local entry: Entry = {
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Fighter = Fighter.new(),
		Player = player,
		Animations = if player then nil else AnimationPlayer.new(humanoid),
		OnKnockOut = onKnockOut,
	}
	entries[model] = entry
	model:SetAttribute("Fighter", true)
	publish(entry)

	-- Mort sans coup reçu (tombé dans le vide par exemple) : compte aussi comme un K.O.
	humanoid.Died:Connect(function()
		if entries[model] == entry and not entry.Fighter.knockedOut then
			entry.Fighter:knockOut()
			publish(entry)
			for _, listener in knockOutListeners do
				listener(model, nil)
			end
			if not player then
				task.delay(Config.Combat.KnockoutDuration, onKnockOut)
			end
		end
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			entries[model] = nil
		end
	end)
end

function CombatService.isRegistered(model: Model): boolean
	return entries[model] ~= nil
end

-- Intouchable pendant un court instant, ou jusqu'à sa première attaque.
function CombatService.protect(model: Model, duration: number)
	local entry = entries[model]
	if not entry then
		return
	end
	entry.Fighter.protectedUntil = now() + duration
	if not model:FindFirstChildOfClass("ForceField") then
		Instance.new("ForceField").Parent = model
	end
	task.delay(duration, function()
		if entries[model] == entry then
			publish(entry)
		end
	end)
end

function CombatService.healthOf(model: Model): number
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return if humanoid and not model:GetAttribute("KO") then humanoid.Health else 0
end

function CombatService.isReady(model: Model): boolean
	local entry = entries[model]
	return entry ~= nil and not entry.Fighter.knockedOut and not entry.Fighter:isStunned(now())
end

function CombatService.canBlock(model: Model): boolean
	local entry = entries[model]
	return entry ~= nil and entry.Fighter:canBlock(now())
end

local function react(entry: Entry, animation: string)
	if entry.Player then
		CombatEvent:FireClient(entry.Player, "Reaction", animation)
	elseif entry.Animations then
		entry.Animations:play(animation)
	end
end

local function impact(entry: Entry, kind: string, attacker: Entry?, attackId: string?)
	local from = attacker and attacker.Model
	CombatEvent:FireAllClients("Impact", entry.Root.Position, kind, from, entry.Model, attackId)
end

local function fighterModels(): { Instance }
	local models: { Instance } = {}
	for model in entries do
		table.insert(models, model)
	end
	return models
end

local function wallsOnly(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = fighterModels()
	params.RespectCanCollide = true
	return params
end

-- Cherche un mur sur le trajet du recul et étourdit l'ennemi au moment où il arrive dessus.
local function scheduleWallStun(target: Entry, direction: Vector3, distance: number)
	local wall = Workspace:Spherecast(target.Root.Position, 0.5, direction * (distance + 0.5), wallsOnly())
	if not wall or math.abs(wall.Normal.Y) > 0.4 or wall.Normal:Dot(direction) > -0.5 then
		return
	end
	-- 0,5 stud : écart entre le rayon de la sphère et l'épaisseur du personnage.
	local travel = math.clamp(wall.Distance - 0.5, 0, distance)
	local delay = CombatRules.timeToReach(travel, distance, Config.Combat.KnockbackDuration)
	task.delay(delay, function()
		if entries[target.Model] == target and target.Fighter:applyWallStun(now()) then
			react(target, "WallStun")
			impact(target, "WallStun")
			publish(target)
		end
	end)
end

local function knockOut(entry: Entry, attacker: Entry)
	entry.Fighter:knockOut()
	-- La vie reste à 1 pour que Roblox ne lance pas sa propre mort : le K.O. est une animation.
	entry.Humanoid.Health = 1
	entry.Humanoid.WalkSpeed = 0
	if entry.Animations and not entry.Animations:has("KO") then
		entry.Humanoid.PlatformStand = true
	end
	react(entry, "KO")
	impact(entry, "KO", attacker)
	publish(entry)
	for _, listener in knockOutListeners do
		listener(entry.Model, attacker.Model)
	end
	task.delay(Config.Combat.KnockoutDuration, entry.OnKnockOut)
end

local function horizontal(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	return if flat.Magnitude > 0.01 then flat.Unit else nil
end

-- `origin` : d'où vient le coup. `power` : sa force, pour un impact au sol plus ou moins proche.
local function resolveHit(
	attacker: Entry,
	target: Entry,
	attackId: string,
	chargeAlpha: number,
	origin: Vector3,
	power: number?
)
	local toTarget = horizontal(target.Root.Position - origin)
		or horizontal(attacker.Root.CFrame.LookVector)
		or Vector3.zAxis
	local facing = horizontal(target.Root.CFrame.LookVector) or Vector3.zAxis
	local inFront = CombatRules.isInFront(facing:Dot(-toTarget))

	local result = target.Fighter:receiveHit(now(), attackId, chargeAlpha, inFront, power)
	if result.Outcome == "Ignored" then
		return
	elseif result.Outcome == "Dodged" then
		impact(target, "Dodged", attacker)
		return
	end

	local attack = Config.Attacks[attackId]
	local kind: string = result.Outcome
	if result.Outcome == "Hit" then
		kind = if attack.Heavy then "Heavy" else "Light"
	end
	impact(target, kind, attacker, attackId)
	if result.Outcome == "Countered" then
		attacker.Fighter:applyCounter(now())
		react(attacker, "Countered")
		publish(attacker)
	end

	if result.Damage > 0 then
		for _, listener in damageListeners do
			listener(attacker.Model, math.min(result.Damage, target.Humanoid.Health), attackId)
		end
	end
	if result.Outcome == "Blocked" or result.Outcome == "Countered" then
		for _, listener in blockListeners do
			listener(target.Model)
		end
	end
	-- « VieMin » : dans le tutoriel, on ne peut pas être mis K.O.
	local lowest: number = target.Model:GetAttribute("VieMin") :: any or 0
	local health = math.max(target.Humanoid.Health - result.Damage, lowest)
	if health <= 0 then
		knockOut(target, attacker)
	else
		target.Humanoid.Health = health
		if result.Outcome ~= "Hit" then
			react(target, "BlockHit")
		elseif attack.WallStun then
			react(target, "Knockback")
		else
			react(target, if attack.Heavy then "HitHeavy" else "HitLight")
		end
	end
	publish(target)

	if result.Knockback > 0 then
		local duration = Config.Combat.KnockbackDuration
		if target.Player then
			CombatEvent:FireClient(target.Player, "Knockback", toTarget, result.Knockback, duration)
		else
			Mover.knockback(target.Root, toTarget, result.Knockback, duration)
		end
		if attack.WallStun and health > 0 and result.Outcome == "Hit" then
			scheduleWallStun(target, toTarget, result.Knockback)
		end
	end
end

-- Le client dit qui il a touché, le serveur vérifie que c'est possible.
local function onHitClaim(attacker: Entry, seq: number, targetModel: Model)
	local target = entries[targetModel]
	if not target or target == attacker or not CombatService.canHit(attacker.Model, targetModel) then
		return
	end
	local offset = target.Root.Position - attacker.Root.Position
	-- Vérifie d'abord la distance maximale de tous les coups, avant de consommer le coup.
	if offset.Magnitude > 30 or Workspace:Raycast(attacker.Root.Position, offset, wallsOnly()) then
		return
	end
	local attackId, chargeAlpha = attacker.Fighter:claimHit(now(), seq, targetModel)
	if not attackId then
		return
	end
	local attack = Config.Attacks[attackId]
	if offset.Magnitude > attack.Range + Config.Combat.RangeTolerance then
		return
	end
	resolveHit(attacker, target, attackId, chargeAlpha, attacker.Root.Position)
end

-- L'impact d'un coup de pied vers le sol : le serveur cherche lui-même qui est dans la zone.
local function onSlamLanded(attacker: Entry, seq: number, position: Vector3)
	-- La position connue du serveur est toujours un peu en retard sur celle du joueur, qui tombe vite.
	local gap = position - attacker.Root.Position
	local slam = Config.Slam
	-- « not <= » refuse aussi une position qui n'est pas un nombre.
	if
		not (Vector3.new(gap.X, 0, gap.Z).Magnitude <= slam.LandToleranceFlat)
		or not (math.abs(gap.Y) <= slam.LandToleranceUp)
	then
		return
	end
	-- 7 studs de marge : il peut avoir atterri sur la tête de quelqu'un.
	local ground = GroundSlam.groundBelow(position, 7, fighterModels())
	if not ground or not attacker.Fighter:landSlam(now(), seq) then
		return
	end
	CombatEvent:FireAllClients("Slam", ground, attacker.Model)

	local origin = ground + Vector3.new(0, 2, 0)
	local walls = wallsOnly()
	local targets: { [Entry]: number } = {}
	for model, target in entries do
		local offset = target.Root.Position - ground
		local power = CombatRules.slamPower(Vector3.new(offset.X, 0, offset.Z).Magnitude)
		-- 3 studs : hauteur du centre d'un personnage debout.
		local reached = power > 0 and math.abs(offset.Y - 3) <= slam.MaxHeightGap
		if
			target ~= attacker
			and reached
			and CombatService.canHit(attacker.Model, model)
			and not Workspace:Raycast(origin, target.Root.Position - origin, walls)
		then
			targets[target] = power
		end
	end
	for target, power in targets do
		resolveHit(attacker, target, "GroundSlam", 0, ground, power)
	end
end

local function onRequest(player: Player, action: unknown, a: unknown, b: unknown)
	local character = player.Character
	local entry = character and entries[character]
	if not entry then
		return
	end
	local fighter = entry.Fighter

	if action == "Attack" and typeof(a) == "string" and typeof(b) == "number" then
		fighter:tryAttack(now(), a, b)
	elseif action == "Hit" and typeof(a) == "number" and typeof(b) == "Instance" and b:IsA("Model") then
		onHitClaim(entry, a, b)
		return
	elseif action == "Land" and typeof(a) == "number" and typeof(b) == "Vector3" then
		onSlamLanded(entry, a, b)
	elseif action == "ChargeStart" then
		fighter:startCharge(now())
	elseif action == "ChargeCancel" then
		fighter:cancelCharge()
	elseif action == "Block" and typeof(a) == "boolean" then
		fighter:setBlocking(now(), a)
	elseif action == "Dodge" then
		fighter:tryDodge(now())
	else
		return
	end
	publish(entry)
end

-- Fait frapper un mannequin.
function CombatService.npcAttack(model: Model, attackId: string)
	local entry = entries[model]
	if not entry then
		return
	end
	local attacker: Entry = entry
	npcSeq += 1
	local seq = npcSeq
	if not entry.Fighter:tryAttack(now(), attackId, seq) then
		return
	end
	publish(entry)
	local attack = Config.Attacks[attackId]
	if entry.Animations then
		entry.Animations:play(attackId, CombatRules.duration(attack))
	end
	task.delay(attack.Windup, function()
		local look = attacker.Root.CFrame.LookVector
		Hitbox.showDebug(attacker.Root.Position, look, attack)
		for _, targetModel in Hitbox.find(model, attacker.Root.Position, look, attack) do
			onHitClaim(attacker, seq, targetModel)
		end
	end)
end

-- Un mannequin déjà en l'air plonge dans la direction donnée.
function CombatService.npcSlam(model: Model, aim: Vector3)
	local entry = entries[model]
	if not entry then
		return
	end
	local attacker: Entry = entry
	npcSeq += 1
	local seq = npcSeq
	if not attacker.Fighter:tryAttack(now(), "GroundSlam", seq) then
		return
	end
	publish(attacker)
	local animations = attacker.Animations
	if animations then
		animations:play("GroundSlam")
	end
	GroundSlam.dive(attacker.Root, aim, function(landedAt)
		if landedAt and entries[model] == attacker then
			if animations then
				animations:play("GroundSlamLand", Config.Attacks.GroundSlam.Recovery)
			end
			onSlamLanded(attacker, seq, landedAt)
			publish(attacker)
		elseif animations then
			animations:stopAction("GroundSlam")
		end
	end)
end

function CombatService.npcSetBlock(model: Model, blocking: boolean)
	local entry = entries[model]
	if not entry then
		return
	end
	if entry.Fighter:isBlocking(now()) == blocking or not entry.Fighter:setBlocking(now(), blocking) then
		return
	end
	if entry.Animations then
		entry.Animations:setHold("BlockHold", blocking)
	end
	publish(entry)
end

function CombatService.npcDodge(model: Model, direction: Vector3)
	local entry = entries[model]
	if not entry or not entry.Fighter:tryDodge(now()) then
		return
	end
	if entry.Animations then
		entry.Animations:play("DodgeBack", Config.Movement.DodgeDuration)
	end
	local movement = Config.Movement
	Mover.start(entry.Root, {
		Duration = movement.DodgeDuration,
		Velocity = function()
			return direction * (movement.DodgeDistance / movement.DodgeDuration)
		end,
	})
	publish(entry)
end

function CombatService.npcLoop(model: Model, animation: string?)
	local entry = entries[model]
	if entry and entry.Animations then
		entry.Animations:setLoop(animation)
	end
end

local function startRegeneration()
	while true do
		local dt = task.wait(0.2)
		for _, entry in entries do
			local fighter = entry.Fighter
			if not fighter.knockedOut then
				if now() - fighter.lastHurt > Config.Combat.RegenDelay then
					entry.Humanoid.Health += Config.Combat.RegenPerSecond * dt
				end
				-- Un blocage tenu trop longtemps s'arrête tout seul.
				local blocking = fighter:isBlocking(now())
				entry.Model:SetAttribute("Blocking", blocking)
				if entry.Animations then
					entry.Animations:setHold("BlockHold", blocking)
				end
			end
		end
	end
end

-- Le skin de base : tête et bras jaunes, torse bleu, jambes vertes.
local function wearBasicSkin(humanoid: Humanoid)
	local yellow, blue, green = Color3.fromRGB(245, 205, 48), Color3.fromRGB(13, 105, 172), Color3.fromRGB(75, 151, 75)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = yellow
	description.LeftArmColor, description.RightArmColor = yellow, yellow
	description.LeftLegColor, description.RightLegColor = green, green
	description.TorsoColor = blue
	local ok, message = pcall(humanoid.ApplyDescriptionAsync, humanoid, description)
	if not ok then
		warn("Skin de base impossible : " .. tostring(message))
	end
end

local function onCharacter(player: Player, character: Model)
	CombatService.register(character, player, function()
		if player.Parent and player.Character == character and CombatService.canRespawn(player) then
			player:LoadCharacterAsync()
		end
	end)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and not player.CanLoadCharacterAppearance then
		task.spawn(wearBasicSkin, humanoid)
	end
	if humanoid and humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warn(
			"Rumblers est fait pour des personnages R15 : change le type d'avatar dans les paramètres du jeu."
		)
	end
end

function CombatService.start()
	Workspace.Gravity = Config.Movement.Gravity
	local function onPlayer(player: Player)
		if table.find(Config.BasicSkinPlayers, player.UserId) then
			player.CanLoadCharacterAppearance = false -- voir wearBasicSkin
		end
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			onCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	CombatRequest.OnServerEvent:Connect(onRequest)
	task.spawn(startRegeneration)
end

return CombatService
