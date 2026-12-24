--!strict
-- La progression de chaque joueur : pièces, niveau, quêtes, skins, boutique et achats en Robux.
-- Les règles sont dans Shared/Progress. Le serveur décide de tout, le client ne fait que demander.
--
-- Sauvegarde : un seul serveur à la fois a le droit d'écrire la fiche d'un joueur (le « verrou »). Sinon, en changeant
-- vite de serveur, l'ancien pourrait effacer ce que le joueur vient de gagner dans le nouveau.

local DataStoreService = game:GetService("DataStoreService")
local GroupService = game:GetService("GroupService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local BattlePass = require(Shared.BattlePass)
local Cosmetics = require(Shared.Cosmetics)
local Products = require(Shared.Products)
local Progress = require(Shared.Progress)
local Ranks = require(Shared.Ranks)
local Trading = require(Shared.Trading)

local Codes = require(script.Parent.Codes)
local TopService = require(script.Parent.TopService)

local ProgressEvent = ReplicatedStorage.Remotes.ProgressEvent
local ProgressRequest = ReplicatedStorage.Remotes.ProgressRequest

local STORE_NAME = "RumblersProgression_v1"
local AUTOSAVE_TIME = 120
local LOCK_TIME = 300 -- un verrou plus vieux vient d'un serveur qui a planté
local LOAD_TRIES = 16 -- en changeant de serveur, l'ancien met une seconde ou deux à rendre la fiche
local LOAD_PAUSE = 2
local MAX_RECEIPTS = 60
local CODE_PAUSE = 1 -- secondes entre deux essais de code
local SERVER = HttpService:GenerateGUID(false)

type Entry = {
	Profile: Progress.Profile,
	CanSave: boolean, -- faux si le chargement a raté : on n'écrase jamais une vraie sauvegarde
	Restricted: boolean, -- pays où les caisses payantes sont interdites
	Trading: boolean, -- faux dans les pays où l'on ne peut pas échanger des objets achetés
	Changed: boolean, -- à renvoyer au client
	Saving: boolean,
}
export type Reward = { Coins: number, Xp: number, Levels: { number } }
export type RankChange = { Before: number, After: number }

local ProgressService = {}

-- Remplacé par MatchService : appelé juste avant la dernière sauvegarde d'un joueur qui s'en va.
ProgressService.beforeLeave = function(_player: Player) end
local entries: { [Player]: Entry } = {}
local store: DataStore? = nil
local random = Random.new()

local function keyOf(player: Player): string
	return `User_{player.UserId}`
end

local function today(): number
	return Progress.dayOf(os.time())
end

-- Vrai si la fiche est à nous et qu'elle a bien été écrite.
local function save(player: Player, release: boolean?): boolean
	local entry = entries[player]
	if not store or not entry or not entry.CanSave then
		return false
	end
	while entry.Saving do
		task.wait(0.1)
	end
	entry.Saving = true
	local owned = false
	local ok, message = pcall(function()
		(store :: DataStore):UpdateAsync(keyOf(player), function(old: any)
			local lock = if typeof(old) == "table" then old.Lock else nil
			owned = lock == nil or lock.Server == SERVER
			if not owned then
				return nil
			end
			local data: any = table.clone(entry.Profile)
			data.Lock = if release then nil else { Server = SERVER, Time = os.time() }
			return data, { player.UserId }
		end)
	end)
	entry.Saving = false
	if not ok then
		warn(`Progression non sauvegardée pour {player.Name} : {message}`)
	end
	return ok and owned
end

local function load(player: Player): (Progress.Profile, boolean)
	if not store then
		return Progress.new(), false
	end
	for try = 1, LOAD_TRIES do
		local ok, data = pcall(function()
			return (store :: DataStore):UpdateAsync(keyOf(player), function(old: any)
				local value = if typeof(old) == "table" then old else {}
				local lock = value.Lock
				if lock and lock.Server ~= SERVER and os.time() - lock.Time < LOCK_TIME and try < LOAD_TRIES then
					return nil -- l'ancien serveur n'a pas fini d'écrire
				end
				value.Lock = { Server = SERVER, Time = os.time() }
				return value, { player.UserId }
			end)
		end)
		if ok and data then
			return Progress.sanitize(data), true
		elseif not player.Parent or (not ok and RunService:IsStudio()) then
			break -- dans Studio sans accès aux sauvegardes, réessayer ne sert à rien
		end
		task.wait(LOAD_PAUSE)
	end
	warn(`Progression de {player.Name} introuvable : rien ne sera sauvegardé pendant cette partie.`)
	return Progress.new(), false
end

-- Caisses interdites ? Échanges permis ?
local function readPolicy(player: Player): (boolean, boolean)
	for _ = 1, 3 do
		local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok then
			return policy.ArePaidRandomItemsRestricted, policy.IsPaidItemTradingAllowed
		end
		task.wait(1)
	end
	-- Dans le doute, ni vente ni échange.
	return not RunService:IsStudio(), RunService:IsStudio()
end

-- Les skins portés sont écrits sur le personnage : tous les joueurs les voient.
local function dress(player: Player)
	local entry = entries[player]
	local character = player.Character
	if entry and character then
		for _, kind in Progress.KINDS do
			character:SetAttribute(kind, entry.Profile.Equipped[kind])
		end
	end
end

local function push(player: Player)
	local entry = entries[player]
	if not entry then
		return
	end
	entry.Changed = false
	local profile = entry.Profile
	local stats = player:FindFirstChild("leaderstats")
	local level = stats and stats:FindFirstChild("Niveau")
	if level and level:IsA("IntValue") then
		level.Value = profile.Level
	end
	local place = TopService.placeOf(player.UserId)
	local rank = stats and stats:FindFirstChild("Rang")
	if rank and rank:IsA("StringValue") then
		rank.Value = Ranks.title(profile.Points, place)
	end
	ProgressEvent:FireClient(player, "State", {
		Coins = profile.Coins,
		Level = profile.Level,
		Xp = profile.Xp,
		Owned = profile.Owned,
		Equipped = profile.Equipped,
		Quests = profile.Quests,
		PremiumCrates = profile.PremiumCrates,
		Points = profile.Points,
		Matches = profile.Matches,
		RankedWins = profile.RankedWins,
		RankedLosses = profile.RankedLosses,
		Place = place,
		Top = TopService.list(),
		Shop = Progress.dailyShop(profile.Day),
		DayEndsAt = (profile.Day + 1) * Progress.DAY,
		Restricted = entry.Restricted,
		CanSave = entry.CanSave,
		Trading = entry.Trading,
		GroupGift = profile.GroupGift,
		PassXp = profile.PassXp,
		PassPremium = profile.PassPremium,
		PassClaimed = profile.PassClaimed,
	})
end

-- La même XP fait monter le niveau et le passe de combat.
local function addXp(player: Player, entry: Entry, amount: number): { number }
	local levels = Progress.addXp(entry.Profile, amount)
	entry.Changed = true
	if #levels > 0 then
		ProgressEvent:FireClient(player, "Level", levels)
	end
	local tiers = Progress.addPassXp(entry.Profile, amount)
	if #tiers > 0 then
		ProgressEvent:FireClient(player, "Tier", tiers)
	end
	return levels
end

-- Fait avancer les quêtes du jour. Appelé par MatchService pendant les matchs.
function ProgressService.count(player: Player, event: string, amount: number)
	local entry = entries[player]
	if entry and Progress.count(entry.Profile, event, amount) then
		entry.Changed = true
	end
end

-- La récompense de fin de match. `ranked` : contre de vrais joueurs qui ne sont pas du même groupe.
function ProgressService.finishMatch(player: Player, won: boolean, knockOuts: number, ranked: boolean): Reward?
	local entry = entries[player]
	if not entry then
		return nil
	end
	local rules = Progress.MATCH
	local base = if won then rules.Win else rules.Loss
	local share = if ranked then 1 else rules.Bots
	local coins = math.round((base.Coins + knockOuts * rules.KnockOut.Coins) * share)
	local xp = math.round((base.Xp + knockOuts * rules.KnockOut.Xp) * share)
	entry.Profile.Coins += coins
	entry.Profile.Matches += 1
	ProgressService.count(player, "Matchs", 1)
	if won then
		ProgressService.count(player, "Victoires", 1)
	end
	return { Coins = coins, Xp = xp, Levels = addXp(player, entry, xp) }
end

function ProgressService.isLoaded(player: Player): boolean
	return entries[player] ~= nil
end

-- Un nouveau joueur. Si sa sauvegarde n'a pas pu être lue, on ne le lui impose pas.
function ProgressService.needsTutorial(player: Player): boolean
	local entry = entries[player]
	return entry ~= nil and not entry.Profile.TutorialDone and (entry.CanSave or RunService:IsStudio())
end

-- Renvoie les pièces gagnées : seulement la première fois, et si le joueur est allé au bout.
function ProgressService.finishTutorial(player: Player, completed: boolean): number
	local entry = entries[player]
	if not entry then
		return 0
	end
	local profile = entry.Profile
	local coins = if completed and not profile.TutorialPaid then Config.Tutorial.Coins else 0
	profile.TutorialDone = true
	profile.TutorialPaid = profile.TutorialPaid or completed
	profile.Coins += coins
	push(player)
	return coins
end

function ProgressService.pointsOf(player: Player): number
	local entry = entries[player]
	return if entry then entry.Profile.Points else 0
end

-- Combien de matchs il reste à terminer avant le ranked.
function ProgressService.matchesMissing(player: Player): number
	local entry = entries[player]
	return math.max(0, Config.Ranked.MatchesNeeded - (if entry then entry.Profile.Matches else 0))
end

-- Fin d'un match ranked. `enemy` : la moyenne des points de l'équipe d'en face.
function ProgressService.finishRanked(player: Player, enemy: number, won: boolean): RankChange?
	local entry = entries[player]
	if not entry then
		return nil
	end
	local profile = entry.Profile
	local before = profile.Points
	profile.Points = Ranks.after(before, enemy, won)
	if won then
		profile.RankedWins += 1
	else
		profile.RankedLosses += 1
	end
	entry.Changed = true
	TopService.report(player, profile.Points, entry.CanSave)
	return { Before = before, After = profile.Points }
end

local productById: { [number]: Products.Product } = {}
local productByKey: { [string]: Products.Product } = {}
for _, product in Products do
	productByKey[product.Key] = product
	if product.Id ~= 0 then
		productById[product.Id] = product
	end
end

local function grant(profile: Progress.Profile, product: Products.Product)
	profile.Coins += product.Coins or 0
	profile.PremiumCrates += product.PremiumCrates or 0
	if product.Pass then
		if profile.PassPremium then
			profile.Coins += BattlePass.ALREADY_PAID
		end
		profile.PassPremium = true
	end
end

-- Roblox rappelle cette fonction jusqu'à ce qu'on réponde « donné » : on ne le dit qu'une fois la sauvegarde écrite,
-- et le numéro de l'achat est gardé pour ne jamais le donner deux fois.
local function onReceipt(info: any): Enum.ProductPurchaseDecision
	local waiting = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local product = productById[info.ProductId]
	if not player or not product then
		return waiting
	end
	local entry = entries[player]
	if not entry or not (entry.CanSave or RunService:IsStudio()) then
		return waiting
	end
	local receipts = entry.Profile.Receipts
	if not table.find(receipts, info.PurchaseId) then
		grant(entry.Profile, product)
		table.insert(receipts, info.PurchaseId)
		if #receipts > MAX_RECEIPTS then
			table.remove(receipts, 1)
		end
		push(player)
	end
	if save(player) or not entry.CanSave then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return waiting
end

-- Les demandes du client. Chacune renvoie un résultat, ou rien si elle est refusée.
local lastCode: { [Player]: number } = {}
local requests: { [string]: (player: Player, entry: Entry, value: string) -> any } = {}

function requests.Open(_player, entry, crateId)
	local crate = Cosmetics.CRATE_BY_ID[crateId]
	local profile = entry.Profile
	-- Les pièces s'achètent aussi en Robux : la règle des caisses payantes vaut donc pour toutes les caisses.
	if not crate or entry.Restricted then
		return nil
	end
	if crate.Price then
		if profile.Coins < crate.Price then
			return nil
		end
		profile.Coins -= crate.Price
	else
		if profile.PremiumCrates < 1 then
			return nil
		end
		profile.PremiumCrates -= 1
	end
	local item = Progress.roll(crateId, random:NextNumber(), random:NextNumber())
	local refund = Progress.receive(profile, item)
	return { Item = item.Id, Refund = refund }
end

function requests.BuyItem(_player, entry, id)
	local item = Cosmetics.BY_ID[id]
	local profile = entry.Profile
	if not item or profile.Owned[id] or not table.find(Progress.dailyShop(profile.Day), id) then
		return nil
	end
	local price = Cosmetics.RARITIES[item.Rarity].Price
	if profile.Coins < price then
		return nil
	end
	profile.Coins -= price
	Progress.give(profile, id)
	return true
end

-- Équipe un objet, ou l'enlève s'il est déjà porté.
function requests.Equip(player, entry, id)
	local item = Cosmetics.BY_ID[id]
	local profile = entry.Profile
	if not item or not profile.Owned[id] then
		return nil
	end
	profile.Equipped[item.Kind] = if profile.Equipped[item.Kind] == id then nil :: any else id
	dress(player)
	return true
end

function requests.Claim(player, entry, id)
	for _, quest in entry.Profile.Quests do
		local info = Progress.questInfo(quest.Id)
		if quest.Id == id and info and not quest.Claimed and quest.Progress >= info.Goal then
			quest.Claimed = true
			entry.Profile.Coins += info.Coins
			addXp(player, entry, info.Xp)
			return true
		end
	end
	return nil
end

-- « F5 » ou « P5 » : un palier. « Tout » : tous ceux qui attendent.
function requests.ClaimPass(_player, entry, key)
	if key ~= "Tout" then
		return Progress.claimPass(entry.Profile, key) or nil
	end
	local count = 0
	for tier = 1, BattlePass.TIERS do
		for _, side in { "F", "P" } do
			count += if Progress.claimPass(entry.Profile, side .. tier) then 1 else 0
		end
	end
	return if count > 0 then count else nil
end

function requests.Buy(player, entry, key)
	local product = productByKey[key]
	if not product or (product.PremiumCrates and entry.Restricted) or (product.Pass and entry.Profile.PassPremium) then
		return nil
	end
	if product.Id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, product.Id)
	elseif RunService:IsStudio() then
		grant(entry.Profile, product)
	end
	return true
