--!strict
-- Lancer avec : luau tests/run.luau
local BotBrain = require("../src/shared/BotBrain")
local CombatRules = require("../src/shared/CombatRules")
local Config = require("../src/shared/Config")
local Fighter = require("../src/shared/Fighter")
local MatchRules = require("../src/shared/MatchRules")
local Parties = require("../src/shared/Parties")
local PlayerSettings = require("../src/shared/PlayerSettings")

local passed, failed = 0, 0
local function test(name: string, run: () -> ())
	local ok, message = pcall(run)
	if ok then
		passed += 1
	else
		failed += 1
		print(`ÉCHEC  {name}\n       {message}`)
	end
end
local function near(a: number, b: number)
	assert(math.abs(a - b) < 1e-3, `{a} au lieu de {b}`)
end

test("le combo fait 1-2-3-4 puis recommence", function()
	local last, sequence = 0, {}
	for i = 1, 5 do
		last = CombatRules.nextPunch(last, 0, 0.1)
		table.insert(sequence, last)
	end
	assert(table.concat(sequence, "") == "12341")
	assert(CombatRules.nextPunch(2, 0, 5) == 1)
end)

test("un coup peut toujours être suivi d'une réponse (pas de blocage infini)", function()
	for id, attack in Config.Attacks do
		assert(attack.Stun < math.max(CombatRules.duration(attack), attack.Cooldown), id)
	end
end)

test("le stun couvre tout le recul quand le coup repousse loin", function()
	for id, attack in Config.Attacks do
		if attack.Knockback >= 3 then
			assert(attack.Stun >= Config.Combat.KnockbackDuration, id)
		end
	end
end)

test("la courbe de recul parcourt bien la distance demandée", function()
	local step, travelled = 1e-4, 0
	local reachedAt: number? = nil
	for i = 0, 2999 do
		travelled += CombatRules.knockbackSpeed(9, 0.3, i * step) * step
		if not reachedAt and travelled >= 4 then
			reachedAt = i * step
		end
	end
	assert(math.abs(travelled - 9) < 0.01)
	assert(math.abs((reachedAt :: number) - CombatRules.timeToReach(4, 9, 0.3)) < 1e-3)
end)

test("combo complet accepté, coup hors combo refusé", function()
	local f = Fighter.new()
	assert(not f:tryAttack(10, "Punch3", 1))
	local now = 10
	for i = 1, 4 do
		assert(f:tryAttack(now, `Punch{i}`, i), `Punch{i}`)
		now += CombatRules.duration(Config.Attacks[`Punch{i}`])
	end
	assert(not f:tryAttack(now, "Inconnu", 9))
end)

test("tricher sur la vitesse ne donne pas plus de coups", function()
	local f, hits = Fighter.new(), 0
	for i = 0, 999 do
		if f:tryAttack(10 + i * 0.01, "Punch1", i) then
			hits += 1
		end
	end
	assert(hits <= 10 / CombatRules.duration(Config.Attacks.Punch1) + 2, `{hits} coups`)
end)

test("les kicks gauche et droit partagent leur recharge", function()
	local f = Fighter.new()
	assert(f:tryAttack(10, "KickLeft", 1))
	assert(not f:tryAttack(10.2, "KickRight", 2))
	assert(f:tryAttack(10.6, "KickRight", 3))
end)

test("un coup ne touche une cible qu'une fois, et au bon moment", function()
	local f = Fighter.new()
	f:tryAttack(10, "FrontKick", 7)
	assert(f:claimHit(10, 7, "a") == nil)
	assert(f:claimHit(10.2, 6, "a") == nil)
	assert(f:claimHit(10.2, 7, "a") == "FrontKick")
	assert(f:claimHit(10.2, 7, "a") == nil)
	assert(f:claimHit(12, 7, "b") == nil)
end)

test("coup chargé : dégâts selon la charge mesurée par le serveur", function()
	local f = Fighter.new()
	assert(not f:tryAttack(10, "ChargedPunch", 1))
	f:startCharge(10)
	assert(f:tryAttack(11, "ChargedPunch", 2))
	local id, alpha = f:claimHit(11.1, 2, "a")
	assert(id == "ChargedPunch")
	near(alpha, 1)
	near(Fighter.new():receiveHit(10, "ChargedPunch", 1, true).Damage, 32)
	near(Fighter.new():receiveHit(10, "ChargedPunch", 0, true).Damage, 12)
end)

test("le blocage protège devant, pas derrière", function()
	local f = Fighter.new()
	assert(f:setBlocking(10, true))
	assert(f:receiveHit(10.1, "Punch1", 0, true).Outcome == "Blocked")
	assert(not f:isStunned(10.1))
	assert(f:receiveHit(10.2, "Punch1", 0, false).Outcome == "Hit")
	assert(not f.blocking)
	assert(CombatRules.isInFront(1) and not CombatRules.isInFront(0))
end)

