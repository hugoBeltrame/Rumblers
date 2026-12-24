--!strict
-- Ce que le serveur sait du joueur : pièces, niveau, skins, quêtes, boutique. Les menus lisent `state`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressEvent = ReplicatedStorage.Remotes.ProgressEvent
local ProgressRequest = ReplicatedStorage.Remotes.ProgressRequest

export type State = {
	Coins: number,
	Level: number,
	Xp: number,
	Owned: { [string]: number },
	Equipped: { [string]: string },
	Quests: { { Id: string, Progress: number, Claimed: boolean } },
	PremiumCrates: number,
	Shop: { string },
	DayEndsAt: number,
	Restricted: boolean, -- caisses payantes interdites dans ce pays
	CanSave: boolean,
	Trading: boolean, -- faux : pas d'échanges pour ce compte
	GroupGift: boolean, -- caisse du groupe déjà récupérée
	PassXp: number,
	PassPremium: boolean,
	PassClaimed: { [string]: boolean },
	Points: number, -- le rang en ranked (voir Ranks)
	Matches: number, -- matchs terminés
	RankedWins: number,
	RankedLosses: number,
	Place: number?, -- 1, 2 ou 3 : dans le top 3 du jeu
	Top: { { Id: number, Name: string, Points: number } },
}

local Progression = {
	state = nil :: State?,
}
local listeners: { () -> () } = {}
local levelListeners: { (levels: { number }) -> () } = {}
local tierListeners: { (tiers: { number }) -> () } = {}
local busy = false

function Progression.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function Progression.onLevel(listener: (levels: { number }) -> ())
	table.insert(levelListeners, listener)
end

-- Des paliers du passe de combat viennent d'être atteints.
function Progression.onTier(listener: (tiers: { number }) -> ())
	table.insert(tierListeners, listener)
end

-- Demande une action au serveur. Une seule à la fois : un double clic n'achète pas deux fois.
function Progression.request(action: string, value: string): any
	if busy then
		return nil
	end
	busy = true
	local ok, result = pcall(function()
		return ProgressRequest:InvokeServer(action, value)
	end)
	busy = false
	return if ok then result else nil
end

function Progression.start()
	ProgressEvent.OnClientEvent:Connect(function(kind: string, value: any)
		if kind == "State" then
			Progression.state = value
			for _, listener in listeners do
				task.spawn(listener)
			end
		elseif kind == "Level" then
			for _, listener in levelListeners do
				task.spawn(listener, value)
			end
		elseif kind == "Tier" then
			for _, listener in tierListeners do
				task.spawn(listener, value)
			end
		end
	end)
end

return Progression
