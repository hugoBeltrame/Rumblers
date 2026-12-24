--!strict
-- Les règles de la progression : niveaux, pièces, quêtes du jour, boutique du jour et tirage des caisses.
-- Aucun accès à Roblox ici : tout se teste sans lancer le jeu.

local BattlePass = require(script.Parent.BattlePass)
local Cosmetics = require(script.Parent.Cosmetics)

export type Quest = { Id: string, Progress: number, Claimed: boolean }
export type Profile = {
	Coins: number,
	Level: number,
	Xp: number, -- depuis le dernier niveau
	Owned: { [string]: number },
	Equipped: { [string]: string },
	Day: number, -- le jour des quêtes en cours
	Quests: { Quest },
	PremiumCrates: number, -- achetées, pas encore ouvertes
	Receipts: { string }, -- derniers achats Robux déjà donnés
	Points: number, -- le rang en ranked (voir Ranks)
	Matches: number, -- matchs terminés, pour débloquer le ranked
	Codes: { [string]: boolean }, -- codes déjà utilisés
	GroupGift: boolean, -- caisse du groupe déjà récupérée
	RankedWins: number,
	RankedLosses: number,
	TutorialDone: boolean, -- fini ou passé : il ne se relance plus tout seul
	TutorialPaid: boolean,
	PassSeason: number,
	PassXp: number, -- depuis le début de la saison
	PassPremium: boolean, -- partie payante achetée
	PassClaimed: { [string]: boolean }, -- « F5 », « P5 » : voir BattlePass.reward
}
export type CodeReward = { Coins: number?, Items: { string }?, Text: string }
type QuestKind = { Id: string, Event: string, Text: string, Goal: number, Coins: number, Xp: number }

local Progress = {}

-- stylua: ignore start
Progress.START_COINS = 300 -- de quoi ouvrir une première caisse
Progress.MAX_LEVEL = 100
Progress.DAY = 86400
Progress.SHOP_SIZE = 6
Progress.KINDS = { "Gants", "Finisher", "Effet", "Titre" }

-- Ce que rapporte un match. Contre des bots ou entre amis, seulement la part « Bots ».
Progress.MATCH = {
	Win = { Coins = 60, Xp = 100 },
	Loss = { Coins = 20, Xp = 40 },
	KnockOut = { Coins = 4, Xp = 10 },
	Bots = 0.35,
}

Progress.QUESTS = {
	{ Id = "degats", Event = "Degats", Text = "Inflige 600 points de dégâts", Goal = 600, Coins = 80, Xp = 80 },
	{ Id = "degats2", Event = "Degats", Text = "Inflige 1 500 points de dégâts", Goal = 1500, Coins = 160, Xp = 150 },
	{ Id = "ko", Event = "KO", Text = "Mets 5 adversaires K.O.", Goal = 5, Coins = 80, Xp = 80 },
	{ Id = "ko2", Event = "KO", Text = "Mets 12 adversaires K.O.", Goal = 12, Coins = 160, Xp = 150 },
	{ Id = "matchs", Event = "Matchs", Text = "Termine 3 matchs", Goal = 3, Coins = 90, Xp = 90 },
	{ Id = "victoires", Event = "Victoires", Text = "Gagne 2 matchs", Goal = 2, Coins = 120, Xp = 120 },
	{ Id = "manches", Event = "Manches", Text = "Gagne 8 manches", Goal = 8, Coins = 110, Xp = 110 },
	{ Id = "kick", Event = "FrontKick", Text = "Touche 10 fois avec le frontkick", Goal = 10, Coins = 90, Xp = 90 },
	{ Id = "sol", Event = "GroundSlam", Text = "Touche 6 fois avec le coup de pied vers le sol", Goal = 6, Coins = 100, Xp = 100 },
	{ Id = "charge", Event = "ChargedPunch", Text = "Touche 6 fois avec le coup chargé", Goal = 6, Coins = 100, Xp = 100 },
} :: { QuestKind }
-- stylua: ignore end

local questById: { [string]: QuestKind } = {}
for _, quest in Progress.QUESTS do
	questById[quest.Id] = quest
end

function Progress.questInfo(id: string): QuestKind?
	return questById[id]
end

function Progress.dayOf(time: number): number
	return time // Progress.DAY
end

function Progress.xpNeeded(level: number): number
	return 100 + (level - 1) * 40
end

-- Les pièces offertes en arrivant à ce niveau. Tous les 10 niveaux, c'est bien plus.
function Progress.levelCoins(level: number): number
	return if level % 10 == 0 then 500 else 60 + level * 5
end

function Progress.levelItem(level: number): Cosmetics.Item?
	for _, item in Cosmetics.LIST do
		if item.Level == level then
			return item
		end
	end
	return nil
end

