-- Les règles de la progression. Elles utilisent Random et Color3 : à coller dans la barre de commandes de Studio.
local Shared = game.ReplicatedStorage.Shared
local Cosmetics = require(Shared.Cosmetics)
local Progress = require(Shared.Progress)
local BattlePass = require(Shared.BattlePass)
local Trading = require(Shared.Trading)

local inPass = {}
for _, rewards in { BattlePass.FREE, BattlePass.PREMIUM } do
	for tier, reward in rewards do
		assert(tier >= 1 and tier <= BattlePass.TIERS and (reward.Coins or reward.Item), "palier " .. tier)
		if reward.Item then
			assert(Cosmetics.BY_ID[reward.Item].Pass and not inPass[reward.Item], reward.Item)
			inPass[reward.Item] = true
		end
	end
end

for _, item in Cosmetics.LIST do
	assert(Cosmetics.BY_ID[item.Id] == item, "Id en double : " .. item.Id)
	assert(item.Crate or item.Level or item.Beta or inPass[item.Id], item.Id .. " ne se gagne nulle part")
	if item.Kind == "Gants" then
		for _, side in { "D", "G" } do
			assert(game.ReplicatedStorage.Modeles:FindFirstChild(item.Model .. side), item.Id .. " : modèle absent")
		end
	end
	if item.Kind ~= "Gants" then
		assert(item.Model and game.ReplicatedStorage.Modeles:FindFirstChild(item.Model), item.Id .. " : modèle absent")
	end
	for _, paint in item.Paint or {} do
		assert(not paint[2] or Enum.Material[paint[2]], item.Id)
	end
end

local random = Random.new(1)
for _, crate in Cosmetics.CRATES do
	local total, count = 0, {}
	for _, odds in crate.Odds do
		total += odds
	end
	assert(math.abs(total - 100) < 1e-6, crate.Id .. " : les chances ne font pas 100")
	for _ = 1, 20000 do
		local item = Progress.roll(crate.Id, random:NextNumber(), random:NextNumber())
		assert(item.Crate == crate.Id)
		count[item.Rarity] = (count[item.Rarity] or 0) + 1
	end
	for rarity, odds in crate.Odds do
		assert(math.abs((count[rarity] or 0) / 200 - odds) < 1.5, crate.Id .. " " .. rarity)
	end
end

local before = ""
for day = 20000, 20400 do
	local shop = Progress.dailyShop(day)
	local seen = {}
	for _, id in shop do
		assert(not seen[id] and Cosmetics.BY_ID[id].Crate ~= "Premium", id)
		seen[id] = true
	end
	local text = table.concat(shop, " ")
	assert(#shop == Progress.SHOP_SIZE and text ~= before, "boutique du jour " .. day)
	before = text
end

local profile = Progress.new()
assert(Progress.refreshQuests(profile, 1, 20000) and #profile.Quests == 3)
assert(not Progress.refreshQuests(profile, 1, 20000))
assert(#Progress.addXp(profile, Progress.xpNeeded(1)) == 1 and profile.Level == 2)
assert(profile.Coins == Progress.START_COINS + Progress.levelCoins(2))

local item = Cosmetics.LIST[1]
local fresh = Progress.new()
assert(Progress.receive(fresh, item) == 0 and Progress.receive(fresh, item) == Cosmetics.RARITIES[item.Rarity].Refund)

local clean = Progress.sanitize({ Coins = 0 / 0, Level = -4, Owned = "x", Equipped = { Gants = item.Id } })
assert(clean.Coins == Progress.START_COINS and clean.Level == 1 and not clean.Equipped.Gants)

-- Le passe de combat
local pass = Progress.new()
assert(not Progress.claimPass(pass, "F1"))
assert(#Progress.addPassXp(pass, BattlePass.TIER_XP * 5) == 5)
assert(Progress.claimPass(pass, "F1") and not Progress.claimPass(pass, "F1"), "une seule fois")
assert(pass.Coins == Progress.START_COINS + 100)
assert(Progress.claimPass(pass, "F5") and pass.Owned.titre_griffu == 1)
assert(not Progress.claimPass(pass, "F2") and not Progress.claimPass(pass, "P1") and not Progress.claimPass(pass, "F7"))
for _, key in { "", "F", "F0", "F01", "P31", "X1", "F-1", 5, {}, 0 / 0 } do
	assert(not pcall(Progress.claimPass, pass, key) or not Progress.claimPass(pass, key), tostring(key))
end
pass.PassPremium = true
assert(Progress.claimPass(pass, "P1") and pass.Owned.passe_ecuyer == 1 and not Progress.claimPass(pass, "P9"))
Progress.addPassXp(pass, 1e6)
assert(BattlePass.tierOf(pass.PassXp) == BattlePass.TIERS)
local kept = Progress.sanitize(table.clone(pass))
assert(kept.PassPremium and kept.PassXp == pass.PassXp and kept.PassClaimed.P1)
local old = table.clone(pass) :: any
old.PassSeason = 0
local newSeason = Progress.sanitize(old)
assert(not newSeason.PassPremium and newSeason.PassXp == 0 and next(newSeason.PassClaimed) == nil)
assert(newSeason.Owned.passe_ecuyer == 1, "les objets gagnés restent")

-- Les échanges
local one, two = Progress.new(), Progress.new()
one.Owned = { laiton_acier = 2, fin_pouf = 1, passe_roi = 1 }
one.Equipped = { Finisher = "fin_pouf" }
two.Owned = { eff_or = 1, titre_dieu = 1 }
assert(not Trading.swap(one, two, {}, {}) and not Trading.swap(one, two, { "passe_roi" }, {}), "objet du passe")
assert(not Trading.swap(one, two, { "eff_or" }, {}) and not Trading.swap(one, two, { "fin_pouf", "fin_pouf" }, {}), "pas à lui, ou en double")
assert(not Trading.swap(one, two, { "fin_pouf" }, { "inconnu" }) and one.Owned.fin_pouf == 1, "rien ne bouge si un côté est faux")
assert(Trading.swap(one, two, { "laiton_acier", "fin_pouf" }, { "titre_dieu" }))
assert(one.Owned.laiton_acier == 1 and not one.Owned.fin_pouf and not one.Equipped.Finisher and one.Owned.titre_dieu == 1)
assert(two.Owned.laiton_acier == 1 and two.Owned.fin_pouf == 1 and not two.Owned.titre_dieu and two.Owned.eff_or == 1)
assert(not Trading.swap(one, two, { "laiton_acier" }, {}), "il l'a déjà")

-- Les codes : une seule fois, et un objet déjà possédé devient des pièces.
do
	local profile = Progress.new()
	local reward = { Items = { "beta_gants", "titre_beta", "eff_beta", "fin_beta" }, Coins = 10, Text = "" }
	assert(Progress.redeem(profile, "BETA", reward) == 10 and profile.Coins == Progress.START_COINS + 10)
	for _, id in reward.Items do
		assert(profile.Owned[id] == 1, id)
	end
	assert(Progress.redeem(profile, "BETA", reward) == nil and profile.Coins == Progress.START_COINS + 10)
	assert(Progress.sanitize(profile).Codes.BETA and Progress.sanitize({ RankedWins = 3, RankedLosses = 4 }).Matches == 7)
end

-- La caisse du groupe : une seule fois, et la sauvegarde s'en souvient.
assert(Progress.new().GroupGift == false and Progress.sanitize({}).GroupGift == false)
assert(Progress.sanitize({ GroupGift = true }).GroupGift == true)
assert(Progress.sanitize({ GroupGift = "x" }).GroupGift == false)
print("Progression : tout est bon")