test("la garde se brise puis revient", function()
	local f = Fighter.new()
	f:setBlocking(10, true)
	assert(f:receiveHit(10, "ChargedPunch", 0, true).Outcome == "Blocked")
	assert(f:receiveHit(10.1, "ChargedPunch", 0, true).Outcome == "Blocked")
	assert(f:receiveHit(10.2, "ChargedPunch", 0, true).Outcome == "GuardBreak")
	assert(f:isStunned(11) and f.heavyStun)
	assert(not f:setBlocking(11, true))
	near(f:guardAt(10.2 + Config.Combat.GuardRegenDelay), 0)
	near(f:guardAt(10.2 + Config.Combat.GuardRegenDelay + 2), 50)
end)

test("l'esquive rend intouchable un court instant, avec recharge", function()
	local f = Fighter.new()
	assert(f:tryDodge(10))
	assert(f:receiveHit(10.1, "Punch1", 0, true).Outcome == "Dodged")
	assert(not f:tryDodge(10.5))
	assert(f:receiveHit(10.4, "Punch1", 0, true).Outcome == "Hit")
	assert(not f:tryDodge(10.5))
end)

test("étourdi : aucune action, et pas de stun de mur en boucle", function()
	local f = Fighter.new()
	f:tryAttack(10, "Punch1", 1)
	assert(f:applyWallStun(10.05))
	assert(f:claimHit(10.1, 1, "a") == nil)
	assert(not f:tryAttack(11, "Punch1", 2) and not f:tryDodge(11))
	assert(not f:applyWallStun(12))
	assert(f:tryAttack(11.6, "Punch1", 3))
	assert(f:applyWallStun(14.1))
end)

test("K.O. : plus aucune action", function()
	local f = Fighter.new()
	f:knockOut()
	assert(not f:tryAttack(10, "Punch1", 1) and not f:setBlocking(10, true))
	assert(f:receiveHit(10, "Punch1", 0, true).Outcome == "Ignored")
	assert(not f:applyWallStun(10))
end)

test("fin de manche : K.O., temps écoulé et égalités", function()
	local function side(alive: number, health: number)
		return { Alive = alive, Health = health }
	end
	assert(MatchRules.roundResult(side(1, 50), side(1, 80), false) == nil)
	assert(MatchRules.roundResult(side(1, 5), side(0, 0), false) == 1)
	assert(MatchRules.roundResult(side(0, 0), side(2, 5), false) == 2)
	assert(MatchRules.roundResult(side(0, 0), side(0, 0), false) == 0)
	assert(MatchRules.roundResult(side(1, 50), side(1, 80), true) == 2)
	assert(MatchRules.roundResult(side(2, 20), side(1, 80), true) == 1)
	assert(MatchRules.roundResult(side(1, 50), side(1, 50), true) == 0)
end)

test("fin de duel : score atteint ou trop d'égalités", function()
	local goal, max = Config.Match.RoundsToWin, Config.Match.MaxRounds
	assert(MatchRules.matchResult({ goal - 1, goal - 1 }, 8) == nil)
	assert(MatchRules.matchResult({ 1, goal }, 6) == 2)
	assert(MatchRules.matchResult({ 2, 1 }, max) == 1)
	assert(MatchRules.matchResult({ 0, 0 }, max) == 0)
end)

test("le bot approche, ses combos sont acceptés par les règles, et il se défend", function()
	local seed = 1
	local function random(): number
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
	local brain, fighter = BotBrain.new(random), Fighter.new()
	local far = brain:decide(0, { Distance = 30, TargetAttacking = false, Ready = true })
	assert(far.Move == "Approach" and not far.Attack)

	local tried, accepted, blocks, dodges = 0, 0, 0, 0
	for i = 1, 20 * 120 do
		local now = 10 + i * 0.05
		local decision = brain:decide(now, { Distance = 4, TargetAttacking = i % 40 < 5, Ready = true })
		fighter:setBlocking(now, decision.Block)
		if decision.Dodge then
			dodges += 1
			fighter:tryDodge(now)
		elseif decision.Attack then
			tried += 1
			if fighter:tryAttack(now, decision.Attack, i) then
				accepted += 1
			end
		end
		blocks += if decision.Block then 1 else 0
	end
	assert(tried > 60 and blocks > 0 and dodges > 0, `{tried} {blocks} {dodges}`)
	-- Seuls les kicks encore en recharge peuvent être refusés.
	assert(accepted / tried > 0.8, `{accepted}/{tried}`)
	assert(not brain:decide(500, { Distance = 4, TargetAttacking = false, Ready = false }).Attack)
end)

