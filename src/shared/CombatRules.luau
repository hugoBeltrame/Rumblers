--!strict
-- Petits calculs du combat, sans rien de Roblox dedans pour pouvoir les tester à part.

local Config = require("./Config")

local CombatRules = {}

CombatRules.ComboLength = 4

function CombatRules.punchIndex(attackId: string): number?
	return tonumber(string.match(attackId, "^Punch(%d)$"))
end

-- Le prochain coup de poing du combo.
function CombatRules.nextPunch(lastIndex: number, lastEnd: number, now: number): number
	if lastIndex >= CombatRules.ComboLength or now - lastEnd > Config.Combat.ComboWindow then
		return 1
	end
	return lastIndex + 1
end

function CombatRules.duration(attack: Config.Attack): number
	return attack.Windup + attack.Active + attack.Recovery
end

-- 0 = à peine chargé, 1 = charge maximum
function CombatRules.chargeAlpha(heldTime: number): number
	local threshold = Config.Combat.PunchHoldThreshold
	return math.clamp((heldTime - threshold) / (Config.Combat.MaxChargeTime - threshold), 0, 1)
end

-- Le recul part vite puis freine jusqu'à zéro.
function CombatRules.knockbackSpeed(distance: number, duration: number, elapsed: number): number
	return 2 * distance / duration * math.clamp(1 - elapsed / duration, 0, 1)
end

-- Temps nécessaire pour parcourir `reached` studs pendant un recul de `distance` studs.
function CombatRules.timeToReach(reached: number, distance: number, duration: number): number
	return duration * (1 - math.sqrt(1 - math.clamp(reached / distance, 0, 1)))
end

-- Force d'un impact au sol selon la distance : 1 au centre, EdgePower au bord, 0 en dehors.
function CombatRules.slamPower(distance: number): number
	local slam = Config.Slam
	local radius = Config.Attacks.GroundSlam.Range
	if distance > radius then
		return 0
	end
	local alpha = math.clamp((distance - slam.FullPowerRadius) / (radius - slam.FullPowerRadius), 0, 1)
	return 1 + (slam.EdgePower - 1) * alpha
end

-- facingDot : produit scalaire entre le regard du défenseur et la direction vers l'attaquant.
function CombatRules.isInFront(facingDot: number): boolean
	return facingDot >= math.cos(math.rad(Config.Combat.BlockAngle))
end

return CombatRules