function Progress.new(): Profile
	return {
		Coins = Progress.START_COINS,
		Level = 1,
		Xp = 0,
		Owned = {},
		Equipped = {},
		Day = -1,
		Quests = {},
		PremiumCrates = 0,
		Receipts = {},
		Points = 0,
		Matches = 0,
		Codes = {},
		GroupGift = false,
		RankedWins = 0,
		RankedLosses = 0,
		TutorialDone = false,
		TutorialPaid = false,
		PassSeason = BattlePass.SEASON,
		PassXp = 0,
		PassPremium = false,
		PassClaimed = {},
	}
end

local function number(value: any, default: number): number
	return if typeof(value) == "number" and value == value and value >= 0 and value < 1e12 then math.floor(value) else default
end

-- Remet d'aplomb une sauvegarde : une donnée abîmée ou un objet supprimé du jeu ne doit rien casser.
function Progress.sanitize(raw: any): Profile
	local profile = Progress.new()
	if typeof(raw) ~= "table" then
		return profile
	end
	profile.Coins = number(raw.Coins, profile.Coins)
	profile.Level = math.clamp(number(raw.Level, 1), 1, Progress.MAX_LEVEL)
	profile.Xp = number(raw.Xp, 0)
	profile.PremiumCrates = number(raw.PremiumCrates, 0)
	profile.Day = number(raw.Day, -1)
	profile.Points = number(raw.Points, 0)
	profile.RankedWins = number(raw.RankedWins, 0)
	profile.RankedLosses = number(raw.RankedLosses, 0)
	-- Ceux qui ont joué en ranked avant cette règle le gardent.
	profile.Matches = math.max(number(raw.Matches, 0), profile.RankedWins + profile.RankedLosses)
	for code, used in if typeof(raw.Codes) == "table" then raw.Codes else {} do
		if typeof(code) == "string" and used == true then
			profile.Codes[code] = true
		end
	end
	profile.GroupGift = raw.GroupGift == true
	profile.TutorialDone = raw.TutorialDone == true
	profile.TutorialPaid = raw.TutorialPaid == true
	-- Une nouvelle saison repart de zéro.
	if raw.PassSeason == BattlePass.SEASON then
		profile.PassXp = number(raw.PassXp, 0)
		profile.PassPremium = raw.PassPremium == true
		for key, claimed in if typeof(raw.PassClaimed) == "table" then raw.PassClaimed else {} do
			if typeof(key) == "string" and claimed == true then
				profile.PassClaimed[key] = true
			end
		end
	end
	for id, count in if typeof(raw.Owned) == "table" then raw.Owned else {} do
		-- Un objet inconnu est gardé : il reviendra peut-être dans une prochaine version.
		if typeof(id) == "string" and number(count, 0) > 0 then
			profile.Owned[id] = number(count, 0)
		end
	end
	for _, kind in Progress.KINDS do
		local id = if typeof(raw.Equipped) == "table" then raw.Equipped[kind] else nil
		local item = if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
		if item and item.Kind == kind and profile.Owned[item.Id] then
			profile.Equipped[kind] = item.Id
		end
	end
	for _, quest in if typeof(raw.Quests) == "table" then raw.Quests else {} do
		if typeof(quest) == "table" and questById[quest.Id] then
			table.insert(profile.Quests, {
				Id = quest.Id,
				Progress = number(quest.Progress, 0),
				Claimed = quest.Claimed == true,
			})
		end
	end
	for _, receipt in if typeof(raw.Receipts) == "table" then raw.Receipts else {} do
		if typeof(receipt) == "string" then
			table.insert(profile.Receipts, receipt)
		end
	end
	return profile
end

function Progress.give(profile: Profile, id: string)
	profile.Owned[id] = (profile.Owned[id] or 0) + 1
end

-- Renvoie les niveaux passés. Leurs pièces et leurs skins sont donnés tout de suite.
function Progress.addXp(profile: Profile, amount: number): { number }
	local levels = {}
	profile.Xp += amount
	while profile.Level < Progress.MAX_LEVEL and profile.Xp >= Progress.xpNeeded(profile.Level) do
		profile.Xp -= Progress.xpNeeded(profile.Level)
		profile.Level += 1
		profile.Coins += Progress.levelCoins(profile.Level)
		local item = Progress.levelItem(profile.Level)
		if item and not profile.Owned[item.Id] then
			Progress.give(profile, item.Id)
		end
		table.insert(levels, profile.Level)
	end
	return levels
end

-- Renvoie les paliers du passe qui viennent d'être atteints.
function Progress.addPassXp(profile: Profile, amount: number): { number }
	local before = BattlePass.tierOf(profile.PassXp)
	profile.PassXp += amount
	local tiers = {}
	for tier = before + 1, BattlePass.tierOf(profile.PassXp) do
		table.insert(tiers, tier)
	end
	return tiers
end

