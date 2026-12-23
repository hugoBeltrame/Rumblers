--!strict
-- Lance les coups du joueur, cherche qui est touché et prévient le serveur, qui vérifie tout.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CombatRules = require(Shared.CombatRules)
local Config = require(Shared.Config)
local GroundSlam = require(Shared.GroundSlam)
local Hitbox = require(Shared.Hitbox)

local Announcer = require(script.Parent.Announcer)
local CameraController = require(script.Parent.CameraController)
local Crowd = require(script.Parent.Crowd)
local Effects = require(script.Parent.Effects)
local EnemyBars = require(script.Parent.EnemyBars)
local Inspections = require(script.Parent.Inspections)
local KnockOutEffects = require(script.Parent.KnockOutEffects)
local LocalFighter = require(script.Parent.LocalFighter)
local MovementController = require(script.Parent.MovementController)
local Music = require(script.Parent.Music)
local SceneEffects = require(script.Parent.SceneEffects)
local SceneLights = require(script.Parent.SceneLights)
local ScreenEffects = require(script.Parent.ScreenEffects)
local Shockwave = require(script.Parent.Shockwave)
local Sounds = require(script.Parent.Sounds)
local Stadium = require(script.Parent.Stadium)

local CombatRequest = ReplicatedStorage.Remotes.CombatRequest
local CombatEvent = ReplicatedStorage.Remotes.CombatEvent

local settings = Config.Combat
local SLAM_SHAKE_DISTANCE = 35
-- Les coups dont le bruit dans le vide n'est pas celui d'un poing.
local SWING_SOUNDS: { [string]: string } = { FrontKick = "KickSwing", GroundSlam = "SlamDive" }

type Attack = {
	Id: string,
	Data: Config.Attack,
	Seq: number,
	StartedAt: number,
	Hits: { [Model]: boolean },
	Checked: boolean,
}

local CombatController = {}

local seq = 0
local attack: Attack? = nil
local lastPunch = 0
local lastPunchEnd = 0
local cooldowns: { [string]: number } = {}
local dodgeReadyAt = 0
local pressedAt: number? = nil
local charging = false
local blockHeld = false
local blockSent = false
local blockSentAt = 0
local blockUntil = 0
local blockReadyAt = 0
local inspecting: string? = nil
local buffered: { Run: () -> (), Expires: number }? = nil

local function canAct(): boolean
	return LocalFighter.current ~= nil
		and attack == nil
		and MovementController.mode ~= "Dodge"
		and not LocalFighter.isStunned()
		and not LocalFighter.isKnockedOut()
		and not LocalFighter.isFrozen()
end

local function stopBlock()
	if blockSent then
		blockSent = false
		blockReadyAt = os.clock() + settings.BlockCooldown
	end
end

local function sendBlock(blocking: boolean)
	if not blocking then
		stopBlock()
	elseif not blockSent then
		blockSent = true
		blockUntil = os.clock() + settings.BlockMaxTime
	end
	blockSentAt = os.clock()
	CombatRequest:FireServer("Block", blocking)
end

function CombatController.cancelCharge()
	if charging then
		charging = false
		CombatRequest:FireServer("ChargeCancel")
	end
	pressedAt = nil
end

