--!strict
-- Lancer avec : luau tests/run.luau
local CombatRules = require("../src/shared/CombatRules")
local Config = require("../src/shared/Config")
local Fighter = require("../src/shared/Fighter")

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

print(`{passed} tests réussis, {failed} ratés`)
if failed > 0 then
	error("des tests ont échoué")
end