function Progress.canClaimPass(xp: number, premium: boolean, claimed: { [string]: boolean }, key: string): boolean
	local reward, tier, paid = BattlePass.reward(key)
	return reward ~= nil and not claimed[key] and tier <= BattlePass.tierOf(xp) and (premium or not paid)
end

-- Donne la récompense d'un palier, une seule fois.
function Progress.claimPass(profile: Profile, key: string): boolean
	if not Progress.canClaimPass(profile.PassXp, profile.PassPremium, profile.PassClaimed, key) then
		return false
	end
	local reward = BattlePass.reward(key) :: BattlePass.Reward
	profile.PassClaimed[key] = true
	profile.Coins += reward.Coins or 0
	if reward.Item and not profile.Owned[reward.Item] then
		Progress.give(profile, reward.Item)
	end
	return true
end

-- Donne la récompense d'un code, une seule fois par joueur. Renvoie les pièces données.
-- Un objet déjà possédé est remplacé par des pièces.
function Progress.redeem(profile: Profile, code: string, reward: CodeReward): number?
	if profile.Codes[code] then
		return nil
	end
	profile.Codes[code] = true
	local coins = reward.Coins or 0
	profile.Coins += coins
	for _, id in reward.Items or {} do
		coins += Progress.receive(profile, Cosmetics.BY_ID[id])
	end
	return coins
end

-- Tire `count` éléments différents. La même graine donne toujours le même tirage.
local function pick<T>(list: { T }, count: number, seed: number): { T }
	local random = Random.new(seed)
	local left = table.clone(list)
	local chosen = {}
	while #chosen < count and #left > 0 do
		table.insert(chosen, table.remove(left, random:NextInteger(1, #left)) :: T)
	end
	return chosen
end

-- Trois quêtes par jour, différentes d'un joueur à l'autre, jamais deux sur le même sujet.
function Progress.refreshQuests(profile: Profile, userId: number, day: number): boolean
	if profile.Day == day and #profile.Quests > 0 then
		return false
	end
	profile.Day = day
	profile.Quests = {}
	local events: { [string]: boolean } = {}
	for _, quest in pick(Progress.QUESTS, #Progress.QUESTS, day * 7919 + userId % 100003) do
		if #profile.Quests < 3 and not events[quest.Event] then
			events[quest.Event] = true
			table.insert(profile.Quests, { Id = quest.Id, Progress = 0, Claimed = false })
		end
	end
	return true
end

function Progress.count(profile: Profile, event: string, amount: number): boolean
	local changed = false
	for _, quest in profile.Quests do
		local info = questById[quest.Id]
		if info and info.Event == event and quest.Progress < info.Goal then
			quest.Progress = math.min(info.Goal, quest.Progress + amount)
			changed = true
		end
	end
	return changed
end

-- La boutique du jour, la même pour tout le monde. Jamais de skin premium ni de récompense de niveau.
function Progress.dailyShop(day: number): { string }
	local byRarity: { [string]: { string } } = {}
	for _, item in Cosmetics.LIST do
		if item.Crate and item.Crate ~= "Premium" then
			byRarity[item.Rarity] = byRarity[item.Rarity] or {}
			table.insert(byRarity[item.Rarity], item.Id)
		end
	end
	-- Une place sur deux jours pour un légendaire, une sur cinq pour un mythique.
	local top = if day % 5 == 0 then "Mythique" elseif day % 2 == 0 then "Legendaire" else "Epique"
	local plan = { { top, 1 }, { "Epique", 1 }, { "Rare", 2 }, { "Commun", 2 } }
	local ids: { string } = {}
	for index, step in plan do
		local wanted = #ids + (step[2] :: number)
		for _, id in pick(byRarity[step[1] :: string], 4, day * 104729 + index) do
			if #ids < wanted and not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

-- `first` et `second` : deux nombres au hasard entre 0 et 1. D'abord la rareté, puis l'objet.
function Progress.roll(crateId: string, first: number, second: number): Cosmetics.Item
	local crate = Cosmetics.CRATE_BY_ID[crateId]
	local target = first * 100
	local rarity = ""
	for _, name in Cosmetics.RARITY_ORDER do
		local odds = crate.Odds[name]
		if odds then
			rarity = name
			target -= odds
			if target < 0 then
				break
			end
		end
	end
	local choices = {}
	for _, item in Cosmetics.contentOf(crateId) do
		if item.Rarity == rarity then
			table.insert(choices, item)
		end
	end
	return choices[math.min(#choices, 1 + math.floor(second * #choices))]
end

-- Ajoute l'objet tiré. Un doublon est échangé contre des pièces ; renvoie combien.
function Progress.receive(profile: Profile, item: Cosmetics.Item): number
	if not profile.Owned[item.Id] then
		Progress.give(profile, item.Id)
		return 0
	end
	local refund = Cosmetics.RARITIES[item.Rarity].Refund
	profile.Coins += refund
	return refund
end

return Progress
