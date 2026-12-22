--!strict
-- Garde les réglages de chaque joueur d'une partie à l'autre.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)

local PlayerSettingsEvent = ReplicatedStorage.Remotes.PlayerSettings

local STORE_NAME = "RumblersReglages_v1"

local SettingsService = {}
local changed: { [Player]: PlayerSettings.Values } = {} -- réglages modifiés, pas encore sauvegardés
local store: DataStore? = nil

local function keyOf(player: Player): string
	return `joueur_{player.UserId}`
end

local function load(player: Player)
	if not store then
		return
	end
	local ok, data = pcall(function()
		return (store :: DataStore):GetAsync(keyOf(player))
	end)
	-- Si le joueur a déjà changé quelque chose pendant le chargement, ses nouveaux réglages passent avant.
	if ok and data and player.Parent and not changed[player] then
		PlayerSettingsEvent:FireClient(player, PlayerSettings.sanitize(data))
	end
end

local function save(player: Player)
	local values = changed[player]
	changed[player] = nil
	if not store or not values then
		return
	end
	local ok, message = pcall(function()
		(store :: DataStore):SetAsync(keyOf(player), values)
	end)
	if not ok then
		warn(`Réglages non sauvegardés pour {player.Name} : {message}`)
	end
end

function SettingsService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end

	PlayerSettingsEvent.OnServerEvent:Connect(function(player: Player, raw: unknown)
		changed[player] = PlayerSettings.sanitize(raw)
	end)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(save)
	game:BindToClose(function()
		local remaining = 0
		for player in table.clone(changed) do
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
end

return SettingsService
