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

test("le frontkick a un temps de recharge", function()
	local f = Fighter.new()
	assert(f:tryAttack(10, "FrontKick", 1))
	assert(not f:tryAttack(11.5, "FrontKick", 2))
	assert(f:tryAttack(12.5, "FrontKick", 3))
	assert(not f:tryAttack(20, "KickLeft", 4), "les anciens kicks n'existent plus")
end)

test("impact au sol : plus on est près, plus ça fait mal", function()
	local radius = Config.Attacks.GroundSlam.Range
	near(CombatRules.slamPower(0), 1)
	near(CombatRules.slamPower(radius), Config.Slam.EdgePower)
	near(CombatRules.slamPower(radius + 0.1), 0)
	local last = math.huge
	for distance = 0, radius do
		local power = CombatRules.slamPower(distance)
		assert(power <= last)
		last = power
	end
	local full = Fighter.new():receiveHit(10, "GroundSlam", 0, true, 1)
	local half = Fighter.new():receiveHit(10, "GroundSlam", 0, true, 0.5)
	near(half.Damage, full.Damage / 2)
	near(half.Knockback, full.Knockback / 2)
end)

test("impact au sol : compte une fois, après un vrai plongeon", function()
	local f = Fighter.new()
	assert(not f:landSlam(10, 1), "sans plonger")
	assert(f:tryAttack(10, "GroundSlam", 1))
	assert(f:claimHit(10.3, 1, "a") == nil, "ne touche pas pendant la chute")
	assert(not f:landSlam(10.01, 1), "trop tôt")
	assert(not f:landSlam(10.3, 2), "mauvais numéro")
	assert(f:landSlam(10.3, 1) and not f:landSlam(10.31, 1))
	-- Après l'atterrissage, on peut vite refaire autre chose.
	assert(f:tryAttack(10.3 + Config.Attacks.GroundSlam.Recovery, "Punch1", 3))
	assert(not f:tryAttack(12, "GroundSlam", 4), "en recharge")
end)

test("impact au sol : un coup reçu en l'air annule le plongeon", function()
	local f = Fighter.new()
	f:tryAttack(10, "GroundSlam", 1)
	f:receiveHit(10.2, "Punch1", 0, true)
	assert(not f:landSlam(10.3, 1))
	assert(f:tryAttack(10.2 + Config.Attacks.Punch1.Stun, "Punch1", 2), "bloqué trop longtemps")
end)

test("l'esquive coupe la fin d'un coup, pas le coup lui-même", function()
	local f = Fighter.new()
	f:tryAttack(10, "FrontKick", 1)
	local hitEnd = 10 + Config.Attacks.FrontKick.Windup + Config.Attacks.FrontKick.Active
	assert(f:tryDodge(hitEnd + 0.01))
	assert(not f:tryDodge(hitEnd + 0.4), "l'esquive garde sa recharge")
end)

test("rythme : un combo complet va vite et ne met pas K.O. tout seul", function()
	local time, damage = 0, 0
	for i = 1, CombatRules.ComboLength do
		local attack = Config.Attacks[`Punch{i}`]
		time += CombatRules.duration(attack)
		damage += attack.Damage
	end
	assert(time < 1.5 and damage < Config.Combat.MaxHealth * 0.6, `{time} s, {damage}`)
end)

test("les poings ne ralentissent pas", function()
	for id, attack in Config.Attacks do
		if string.find(id, "Punch") then
			assert(attack.MoveMultiplier == 1, id)
		end
	end
end)