end

-- Un code écrit dans les réglages. Renvoie toujours de quoi répondre au joueur.
function requests.Code(player, entry, value)
	local last = lastCode[player]
	if last and os.clock() - last < CODE_PAUSE then
		return { Message = "Attends une seconde avant de réessayer" }
	end
	lastCode[player] = os.clock()
	local code = if #value <= 40 then string.upper((string.gsub(value, "%s", ""))) else ""
	local reward = Codes[code]
	if not reward then
		return { Message = "Ce code n'existe pas" }
	elseif not entry.CanSave and not RunService:IsStudio() then
		return { Message = "Ta progression n'est pas sauvegardée, reviens plus tard" }
	end
	local coins = Progress.redeem(entry.Profile, code, reward)
	if not coins then
		return { Message = "Tu as déjà utilisé ce code" }
	end
	task.spawn(save, player)
	return { Given = true, Message = reward.Text, Coins = coins, Items = reward.Items or {} }
end

-- IsInGroupAsync peut garder en mémoire une vieille réponse « non » : la liste des groupes sert de deuxième avis.
local function isInGroup(player: Player, groupId: number): boolean
	for try = 1, 3 do
		local ok, member = pcall(player.IsInGroupAsync, player, groupId)
		if ok and member then
			return true
		end
		local listed, groups = pcall(GroupService.GetGroupsAsync, GroupService, player.UserId)
		for _, group in if listed then groups else {} do
			if group.Id == groupId then
				return true
			end
		end
		if try < 3 then
			task.wait(1) -- il vient peut-être juste de rejoindre
		end
	end
	return false
