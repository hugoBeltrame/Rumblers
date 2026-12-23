--!strict
-- Les serveurs privés : chaque match part sur son propre serveur, vide et sans lobby, puis ramène les joueurs au lobby.
-- Roblox ne le permet qu'une fois le jeu publié. Avant (dans Studio), les matchs restent sur le serveur du lobby.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local TRIES = 4
local RETRY_PAUSE = 1.5
local LEAVE_TIME = 45 -- toujours là après ce temps : la téléportation a raté

-- Ce que le lobby envoie au serveur du match. Les joueurs sont donnés par leur numéro.
export type MatchData = {
	Kind: "Match",
	Teams: { { number } },
	Mode: string,
	Size: number, -- joueurs par équipe, bots compris
	Bots: boolean,
	Counted: boolean,
	Ranked: boolean,
	Map: string?,
	Parties: { { number } }, -- les groupes, chef en premier
	Vip: string?, -- le serveur VIP d'où viennent les joueurs
}
-- Ce que le serveur du match renvoie au lobby
export type LobbyData = {
	Kind: "Lobby",
	Parties: { { number } },
	Replay: { [string]: string }, -- par numéro de joueur, le mode à rejouer
	Ranked: boolean,
	Message: string?,
}

local Servers = {
	isMatch = false, -- vrai sur un serveur privé de match
}

type Trip = { Options: TeleportOptions, Tries: number, OnFail: () -> () }
local trips: { [Player]: Trip } = {}

function Servers.dataOf(player: Player): any
	local ok, data = pcall(function()
		return player:GetJoinData().TeleportData
	end)
	return if ok and typeof(data) == "table" then data else nil
end

-- Vrai si on peut ouvrir un serveur privé.
function Servers.available(): boolean
	return game.PlaceId ~= 0 and not Servers.isMatch
end

-- À appeler avant tout le reste. Dit si ce serveur est là pour un match.
function Servers.detect(): boolean
	if game.PlaceId == 0 then
		return false
	elseif not RunService:IsStudio() then
		Servers.isMatch = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
	else
		-- Dans Studio, PrivateServerId ne veut rien dire : on regarde d'où vient le premier joueur.
		local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
		local data = Servers.dataOf(player)
		Servers.isMatch = data ~= nil and data.Kind == "Match"
	end
	return Servers.isMatch
end

-- Enlève le lobby et la zone d'entraînement : le serveur ne garde que l'arène.
function Servers.clearLobby()
	Workspace:SetAttribute("ServeurMatch", true) -- lu par Place, côté joueur
	Players.CharacterAutoLoads = false
	for _, name in { "Map", "Entrainement" } do
		local map = Workspace:FindFirstChild(name)
		for _, item in if map then map:GetChildren() else {} do
			if item.Name ~= "Spawn" then
				item:Destroy()
			end
		end
	end
end

local function teleport(players: { Player }, options: TeleportOptions): boolean
	for try = 1, TRIES do
		local ok, message = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, players, options)
		end)
		if ok then
			return true
		end
		warn(`Téléportation ratée ({try}/{TRIES}) : {message}`)
		task.wait(RETRY_PAUSE)
	end
	return false
end

-- Envoie des joueurs ensemble. Renvoie false si personne n'est parti ; `onFail` prévient si l'un d'eux reste bloqué ensuite.
local function send(players: { Player }, options: TeleportOptions, onFail: (player: Player) -> ()): boolean
	for _, player in players do
		local trip: Trip = {
			Options = options,
			Tries = 0,
			OnFail = function()
				onFail(player)
			end,
		}
		trips[player] = trip
		task.delay(LEAVE_TIME, function()
			if trips[player] == trip and player.Parent then
				trips[player] = nil
				onFail(player)
			end
		end)
	end
	if teleport(players, options) then
		return true
	end
	for _, player in players do
		trips[player] = nil
	end
	return false
end

function Servers.sendToMatch(players: { Player }, data: MatchData, onFail: (player: Player) -> ()): boolean
	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0 then
		data.Vip = game.PrivateServerId
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = HttpService:GenerateGUID(false)
	options:SetTeleportData(data)
	return send(players, options, onFail)
end

function Servers.sendToLobby(players: { Player }, data: LobbyData, vip: string?)
	local present: { Player } = {}
	for _, player in players do
		if player.Parent then
			table.insert(present, player)
		end
	end
	if #present == 0 then
		return
	end
	local options = Instance.new("TeleportOptions")
	if vip then
		options.VipServerId = vip
	end
	options:SetTeleportData(data)
	-- Ici il n'y a pas de lobby où attendre : si rien ne marche, le joueur doit relancer le jeu.
	local function giveUp(player: Player)
		player:Kick("Le retour au lobby n'a pas marché. Relance le jeu : ta progression est sauvegardée.")
	end
	if not send(present, options, giveUp) then
		for _, player in present do
			giveUp(player)
		end
	end
end

function Servers.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		trips[player] = nil
	end)
	-- L'appel a marché mais le joueur n'est pas parti : on réessaie pour lui seul.
	TeleportService.TeleportInitFailed:Connect(function(instance: Instance, result: Enum.TeleportResult, message: string)
		local player = instance :: Player
		local trip = trips[player]
		if not trip then
			return
		end
		warn(`{player.Name} n'est pas parti ({result.Name}) : {message}`)
		trip.Tries += 1
		if trip.Tries < TRIES then
			task.wait(if result == Enum.TeleportResult.Flooded then 10 else RETRY_PAUSE)
			if trips[player] == trip and player.Parent and teleport({ player }, trip.Options) then
				return
			end
		end
		if trips[player] == trip then
			trips[player] = nil
			trip.OnFail()
		end
	end)
end

return Servers