test("le bot saute et plonge à moyenne distance", function()
	local brain, slams = BotBrain.new(math.random), 0
	for i = 1, 20 * 60 do
		local decision = brain:decide(i * 0.05, { Distance = 10, TargetAttacking = false, Ready = true, CanBlock = true })
		slams += if decision.Slam then 1 else 0
	end
	assert(slams >= 4 and slams <= 18, `{slams}`)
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
	local base = Config.Attacks.ChargedPunch.Damage
	near(Fighter.new():receiveHit(10, "ChargedPunch", 1, true).Damage, base + Config.Combat.ChargeDamageBonus)
	near(Fighter.new():receiveHit(10, "ChargedPunch", 0, true).Damage, base)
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

test("le blocage arrête tout, puis se recharge", function()
	local f = Fighter.new()
	local max, cooldown = Config.Combat.BlockMaxTime, Config.Combat.BlockCooldown
	f:setBlocking(10, true)
	near(f:receiveHit(10.1, "Punch4", 0, true).Damage, 0)
	f:setBlocking(10.5, true) -- redemander ne prolonge pas
	assert(f:isBlocking(10 + max - 0.01) and not f:isBlocking(10 + max))
	assert(f:receiveHit(10 + max, "Punch1", 0, true).Outcome == "Hit")
	assert(not f:setBlocking(10 + max + cooldown - 0.5, true) and f:setBlocking(10 + max + cooldown, true))
	-- Le relâcher plus tôt lance aussi la recharge
	f:setBlocking(20, false)
	f:setBlocking(30, true)
	f:setBlocking(30.5, false)
	assert(not f:setBlocking(32, true) and f:setBlocking(30.5 + cooldown, true))
end)

test("un gros coup sur un blocage étourdit celui qui le donne", function()
	for _, id in { "ChargedPunch", "FrontKick", "GroundSlam" } do
		local blocker, attacker = Fighter.new(), Fighter.new()
		blocker:setBlocking(10, true)
		local result = blocker:receiveHit(10.1, id, 1, true)
		assert(result.Outcome == "Countered" and result.Damage == 0 and not blocker:isStunned(10.1), id)
		attacker:applyCounter(10.1)
		assert(attacker:isStunned(11) and attacker.heavyStun and not attacker:tryAttack(11, "Punch1", 1))
	end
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
	local far = brain:decide(0, { Distance = 30, TargetAttacking = false, Ready = true, CanBlock = true })
	assert(far.Move == "Approach" and not far.Attack)

	local tried, accepted, blocks, dodges = 0, 0, 0, 0
	for i = 1, 20 * 120 do
		local now = 10 + i * 0.05
		local decision = brain:decide(now, { Distance = 4, TargetAttacking = i % 40 < 5, Ready = true, CanBlock = true })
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
	assert(not brain:decide(500, { Distance = 4, TargetAttacking = false, Ready = false, CanBlock = true }).Attack)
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

test("s'il manque du monde, les vrais joueurs sont réunis et les bots complètent", function()
	-- Un groupe par texte, chef en premier. « ab12 » : a sur la plateforme 1, b sur la 2.
	local function show(texts: { string }, size: number): string
		local groups: { MatchRules.Group<string> } = {}
		for _, text in texts do
			local members, places = {}, {}
			for letter, place in string.gmatch(text, "(%a)(%d?)") do
				table.insert(members, letter)
				places[letter] = tonumber(place) :: any
			end
			places[members[1]] = places[members[1]] or 1
			table.insert(groups, { Members = members, Places = places })
		end
		local teams, used = MatchRules.gather(groups, size)
		return table.concat(teams[1]) .. "/" .. table.concat(teams[2]) .. " " .. used
	end
	assert(show({}, 2) == "/ 0")
	assert(show({ "a" }, 1) == "a/ 1") -- seul : contre un bot
	assert(show({ "a1", "b1" }, 1) == "a/b 2") -- deux inconnus sur la même plateforme : un vrai duel
	assert(show({ "a1", "b2" }, 2) == "ab/ 2") -- face à face mais seuls : ensemble contre les bots
	assert(show({ "a", "b", "c", "d" }, 4) == "abcd/ 4")
	assert(show({ "a", "bc", "d" }, 2) == "bc/ad 3") -- un groupe n'est jamais coupé
	assert(show({ "ab", "cd", "ef" }, 3) == "ab/cd 2")
	assert(show({ "a1b2c1" }, 2) == "ac/b 1") -- trop grand pour une équipe, mais déjà partagé
	assert(show({ "a1b1c1" }, 2) == "/ 0")
	assert(show({ "a", "b", "c", "d", "e" }, 2) == "ac/bd 4") -- les premiers arrivés d'abord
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
	same.Keys.Kick = "Q" -- déjà prise par l'esquive
	assert(clean(same).Keys.Kick == "E")
	for _, action in PlayerSettings.Actions do
		assert(PlayerSettings.isAllowed(action.Key), action.Name)
	end
end)

test("réglages : changer une touche, échange si elle est prise", function()
	local keys = PlayerSettings.default().Keys
	assert(PlayerSettings.rebind(keys, "Kick", "R") and keys.Kick == "R")
	assert(PlayerSettings.rebind(keys, "Kick", "Q") and keys.Kick == "Q" and keys.Esquive == "R")
	assert(PlayerSettings.rebind(keys, "Kick", "Q") and keys.Kick == "Q")
	assert(not PlayerSettings.rebind(keys, "Kick", "W") and not PlayerSettings.rebind(keys, "Rien", "R"))
	assert(PlayerSettings.sanitize({ Keys = keys }).Keys.Esquive == "R")
end)

print(`{passed} tests réussis, {failed} ratés`)
if failed > 0 then
	error("des tests ont échoué")
end
