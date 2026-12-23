-- Les règles de la progression. Elles utilisent Random et Color3 : à coller dans la barre de commandes de Studio.
local Shared = game.ReplicatedStorage.Shared
local Cosmetics = require(Shared.Cosmetics)
local Progress = require(Shared.Progress)

for _, item in Cosmetics.LIST do
	assert(Cosmetics.BY_ID[item.Id] == item, "Id en double : " .. item.Id)
	assert(item.Crate or item.Level, item.Id .. " ne se gagne nulle part")
	if item.Kind == "Gants" then
		for _, side in { "D", "G" } do
			assert(game.ReplicatedStorage.Modeles:FindFirstChild(item.Model .. side), item.Id .. " : modèle absent")
		end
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
print("Progression : tout est bon")