end

-- La caisse offerte aux membres du groupe, une seule fois par joueur.
function requests.GroupGift(player, entry)
	local gift = Config.GroupGift
	local profile = entry.Profile
	if not gift.Enabled or profile.GroupGift then
		return nil
	elseif not entry.CanSave and not RunService:IsStudio() then
		return { Message = "Ta progression n'est pas sauvegardée, reviens plus tard" }
	elseif not isInGroup(player, gift.GroupId) then
		return { Message = "Roblox ne te voit pas encore dans le groupe, réessaie dans une minute" }
	elseif profile.GroupGift or entries[player] ~= entry then
		return nil -- deux demandes en même temps, ou parti pendant la vérification
	end
	profile.GroupGift = true
	if entry.Restricted then
		profile.Coins += gift.Coins
	else
		profile.PremiumCrates += 1
	end
	task.spawn(save, player)
	return { Given = true, Crate = not entry.Restricted }
end

local function onRequest(player: Player, action: unknown, value: unknown): any
	local entry = entries[player]
	local run = if typeof(action) == "string" then requests[action] else nil
	if not entry or not run or typeof(value) ~= "string" then
		return nil
	end
	local result = run(player, entry, value)
	if result then
		push(player)
	end
	return result
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		dress(player)
	end)
	local profile, canSave = load(player)
	local entry: Entry = { Profile = profile, CanSave = canSave, Restricted = true, Trading = false, Changed = true, Saving = false }
	entries[player] = entry
	if not player.Parent then
		-- Parti pendant le chargement : on rend la fiche.
		save(player, true)
		entries[player] = nil
		return
	end
	Progress.refreshQuests(profile, player.UserId, today())
	task.spawn(function()
		local stats = player:WaitForChild("leaderstats", 10)
		if stats and not stats:FindFirstChild("Niveau") then
			local level = Instance.new("IntValue")
			level.Name = "Niveau"
			level.Value = entry.Profile.Level
			level.Parent = stats
			local rank = Instance.new("StringValue")
			rank.Name = "Rang"
			rank.Value = Ranks.title(entry.Profile.Points, TopService.placeOf(player.UserId))
			rank.Parent = stats
		end
	end)
	TopService.report(player, profile.Points, false)
	dress(player)
	push(player)
	entry.Restricted, entry.Trading = readPolicy(player)
	push(player)
