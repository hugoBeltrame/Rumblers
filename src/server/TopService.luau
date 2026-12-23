--!strict
-- Le top 3 : les trois Divins qui ont le plus de points, tous serveurs confondus.
-- Une fois le jeu publié, les points de chacun sont aussi rangés dans un classement Roblox (OrderedDataStore).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Ranks = require(game:GetService("ReplicatedStorage").Shared.Ranks)

local STORE_NAME = "RumblersRanked_v1"
local REFRESH_TIME = 60
local PREFIX = "User_"

local TopService = {}
local store: OrderedDataStore? = nil
local scores: { [number]: Ranks.Score } = {} -- tous ceux qu'on connaît ici
local top: { Ranks.Score } = {}
local names: { [number]: string } = {}
local listeners: { () -> () } = {}

function TopService.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function TopService.list(): { Ranks.Score }
	return top
end

-- 1, 2 ou 3, ou rien.
function TopService.placeOf(userId: number): number?
	for place, score in top do
		if score.Id == userId then
			return place
		end
	end
	return nil
end

local function rebuild()
	local all: { Ranks.Score } = {}
	for _, score in scores do
		table.insert(all, score)
	end
	local fresh = Ranks.top(all)
	local changed = #fresh ~= #top
	for place, score in fresh do
		local old = top[place]
		changed = changed or old.Id ~= score.Id or old.Points ~= score.Points
	end
	if changed then
		top = table.create(#fresh)
		for place, score in fresh do
			top[place] = table.clone(score) -- une copie, pour voir le prochain changement de points
		end
		for _, listener in listeners do
			task.spawn(listener)
		end
	end
end

-- Les points d'un joueur de ce serveur. `write` : ils viennent de changer.
function TopService.report(player: Player, points: number, write: boolean)
	local id = player.UserId
	scores[id] = { Id = id, Name = player.DisplayName, Points = points }
	rebuild()
	if write and store then
		task.spawn(function()
			local ok, message = pcall(function()
				(store :: OrderedDataStore):SetAsync(PREFIX .. id, points)
			end)
			if not ok then
				warn(`Classement ranked non sauvegardé : {message}`)
			end
		end)
	end
end

local function nameOf(id: number): string
	if not names[id] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, id)
		if not ok then
			return "?"
		end
		names[id] = name
	end
	return names[id]
end

local function refresh()
	local ok, pages = pcall(function()
		return (store :: OrderedDataStore):GetSortedAsync(false, 10, Ranks.DIVINE)
	end)
	if not ok then
		return
	end
	-- Ceux qui ne sont plus ici : leur score vient seulement du classement.
	for id in table.clone(scores) do
		if not Players:GetPlayerByUserId(id) then
			scores[id] = nil
		end
	end
	for _, item in pages:GetCurrentPage() do
		local id = tonumber(string.sub(item.key, #PREFIX + 1))
		if id and not scores[id] then
			scores[id] = { Id = id, Name = nameOf(id), Points = item.value }
		end
	end
	rebuild()
end

function TopService.start()
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
	if not ok then
		return -- jeu non publié : le top 3 est celui du serveur
	end
	store = result
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH_TIME)
		end
	end)
end

return TopService