-- Fait l'action maintenant, ou dès que possible si on a appuyé un tout petit peu trop tôt.
-- `getReadyAt` est relu à chaque essai, car il peut changer entre-temps (en l'air ou au sol).
local function runOrBuffer(getReadyAt: () -> number, run: () -> ())
	local now = os.clock()
	local readyAt = getReadyAt()
	if canAct() and now >= readyAt then
		buffered = nil
		run()
	elseif readyAt - now < settings.InputBuffer then
		buffered = {
			Run = function()
				runOrBuffer(getReadyAt, run)
			end,
			Expires = now + settings.InputBuffer,
		}
	end
end

local function startAttack(id: string)
	local current = LocalFighter.current
	if not current then
		return
	end
	if blockSent then
		sendBlock(false)
	end
	local data = Config.Attacks[id]
	local duration = CombatRules.duration(data)
	seq += 1
	attack = { Id = id, Data = data, Seq = seq, StartedAt = os.clock(), Hits = {}, Checked = false }
	CombatRequest:FireServer("Attack", id, seq)

	local punch = CombatRules.punchIndex(id)
	lastPunch = punch or 0
	lastPunchEnd = if punch then os.clock() + duration else 0

	current.Animations:play(id, duration)
	Sounds.play(SWING_SOUNDS[id] or (if data.Heavy then "HeavySwing" else "Swing"))
	CameraController.shake(if data.Heavy then 1.6 else 0.7)
	MovementController.lunge(CameraController.look(), data.Lunge, data.Windup + data.Active)
end

function CombatController.pressPunch()
	pressedAt = os.clock()
end

function CombatController.releasePunch()
	if not pressedAt then
		return
	end
	pressedAt = nil
	if charging then
		charging = false
		if canAct() then
			startAttack("ChargedPunch")
		else
			CombatRequest:FireServer("ChargeCancel")
		end
		return
	end
	runOrBuffer(function()
		return 0
	end, function()
		startAttack(`Punch{CombatRules.nextPunch(lastPunch, lastPunchEnd, os.clock())}`)
	end)
end

local function slamEffects(ground: Vector3, current: LocalFighter.Current?)
	Shockwave.slam(ground)
	Effects.impact(ground + Vector3.new(0, 1, 0), "Slam")
	if Stadium.isHere(ground) then
		Crowd.react("Slam")
	end
	if current then
		local distance = (current.Root.Position - ground).Magnitude
		CameraController.shake(6 * math.max(0, 1 - distance / SLAM_SHAKE_DISTANCE))
	end
end

local function groundSlam()
	local current = LocalFighter.current
	if not current then
		return
	end
	startAttack("GroundSlam")
	local dive = attack :: Attack
	MovementController.slam(CameraController.look(), function(landedAt)
		if attack ~= dive then
			return -- étourdi ou K.O. en plein vol
		elseif not landedAt then
			attack = nil
			current.Animations:stopAction("GroundSlam")
			return
		end
		CombatRequest:FireServer("Land", dive.Seq, landedAt)
		-- Il ne reste que le temps de se relever.
		dive.StartedAt = os.clock() - dive.Data.Windup - dive.Data.Active
		current.Animations:play("GroundSlamLand", dive.Data.Recovery)
		local ground = GroundSlam.groundBelow(landedAt, 7, { current.Character })
		if ground then
			slamEffects(ground, current)
			CameraController.tremble(4.5, 0.6)
		end
	end)
end

-- Un seul bouton : frontkick au sol, coup de pied vers le sol en l'air.
local function kickReadyAt(): number
	if not MovementController.isAirborne() then
		return cooldowns.FrontKick or 0
	elseif MovementController.canSlam() then
		return cooldowns.GroundSlam or 0
	end
	-- Trop bas : le saut commence à peine, ou on va toucher le sol. Un instant plus tard, on saura.
	return math.max(cooldowns.GroundSlam or 0, os.clock() + 0.01)
end

function CombatController.kick()
	CombatController.cancelCharge()
	runOrBuffer(kickReadyAt, function()
		if not MovementController.isAirborne() then
			cooldowns.FrontKick = os.clock() + Config.Attacks.FrontKick.Cooldown
			startAttack("FrontKick")
		else
			cooldowns.GroundSlam = os.clock() + Config.Attacks.GroundSlam.Cooldown
			groundSlam()
		end
	end)
end

function CombatController.setBlock(held: boolean)
	blockHeld = held
	if held then
		CombatController.cancelCharge()
	end
end

function CombatController.dodge()
	CombatController.cancelCharge()
	-- L'esquive coupe la fin d'un coup : on peut frapper puis filer aussitôt.
	if
		attack
		and attack.Id ~= "GroundSlam"
		and os.clock() >= dodgeReadyAt
		and os.clock() - attack.StartedAt > attack.Data.Windup + attack.Data.Active
	then
		attack = nil
	end
	runOrBuffer(function()
		return dodgeReadyAt
	end, function()
		local current = LocalFighter.current
		local animation = MovementController.dodge()
		if current and animation then
			dodgeReadyAt = os.clock() + settings.DodgeCooldown
			stopBlock() -- le serveur baisse la garde pendant l'esquive
			CombatRequest:FireServer("Dodge")
			current.Animations:play(animation, Config.Movement.DodgeDuration)
		end
	end)
end

-- Regarder ses gants, ou ses mains nues. N'importe quelle action la coupe ; permis aussi pendant le décompte.
function CombatController.inspect()
	local current = LocalFighter.current
	local busy = attack ~= nil or charging or blockSent or MovementController.mode == "Dodge"
	if current and not busy and not LocalFighter.isStunned() and not LocalFighter.isKnockedOut() then
		inspecting = Inspections.nameFor(current.Character)
		current.Animations:play(inspecting :: string)
	end
end

-- Pour l'interface : 0 = pas de charge, 1 = maximum
function CombatController.chargeAlpha(): number
	return if charging and pressedAt then CombatRules.chargeAlpha(os.clock() - pressedAt) else 0
end

-- Pour l'interface : secondes restantes avant de pouvoir refaire ce coup (ou « Dodge » et « Block »)
function CombatController.cooldown(id: string): number
	if id == "Dodge" then
		return math.max(0, dodgeReadyAt - os.clock())
	elseif id == "Block" then
		return math.max(0, blockReadyAt - os.clock())
	end
	return math.max(0, (cooldowns[id] or 0) - os.clock())
end

-- Pour l'interface : ce qu'il reste de blocage, ou où en est sa recharge (0 à 1)
function CombatController.blockAlpha(): number
	if blockSent then
		return math.clamp((blockUntil - os.clock()) / settings.BlockMaxTime, 0, 1)
	end
	return 1 - CombatController.cooldown("Block") / settings.BlockCooldown
end

local function updateAttack(current: LocalFighter.Current, active: Attack, now: number)
	local elapsed = now - active.StartedAt
	local data = active.Data
	-- Le coup de pied vers le sol ne touche qu'à l'atterrissage, et c'est le serveur qui cherche qui.
	local hits = active.Id ~= "GroundSlam"
	local inWindow = elapsed >= data.Windup and elapsed <= data.Windup + data.Active
	-- Sur un ordinateur qui rame, on vérifie quand même au moins une fois.
	if hits and (inWindow or (elapsed > data.Windup and not active.Checked)) then
		local origin, look = current.Root.Position, CameraController.look()
		if not active.Checked then
			active.Checked = true
			Hitbox.showDebug(origin, look, data)
		end
		for _, target in Hitbox.find(current.Character, origin, look, data) do
			if not active.Hits[target] then
				active.Hits[target] = true
				CombatRequest:FireServer("Hit", active.Seq, target)
			end
		end
	end
	if elapsed >= CombatRules.duration(data) then
		attack = nil
	end
end

local function updateCharge(now: number)
	if not pressedAt then
		return
	end
	local held = now - pressedAt
	if not charging and held >= settings.PunchHoldThreshold and canAct() then
		if blockSent then
			sendBlock(false)
		end
		charging = true
		-- La charge commence maintenant, même si le clic a été pressé pendant un autre coup.
		pressedAt = now - settings.PunchHoldThreshold
		CombatRequest:FireServer("ChargeStart")
	elseif charging and held >= settings.ChargeAutoRelease then
		CombatController.releasePunch()
	end
end

local function updateBlock(current: LocalFighter.Current, now: number)
	local ready = if blockSent then now < blockUntil else now >= blockReadyAt
	local shouldBlock = blockHeld and ready and not charging and canAct()
	if shouldBlock ~= blockSent then
		sendBlock(shouldBlock)
	elseif blockSent and now - blockSentAt > 0.5 and not LocalFighter.get("Blocking") then
		sendBlock(true) -- le serveur avait refusé, on redemande
	end
	ScreenEffects.blocking = blockSent
	if inspecting and (blockSent or charging) then
		current.Animations:stopAction(inspecting)
		inspecting = nil
	end
	current.Animations:setHold("BlockHold", blockSent)
	current.Animations:setHold("ChargeHold", charging)
end

local function update()
	local current = LocalFighter.current
	if not current then
		return
	end
	local now = os.clock()

	if LocalFighter.isStunned() or LocalFighter.isKnockedOut() then
		attack = nil
		buffered = nil
		CombatController.cancelCharge()
	end
	if attack then
		updateAttack(current, attack, now)
	end
	if buffered then
		if now > buffered.Expires then
			buffered = nil
		elseif canAct() then
			buffered.Run()
		end
	end
	updateCharge(now)
	updateBlock(current, now)

	local multiplier = 1
	if attack then
		multiplier = attack.Data.MoveMultiplier
	elseif charging then
		multiplier = settings.ChargeMoveMultiplier
	elseif blockSent then
		multiplier = settings.BlockMoveMultiplier
	end
	MovementController.combatMultiplier = multiplier
end

local function onEvent(kind: string, ...: any)
	local current = LocalFighter.current
	if kind == "Impact" then
		local position: Vector3, impact: string, attacker: Model?, target: Model?, attackId: string? = ...
		Effects.impact(position, impact, if impact == "Countered" then attacker else target, attacker)
		if target and (not current or target ~= current.Character) then
			EnemyBars.hit(target, impact)
		end
		if target and Stadium.isHere(position) then
			Crowd.react(impact)
			if impact == "KO" then
				SceneLights.knockOut(position, target)
				KnockOutEffects.play(position, target, attacker)
				Announcer.knockOut(target, attacker)
				Music.duck()
			elseif impact == "WallStun" or impact == "Countered" then
				SceneEffects.pulse()
			end
		end
		if current and target == current.Character then
			ScreenEffects.hurt(attacker, impact)
			local soft = impact == "Light" or impact == "Blocked" or impact == "Countered"
			if impact == "Dodged" then
				CameraController.shake(1)
			elseif attackId == "GroundSlam" and not soft then
				-- La secousse de l'impact au sol est déjà partie dans slamEffects.
				CameraController.tremble(5.5, 0.7)
			else
				CameraController.shake(if soft then 2 else 5)
				CameraController.tremble(if soft then 1.4 else 2.8, if soft then 0.25 else 0.4)
			end
		elseif current and attacker == current.Character and impact == "Countered" then
			CameraController.shake(4)
			CameraController.tremble(3, 0.5)
		elseif current and attacker == current.Character and impact ~= "Dodged" then
			Effects.hitMarker()
		end
	elseif kind == "Slam" then
		local ground: Vector3, attacker: Model? = ...
		-- Les effets de notre propre impact sont déjà joués, sans attendre le serveur.
		if not current or attacker ~= current.Character then
			slamEffects(ground, current)
		end
	elseif not current then
		return
	elseif kind == "Knockback" then
		local direction: Vector3, distance: number, duration: number = ...
		MovementController.knockback(direction, distance, duration)
	elseif kind == "Reaction" then
		local animation: string = ...
		current.Animations:play(animation)
		if animation == "WallStun" or animation == "Countered" then
			ScreenEffects.stunned(animation)
		end
		if animation == "KO" and not current.Animations:has("KO") then
			current.Humanoid.PlatformStand = true
		end
	end
end

function CombatController.reset()
	attack = nil
	lastPunch = 0
	pressedAt = nil
	charging = false
	blockSent = false
	blockReadyAt = 0
	buffered = nil
	cooldowns = {}
	dodgeReadyAt = 0
end

function CombatController.start()
	CombatEvent.OnClientEvent:Connect(onEvent)
	RunService.Heartbeat:Connect(update)
end

return CombatController
