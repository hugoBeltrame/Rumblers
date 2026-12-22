--!strict
-- Les décisions du bot, sans rien de Roblox dedans. Le corps du bot est dans src/server/Bot.luau.

local Config = require("./Config")

local settings = Config.Bot

local BotBrain = {}
BotBrain.__index = BotBrain

export type View = {
	Distance: number,
	TargetAttacking: boolean,
	Ready: boolean, -- le bot peut agir (pas étourdi)
	CanBlock: boolean, -- son blocage est rechargé
}

export type Decision = {
	Move: "Approach" | "Hold" | "Retreat",
	Block: boolean,
	Dodge: boolean,
	Attack: string?,
	Slam: boolean, -- sauter puis plonger sur la cible
}

type Fields = {
	_random: () -> number,
	_combo: number, -- prochain coup du combo, 0 = pas de combo en cours
	_nextAttack: number,
	_nextSlam: number,
	_slamUntil: number,
	_blockUntil: number,
	_sawAttack: boolean,
	_reactAt: number?,
}

export type BotBrain = typeof(setmetatable({} :: Fields, BotBrain))

local ATTACK_RANGE = 5.5
local TOO_CLOSE = 2.5
local SLAM_TIME = 0.7 -- plongeon et atterrissage

function BotBrain.new(random: () -> number): BotBrain
	local fields: Fields = {
		_random = random,
		_combo = 0,
		_nextAttack = 0,
		_nextSlam = 0,
		_slamUntil = 0,
		_blockUntil = 0,
		_sawAttack = false,
		_reactAt = nil,
	}
	return setmetatable(fields, BotBrain)
end

local function attackTime(id: string): number
	local attack = Config.Attacks[id]
	return attack.Windup + attack.Active + attack.Recovery
end

function BotBrain.decide(self: BotBrain, now: number, view: View): Decision
	local decision: Decision = {
		Move = if view.Distance > ATTACK_RANGE
			then "Approach"
			elseif view.Distance < TOO_CLOSE then "Retreat"
			else "Hold",
		Block = false,
		Dodge = false,
		Attack = nil,
		Slam = false,
	}
	if not view.Ready then
		self._combo = 0
		self._reactAt = nil
		self._blockUntil = 0
		self._slamUntil = 0
		return decision
	end
	if now < self._slamUntil then
		return decision -- en plein saut, il ne fait rien d'autre
	end

	-- Une seule réaction par coup vu, avec un temps de réaction.
	if view.TargetAttacking and not self._sawAttack and view.Distance < ATTACK_RANGE * 1.8 then
		self._reactAt = now + settings.ReactionTime
	end
	self._sawAttack = view.TargetAttacking
	if self._reactAt and now >= self._reactAt then
		self._reactAt = nil
		local roll = self._random()
		if roll < settings.DodgeChance then
			decision.Dodge = true
			self._combo = 0
			return decision
		elseif view.CanBlock and roll < settings.DodgeChance + settings.BlockChance then
			self._blockUntil = now + settings.BlockTime
			self._combo = 0
		end
	end
	if now < self._blockUntil then
		decision.Block = true
		return decision
	end

	if self._nextSlam == 0 then
		self._nextSlam = now + settings.SlamPause * self._random()
	elseif
		now >= math.max(self._nextSlam, self._nextAttack)
		and view.Distance >= settings.SlamMinDistance
		and view.Distance <= settings.SlamMaxDistance
	then
		decision.Slam = true
		self._combo = 0
		self._nextSlam = now + settings.SlamPause * (0.5 + self._random())
		self._slamUntil = now + settings.SlamJumpTime + SLAM_TIME
		self._nextAttack = self._slamUntil
		return decision
	end

	if view.Distance > ATTACK_RANGE or now < self._nextAttack then
		return decision
	end
	local id: string
	if self._combo > 0 then
		id = `Punch{self._combo}`
	else
		local roll = self._random()
		if roll < settings.FrontKickChance then
			id = "FrontKick"
		else
			id = "Punch1"
			self._combo = 1
		end
	end
	decision.Attack = id
	self._nextAttack = now + attackTime(id)

	local endsCombo = self._combo == 0 or self._combo == 4 or self._random() < 0.15
	if endsCombo then
		self._combo = 0
		self._nextAttack += settings.AttackPause * (0.5 + self._random())
	else
		self._combo += 1
	end
	return decision
end

return BotBrain
