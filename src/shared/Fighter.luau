--!strict
-- L'état d'un combattant côté serveur : ce qu'il a le droit de faire et ce qu'il subit.
-- Rien de Roblox ici, l'heure est donnée en paramètre, donc on peut tout tester à part.

local CombatRules = require("./CombatRules")
local Config = require("./Config")

local Fighter = {}
Fighter.__index = Fighter

export type HitResult = {
	Outcome: "Ignored" | "Dodged" | "Blocked" | "Countered" | "Hit",
	Damage: number,
	Knockback: number,
}

type ActiveAttack = {
	Id: string,
	Seq: number,
	StartedAt: number,
	ChargeAlpha: number,
	Hits: { [any]: boolean },
	HitCount: number,
}

type Fields = {
	knockedOut: boolean,
	blocking: boolean,
	stunnedUntil: number,
	heavyStun: boolean,
	lastHurt: number,
	protectedUntil: number, -- intouchable jusque-là, sauf s'il attaque
	_busyUntil: number,
	_cooldowns: { [string]: number },
	_attack: ActiveAttack?,
	_chargeStart: number?,
	_lastPunch: number,
	_lastPunchEnd: number,
	_dodgeUntil: number,
	_blockUntil: number,
	_blockReadyAt: number,
	_wallStunImmuneUntil: number,
}

export type Fighter = typeof(setmetatable({} :: Fields, Fighter))

function Fighter.new(): Fighter
	local fields: Fields = {
		knockedOut = false,
		blocking = false,
		stunnedUntil = 0,
		heavyStun = false,
		lastHurt = -math.huge,
		protectedUntil = -math.huge,
		_busyUntil = 0,
		_cooldowns = {},
		_attack = nil,
		_chargeStart = nil,
		_lastPunch = 0,
		_lastPunchEnd = -math.huge,
		_dodgeUntil = -math.huge,
		_blockUntil = 0,
		_blockReadyAt = 0,
		_wallStunImmuneUntil = 0,
	}
	return setmetatable(fields, Fighter)
end

function Fighter.isStunned(self: Fighter, now: number): boolean
	return now < self.stunnedUntil
end

-- Toute fin de blocage lance la recharge, même si c'est un coup ou une esquive qui l'arrête.
local function endBlock(self: Fighter, now: number)
	if self.blocking then
		self.blocking = false
		self._blockReadyAt = now + Config.Combat.BlockCooldown
	end
end

function Fighter.isBlocking(self: Fighter, now: number): boolean
	if now >= self._blockUntil then
		endBlock(self, self._blockUntil)
	end
	return self.blocking
end

local function canStart(self: Fighter, now: number): boolean
	return not self.knockedOut
		and not self:isStunned(now)
		and now + Config.Combat.LatencyTolerance >= self._busyUntil
end

-- Un message arrivé un peu tôt à cause du réseau est accepté, mais le temps gagné est
-- reporté sur l'action suivante : on ne peut donc pas frapper plus vite en trichant.
local function reserve(self: Fighter, now: number, key: string, cooldown: number, busy: number): boolean
	local readyAt = math.max(self._busyUntil, self._cooldowns[key] or 0)
	if now + Config.Combat.LatencyTolerance < readyAt then
		return false
	end
	local start = math.max(now, readyAt)
	self._busyUntil = start + busy
	self._cooldowns[key] = start + cooldown
	return true
end

function Fighter.startCharge(self: Fighter, now: number)
	if canStart(self, now) and not self:isBlocking(now) then
		self._chargeStart = now
	end
end

function Fighter.cancelCharge(self: Fighter)
	self._chargeStart = nil
end

function Fighter.isCharging(self: Fighter): boolean
	return self._chargeStart ~= nil
end

function Fighter.tryAttack(self: Fighter, now: number, attackId: string, seq: number): boolean
	local attack = Config.Attacks[attackId]
	if not attack or not canStart(self, now) or self:isBlocking(now) then
		return false
	end

	local punch = CombatRules.punchIndex(attackId)
	if punch and punch ~= 1 then
		local continues = punch == self._lastPunch + 1
			and now - self._lastPunchEnd <= Config.Combat.ComboWindow + Config.Combat.LatencyTolerance
		if not continues then
			return false
		end
	end

	local chargeAlpha = 0
	if attackId == "ChargedPunch" then
		local chargeStart = self._chargeStart
		if not chargeStart then
			return false
		end
		-- Le client n'annonce la charge qu'après avoir tenu le clic pendant PunchHoldThreshold.
		chargeAlpha = CombatRules.chargeAlpha(now - chargeStart + Config.Combat.PunchHoldThreshold)
	end

	if not reserve(self, now, attackId, attack.Cooldown, CombatRules.duration(attack)) then
		return false
	end

	self._chargeStart = nil
	self.protectedUntil = -math.huge
	self._lastPunch = punch or 0
	self._lastPunchEnd = if punch then self._busyUntil else -math.huge
	self._attack = {
		Id = attackId,
		Seq = seq,
		StartedAt = now,
		ChargeAlpha = chargeAlpha,
		Hits = {},
		HitCount = 0,
	}
	return true
end

-- Heure à laquelle le coup en cours arrête d'être dangereux, 0 s'il n'y en a pas.
function Fighter.attackUntil(self: Fighter): number
	local active = self._attack
	if not active then
		return 0
	end
	local attack = Config.Attacks[active.Id]
	return active.StartedAt + attack.Windup + attack.Active
end