test("groupe : inviter, accepter, quitter, changer de chef", function()
	local p = Parties.new()
	assert(p:invite(0, 1, 2) and not p:invite(1, 1, 2), "pas de spam")
	assert(not p:accept(5, 3, 1), "accepter sans invitation")
	assert(p:accept(5, 2, 1) and not p:accept(5, 2, 1))
	assert(table.concat(p:members(2), ",") == "1,2")
	assert(not p:invite(6, 2, 3), "seul le chef invite")
	assert(p:invite(6, 1, 3) and p:accept(7, 3, 1))
	assert(not p:kick(2, 3) and not p:kick(1, 1))
	p:leave(1)
	assert(p:isLeader(2) and table.concat(p:members(3), ",") == "2,3")
	assert(p:kick(2, 3) and #p:members(2) == 1 and #p:members(3) == 1)
end)

test("groupe : invitations expirées, groupe plein, changement de groupe", function()
	local p = Parties.new()
	p:invite(0, 1, 2)
	assert(not p:accept(Config.Party.InviteTime, 2, 1))
	for id = 2, Config.Party.MaxSize + 1 do
		p:invite(100, 1, id)
	end
	for id = 2, Config.Party.MaxSize do
		assert(p:accept(101, id, 1))
	end
	assert(not p:accept(101, Config.Party.MaxSize + 1, 1), "groupe plein")
	p:invite(102, 50, 2)
	assert(p:accept(103, 2, 50) and #p:members(1) == Config.Party.MaxSize - 1)
	assert(table.concat(p:members(2), ",") == "50,2")
	-- Un chef qui rejoint un autre groupe laisse le sien au suivant, et ses invitations tombent.
	p:invite(104, 1, 60)
	p:invite(104, 50, 1)
	assert(p:accept(105, 1, 50) and p:isLeader(3) and not p:accept(105, 60, 1))
	p:forget(50)
	assert(p:isLeader(2) and #p:members(2) == 2)
end)

test("équipes : chacun va sur sa plateforme, un groupe suit son chef", function()
	-- "ab1" : le groupe a, b dont le chef est sur la plateforme 1. "a1b2" : chacun sur la sienne.
	local function show(texts: { string }, size: number): string
		local groups = {}
		for _, text in texts do
			local group = { Members = {} :: { string }, Places = {} :: { [string]: number } }
			for name, place in text:gmatch("(%a)(%d?)") do
				table.insert(group.Members, name)
				group.Places[name] = tonumber(place) :: any
			end
			table.insert(groups, group)
		end
		local teams, used, tooBig = MatchRules.fillTeams(groups, size)
		local names = table.concat(teams[1]) .. "/" .. table.concat(teams[2]) .. " " .. used
		return names .. (if next(tooBig) then " trop grand" else "")
	end
	assert(show({}, 1) == "/ 0")
	assert(show({ "a1", "b1", "c2" }, 1) == "a/c 2")
	assert(show({ "a1b", "c2" }, 1) == "/c 1 trop grand")
	assert(show({ "a1b2" }, 1) == "a/b 1")
	assert(show({ "a1b", "c2d" }, 2) == "ab/cd 2")
	assert(show({ "a1", "b1c", "d2", "e1" }, 2) == "ae/d 3")
	assert(show({ "a1bc2d2" }, 2) == "ab/cd 1")
	assert(show({ "a2bcd", "e1", "f1", "g1", "h1" }, 4) == "efgh/abcd 5")
end)

test("protégé en arrivant, jusqu'à sa première attaque", function()
	local f = Fighter.new()
	f.protectedUntil = 12
	assert(f:receiveHit(11, "Punch1", 0, true).Outcome == "Ignored" and not f:isStunned(11))
	assert(f:receiveHit(12, "Punch1", 0, true).Outcome == "Hit")
	f = Fighter.new()
	f.protectedUntil = 12
	assert(f:tryAttack(10, "Punch1", 1))
	assert(f:receiveHit(10.5, "Punch1", 0, true).Outcome == "Hit")
end)

test("réglages : valeurs abîmées corrigées", function()
	local ranges = PlayerSettings.Ranges
	local clean = PlayerSettings.sanitize
	assert(clean(nil).FieldOfView == 80 and clean("x").Sensitivity == 1)
	assert(
		clean({ FieldOfView = 9999 }).FieldOfView == 100 and clean({ FieldOfView = 0 / 0 }).FieldOfView == 80
	)
	assert(clean({ Sensitivity = -math.huge }).Sensitivity == 0.1 and clean({ Volume = "10" }).Volume == 100)
	near(PlayerSettings.clamp(ranges[1], 1.1 + 0.1), 1.2)
	assert(clean({ Keys = { Kick = "Escape" } }).Keys.Kick == "E")
	local same = PlayerSettings.default()
	same.Keys.Kick = "F" -- déjà prise par le frontkick
	assert(clean(same).Keys.Kick == "E")
	for _, action in PlayerSettings.Actions do
		assert(PlayerSettings.isAllowed(action.Key), action.Name)
	end
end)

test("réglages : changer une touche, échange si elle est prise", function()
	local keys = PlayerSettings.default().Keys
	assert(PlayerSettings.rebind(keys, "Kick", "R") and keys.Kick == "R")
	assert(PlayerSettings.rebind(keys, "Kick", "F") and keys.Kick == "F" and keys.Frontkick == "R")
	assert(PlayerSettings.rebind(keys, "Kick", "F") and keys.Kick == "F")
	assert(not PlayerSettings.rebind(keys, "Kick", "W") and not PlayerSettings.rebind(keys, "Rien", "R"))
	assert(PlayerSettings.sanitize({ Keys = keys }).Keys.Frontkick == "R")
end)

print(`{passed} tests réussis, {failed} ratés`)
if failed > 0 then
	error("des tests ont échoué")
end
