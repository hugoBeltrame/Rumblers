--!strict
-- Victoires et K.O., affichés dans la liste des joueurs et sauvegardés entre les parties.
-- On sauvegarde ce qui a été gagné depuis la dernière sauvegarde, jamais le total : même si le
-- chargement rate, l'ancien score ne peut pas être effacé.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local STORE_NAME = "RumblersStats_v1"
local AUTOSAVE_TIME = 120
local STATS = { "Victoires", "KO" }

type Counts = { [string]: number }

local StatsService = {}
local pending: { [Player]: Counts } = {}
local store: DataStore? = nil

local function keyOf(player: Player): string
	return `joueur_{player.UserId}`
end

local function valueOf(player: Player, stat: string): IntValue?
	local folder = player:FindFirstChild("leaderstats")
	return folder and folder:FindFirstChild(stat) :: IntValue?
end

function StatsService.add(player: Player, stat: string)
	local value = valueOf(player, stat)
	local counts = pending[player]
	if value and counts then
		value.Value += 1
		counts[stat] = (counts[stat] or 0) + 1
	end
end

local function save(player: Player)
	local counts = pending[player]
	if not store or not counts or next(counts) == nil then
		return
	end
	pending[player] = {}
	local ok, message = pcall(function()
		(store :: DataStore):UpdateAsync(keyOf(player), function(old: any)
			local data = if typeof(old) == "table" then old else {}
			for stat, amount in counts do
				data[stat] = (data[stat] or 0) + amount
			end
			return data
		end)
	end)
	if not ok then
		warn(`Sauvegarde ratée pour {player.Name} : {message}`)
		-- On remet les points en attente pour la prochaine sauvegarde.
		local waiting = pending[player]
		if waiting then
			for stat, amount in counts do
				waiting[stat] = (waiting[stat] or 0) + amount
			end
		end
	end
end

local function onPlayer(player: Player)
	if pending[player] then
		return
	end
	pending[player] = {}
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, stat in STATS do
		local value = Instance.new("IntValue")
		value.Name = stat
		value.Parent = folder
	end
	folder.Parent = player

	if not store then
		return
	end
	local ok, data = pcall(function()
		return (store :: DataStore):GetAsync(keyOf(player))
	end)
	if ok and typeof(data) == "table" then
		for _, stat in STATS do
			local value = valueOf(player, stat)
			if value then
				-- += car le joueur a pu marquer pendant le chargement
				value.Value += (data :: any)[stat] or 0
			end
		end
	elseif not ok then
		warn(`Chargement raté pour {player.Name} : {data}`)
	end
end

function StatsService.start()
	-- Échoue dans Studio tant que le jeu n'est pas publié : le jeu marche alors sans sauvegarde.
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("Sauvegarde désactivée (jeu non publié, ou accès aux API de Studio désactivé).")
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		pending[player] = nil
	end)
	game:BindToClose(function()
		local remaining = 0
		for player in pending do
			remaining += 1
			task.spawn(function()
				save(player)
				remaining -= 1
			end)
		end
		while remaining > 0 do
			task.wait(0.1)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_TIME)
			for player in table.clone(pending) do
				save(player)
			end
		end
	end)
end

return StatsService
