--!strict
-- Les échanges d'objets entre deux joueurs du lobby. Les règles sont dans Shared/Trading.
-- Le serveur garde les deux offres : un joueur ne peut qu'ajouter ou enlever ses propres objets, puis accepter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Trading = require(ReplicatedStorage.Shared.Trading)
local MatchService = require(script.Parent.MatchService)
local ProgressService = require(script.Parent.ProgressService)

local TradeRequest = ReplicatedStorage.Remotes.TradeRequest
local TradeState = ReplicatedStorage.Remotes.TradeState

local INVITE_WAIT = 5 -- entre deux invitations du même joueur

type Session = {
	Players: { Player },
	Offers: { { string } },
	Ready: { boolean },
	Revision: number, -- change à chaque modification : on accepte ce qu'on voit, pas autre chose
	LockedUntil: number,
	EndsAt: number?, -- les deux ont accepté : l'échange se fait à cette heure
}

local TradeService = {}
local sessions: { [Player]: Session } = {}
local invites: { [Player]: { [Player]: number } } = {} -- invité -> de qui -> expire à
local lastInvite: { [Player]: number } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- `extra` : un message, ou ce qu'on vient de recevoir.
local function push(player: Player, extra: { [string]: any }?)
	local state: { [string]: any } = { Invites = {} }
	for from, expiresAt in invites[player] or {} do
		if now() < expiresAt then
			table.insert(state.Invites, { Id = from.UserId, Name = from.DisplayName, ExpiresAt = expiresAt })
		end
	end
	local session = sessions[player]
	if session then
		local me = table.find(session.Players, player) :: number
		local partner = session.Players[3 - me]
		local theirs = ProgressService.tradeProfile(partner)
		local owned = {} -- ce qu'on ne peut pas lui donner : il l'a déjà
		for id in if theirs then theirs.Owned else {} do
			if Trading.isTradable(id) then
				table.insert(owned, id)
			end
		end
		state.Session = {
			Partner = partner.DisplayName,
			PartnerOwned = owned,
			Mine = session.Offers[me],
			Theirs = session.Offers[3 - me],
			MineReady = session.Ready[me],
			TheirsReady = session.Ready[3 - me],
			Revision = session.Revision,
			LockedUntil = session.LockedUntil,
			EndsAt = session.EndsAt,
		}
	end
	for key, value in extra or {} do
		state[key] = value
	end
	TradeState:FireClient(player, state)
end

local function close(session: Session, extra: (index: number) -> { [string]: any })
	for _, player in session.Players do
		sessions[player] = nil
	end
	for index, player in session.Players do
		if player.Parent then
			push(player, extra(index))
		end
	end
end

local function cancel(session: Session, message: string)
	close(session, function()
		return { Message = message }
	end)
end

-- Tout changement annule les deux accords.
local function touch(session: Session)
	session.Ready = { false, false }
	session.EndsAt = nil
	session.Revision += 1
	session.LockedUntil = now() + Trading.LOCK_TIME
	for _, player in session.Players do
		push(player)
	end
end

local function problemOf(player: Player): string?
	if sessions[player] then
		return "est déjà en train d'échanger"
	elseif not MatchService.isFree(player) then
		return "est en match"
	elseif not ProgressService.tradeProfile(player) then
		return "ne peut pas échanger"
	end
	return nil
end

local requests: { [string]: (player: Player, value: any) -> () } = {}

function requests.Refresh(player)
	push(player)
end

function requests.Invite(player, id)
	local other = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	if not other or other == player or now() - (lastInvite[player] or 0) < INVITE_WAIT then
		return
	end
	local problem = problemOf(player)
	if problem then
		push(player, { Message = `Impossible : ton compte {problem}` })
		return
	end
	problem = problemOf(other)
	if problem then
		push(player, { Message = `{other.DisplayName} {problem}` })
		return
	end
	lastInvite[player] = now()
	invites[other] = invites[other] or {}
	invites[other][player] = now() + Trading.INVITE_TIME
	push(other)
	push(player, { Message = `Demande envoyée à {other.DisplayName}` })
end

function requests.Decline(player, id)
	local from = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	if from and invites[player] and invites[player][from] then
		invites[player][from] = nil
		push(player)
		push(from, { Message = `{player.DisplayName} a refusé l'échange` })
	end
end

function requests.Accept(player, id)
	local from = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local list = invites[player]
	if not from or not list or now() >= (list[from] or 0) then
		return
	end
	list[from] = nil
	for _, who in { player, from } do
		if problemOf(who) then
			push(player, { Message = "L'échange n'est plus possible" })
			return
		end
	end
	local session: Session = {
		Players = { from, player },
		Offers = { {}, {} },
		Ready = { false, false },
		Revision = 0,
		LockedUntil = 0,
	}
	sessions[from], sessions[player] = session, session
	touch(session)
end

-- Ajoute un de ses objets à l'offre, ou l'enlève.
function requests.Toggle(player, id)
	local session = sessions[player]
	if not session or typeof(id) ~= "string" then
		return
	end
	local me = table.find(session.Players, player) :: number
	local offer = session.Offers[me]
	local index = table.find(offer, id)
	if index then
		table.remove(offer, index)
	else
		local mine = ProgressService.tradeProfile(player)
		local theirs = ProgressService.tradeProfile(session.Players[3 - me])
		if #offer >= Trading.MAX_ITEMS or not mine or not theirs or not Trading.canGive(mine, theirs, id) then
			return
		end
		table.insert(offer, id)
	end
	touch(session)
end

function requests.Ready(player, revision)
	local session = sessions[player]
	if not session or revision ~= session.Revision or now() < session.LockedUntil then
		return
	end
	if #session.Offers[1] + #session.Offers[2] == 0 then
		return
	end
	session.Ready[table.find(session.Players, player) :: number] = true
	if session.Ready[1] and session.Ready[2] and not session.EndsAt then
		session.EndsAt = now() + Trading.CONFIRM_TIME
	end
	for _, who in session.Players do
		push(who)
	end
end

function requests.NotReady(player)
	local session = sessions[player]
	if session then
		touch(session)
	end
end

function requests.Cancel(player)
	local session = sessions[player]
	if session then
		cancel(session, `{player.DisplayName} a annulé l'échange`)
	end
end

local function complete(session: Session)
	local first, second = session.Players[1], session.Players[2]
	if ProgressService.trade(first, second, session.Offers[1], session.Offers[2]) then
		close(session, function(index)
			return { Message = "Échange réussi !", Received = session.Offers[3 - index] }
		end)
	else
		cancel(session, "L'échange n'a pas pu se faire. Personne n'a rien perdu.")
	end
end

function TradeService.start()
	TradeRequest.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
		local run = if typeof(action) == "string" then requests[action] else nil
		if run then
			run(player, value)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		local session = sessions[player]
		if session then
			cancel(session, `{player.DisplayName} est parti`)
		end
		invites[player], lastInvite[player] = nil, nil
		for _, list in invites do
			list[player] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			for player, session in table.clone(sessions) do
				if sessions[player] ~= session then
					continue -- fermé par l'autre joueur, juste avant
				elseif not MatchService.isFree(player) then
					cancel(session, "Un match commence : échange annulé")
				elseif session.EndsAt and now() >= session.EndsAt then
					complete(session)
				end
			end
		end
	end)
end

return TradeService