-- Vérifie qu'un coup annoncé peut vraiment toucher maintenant, et le compte une seule fois par cible.
function Fighter.claimHit(self: Fighter, now: number, seq: number, target: any): (string?, number)
	local active = self._attack
	if not active or active.Seq ~= seq or active.Hits[target] or self.knockedOut then
		return nil, 0
	end
	if active.Id == "GroundSlam" then
		return nil, 0 -- seul l'atterrissage fait des dégâts
	end
	local attack = Config.Attacks[active.Id]
	local elapsed = now - active.StartedAt
	local tolerance = Config.Combat.LatencyTolerance
	-- Les deux messages voyagent dans le même ordre : seul leur écart peut varier un peu.
	if elapsed < attack.Windup * 0.5 or elapsed > attack.Windup + attack.Active + tolerance then
		return nil, 0
	end
	if active.HitCount >= Config.Combat.MaxTargetsPerAttack then
		return nil, 0
	end
	active.Hits[target] = true
	active.HitCount += 1
	return active.Id, active.ChargeAlpha
end

-- Fin du plongeon : vrai si l'impact au sol compte. Une seule fois par coup.
function Fighter.landSlam(self: Fighter, now: number, seq: number): boolean
	local active = self._attack
	if not active or active.Seq ~= seq or active.Id ~= "GroundSlam" or self.knockedOut then
		return false
	end
	local attack = Config.Attacks.GroundSlam
	local elapsed = now - active.StartedAt
	if
		elapsed < attack.Windup * 0.5
		or elapsed > attack.Windup + attack.Active + Config.Combat.LatencyTolerance
	then
		return false
	end
	self._attack = nil
	-- Le temps réservé était celui du plus long plongeon possible.
	self._busyUntil = now + attack.Recovery
	return true
end

function Fighter.setBlocking(self: Fighter, now: number, blocking: boolean): boolean
	if self:isBlocking(now) == blocking then
		return true
	elseif not blocking then
		endBlock(self, now)
		return true
	elseif not canStart(self, now) or now + Config.Combat.LatencyTolerance < self._blockReadyAt then
		return false
	end
	self.blocking = true
	self._blockUntil = now + Config.Combat.BlockMaxTime
	self._chargeStart = nil
	self._attack = nil
	return true
end

-- L'esquive peut couper la fin d'un coup, une fois que la partie dangereuse est passée.
local function cancelRecovery(self: Fighter, now: number)
	local active = self._attack
	if not active or active.Id == "GroundSlam" or now < (self._cooldowns.Dodge or 0) then
		return
	end
	if now + Config.Combat.LatencyTolerance >= self:attackUntil() then
		self._busyUntil = math.min(self._busyUntil, now)
	end
end

function Fighter.tryDodge(self: Fighter, now: number): boolean
	cancelRecovery(self, now)
	if not canStart(self, now) then
		return false
	end
	if not reserve(self, now, "Dodge", Config.Combat.DodgeCooldown, Config.Movement.DodgeDuration) then
		return false
	end
	endBlock(self, now)
	self._chargeStart = nil
	self._attack = nil
	self._dodgeUntil = now + Config.Combat.DodgeInvulnerability
	return true
end

-- Pour le bot : le blocage est-il rechargé ?
function Fighter.canBlock(self: Fighter, now: number): boolean
	return self:isBlocking(now) or now >= self._blockReadyAt
end

local function stun(self: Fighter, now: number, duration: number, heavy: boolean)
	-- Un petit coup ne raccourcit et n'allège jamais un étourdissement déjà en cours.
	self.heavyStun = heavy or (self.heavyStun and self:isStunned(now))
	self.stunnedUntil = math.max(self.stunnedUntil, now + duration)
	endBlock(self, now)
	self._chargeStart = nil
	if self._attack and self._attack.Id == "GroundSlam" then
		self._busyUntil = now -- plongeon interrompu : le reste de la chute ne compte plus
	end
	self._attack = nil
end

-- `power` réduit la force du coup (1 = entière).
function Fighter.receiveHit(
	self: Fighter,
	now: number,
	attackId: string,
	chargeAlpha: number,
	inFront: boolean,
	power: number?
): HitResult
	if self.knockedOut or now < self.protectedUntil then
		return { Outcome = "Ignored", Damage = 0, Knockback = 0 }
	end
	if now < self._dodgeUntil then
		return { Outcome = "Dodged", Damage = 0, Knockback = 0 }
	end

	local attack = Config.Attacks[attackId]
	local share = power or 1
	local damage = attack.Damage * share
	local knockback = attack.Knockback * share
	if attackId == "ChargedPunch" then
		damage += Config.Combat.ChargeDamageBonus * chargeAlpha
		knockback += Config.Combat.ChargeKnockbackBonus * chargeAlpha
	end
	if self:isBlocking(now) and inFront then
		return {
			Outcome = if Config.Combat.CounteredAttacks[attackId] then "Countered" else "Blocked",
			Damage = 0,
			Knockback = knockback * Config.Combat.BlockKnockbackMultiplier,
		}
	end

	self.lastHurt = now
	stun(self, now, attack.Stun, false)
	return { Outcome = "Hit", Damage = damage, Knockback = knockback }
end

-- Ce combattant a frappé un blocage avec un gros coup.
function Fighter.applyCounter(self: Fighter, now: number)
	stun(self, now, Config.Combat.CounterStun, true)
end

function Fighter.applyWallStun(self: Fighter, now: number): boolean
	if self.knockedOut or now < self._wallStunImmuneUntil then
		return false
	end
	self._wallStunImmuneUntil = now + Config.Combat.WallStunImmunity
	stun(self, now, Config.Combat.WallStunDuration, true)
	return true
end

function Fighter.knockOut(self: Fighter)
	self.knockedOut = true
	self.blocking = false
	self._chargeStart = nil
	self._attack = nil
end

return Fighter