end

-- La fiche d'un joueur s'il a le droit d'échanger. Sans sauvegarde, un échange pourrait doubler ou perdre un objet.
function ProgressService.tradeProfile(player: Player): Progress.Profile?
	local entry = entries[player]
	return if entry and entry.Trading and (entry.CanSave or RunService:IsStudio()) then entry.Profile else nil
end

function ProgressService.trade(first: Player, second: Player, firstOffer: { string }, secondOffer: { string }): boolean
	local one, two = ProgressService.tradeProfile(first), ProgressService.tradeProfile(second)
	if not one or not two or not Trading.swap(one, two, firstOffer, secondOffer) then
		return false
	end
	for _, player in { first, second } do
		dress(player)
		push(player)
		task.spawn(save, player) -- les deux tout de suite, pour que les deux sauvegardes racontent la même histoire
	end
	return true
end

local function leave(player: Player)
	ProgressService.beforeLeave(player)
	save(player, true)
	entries[player] = nil
	lastCode[player] = nil
end

function ProgressService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
	ProgressRequest.OnServerInvoke = onRequest
	-- Le top 3 est affiché dans le menu de tout le monde.
	TopService.onChanged(function()
		for _, entry in entries do
			entry.Changed = true
		end
	end)
	MarketplaceService.ProcessReceipt = onReceipt

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(leave)
	game:BindToClose(function()
		local remaining = 0
		for player in table.clone(entries) do
			remaining += 1
			task.spawn(function()
				leave(player)
				remaining -= 1
			end)
		end
		while remaining > 0 do
			task.wait(0.1)
		end
	end)
	task.spawn(function()
		local nextSave = os.clock() + AUTOSAVE_TIME
		while true do
			task.wait(0.5)
			local day = today()
			for player, entry in table.clone(entries) do
				if Progress.refreshQuests(entry.Profile, player.UserId, day) or entry.Changed then
					push(player)
				end
			end
			if os.clock() >= nextSave then
				nextSave = os.clock() + AUTOSAVE_TIME
				for player in table.clone(entries) do
					task.spawn(save, player)
				end
			end
		end
	end)
end

return ProgressService
