--!strict
-- stylua: ignore start
-- LE PASSE DE COMBAT : ses paliers et ses récompenses.
-- Nouvelle saison : changer SEASON, NAME et les récompenses. Tous les joueurs repartent alors du palier 0, sans le passe
-- payant ; les objets déjà récupérés restent à eux, mais ce qui n'a pas été récupéré est perdu.

export type Reward = { Coins: number?, Item: string? }

local BattlePass = {}

BattlePass.SEASON = 1
BattlePass.NAME = "SAISON 1 : LE ROI ET LE FAUVE"
BattlePass.TIERS = 30
BattlePass.TIER_XP = 300 -- l'XP du passe est la même que l'XP de niveau : une victoire en donne 100, plus 10 par K.O.
BattlePass.ALREADY_PAID = 1500 -- pièces données si un joueur réussit à acheter le passe deux fois

-- Palier -> récompense. Les paliers absents ne donnent rien aux joueurs gratuits.
BattlePass.FREE = {
	[1] = { Coins = 100 },
	[3] = { Coins = 100 },
	[5] = { Item = "titre_griffu" },
	[7] = { Coins = 150 },
	[10] = { Item = "passe_fauve_gris" },
	[12] = { Coins = 150 },
	[15] = { Item = "eff_instinct" },
	[18] = { Coins = 200 },
	[20] = { Item = "fin_confettis" },
	[22] = { Coins = 200 },
	[25] = { Coins = 300 },
	[28] = { Coins = 300 },
	[30] = { Item = "passe_fauve_neon" },
} :: { [number]: Reward }

-- Partie payante : les paliers absents donnent des pièces.
BattlePass.PREMIUM = {
	[1] = { Item = "passe_ecuyer" },
	[5] = { Item = "eff_sangbleu" },
	[9] = { Item = "titre_couronne" },
	[13] = { Item = "fin_griffes" },
	[17] = { Item = "passe_fauve_or" },
	[20] = { Item = "eff_rubis" },
	[23] = { Item = "fin_couronne" },
	[27] = { Item = "titre_roi" },
	[30] = { Item = "passe_roi" },
} :: { [number]: Reward }
for tier = 1, BattlePass.TIERS do
	BattlePass.PREMIUM[tier] = BattlePass.PREMIUM[tier] or { Coins = if tier % 5 == 0 then 250 else 100 }
end
-- stylua: ignore end

function BattlePass.tierOf(xp: number): number
	return math.min(BattlePass.TIERS, xp // BattlePass.TIER_XP)
end

-- « F5 » : palier 5 gratuit, « P5 » : palier 5 payant.
function BattlePass.reward(key: string): (Reward?, number, boolean)
	local side, digits = string.match(key, "^([FP])([1-9]%d?)$")
	local tier = tonumber(digits) or 0
	local premium = side == "P"
	return (if premium then BattlePass.PREMIUM else BattlePass.FREE)[tier], tier, premium
end

return BattlePass
