--!strict
-- Relie les règles des groupes (Parties) aux joueurs du serveur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Parties = require(ReplicatedStorage.Shared.Parties)

local PartyRequest = ReplicatedStorage.Remotes.PartyRequest
local PartyState = ReplicatedStorage.Remotes.PartyState

local PartyService = {}
local parties = Parties.new()
local expected: { [number]: { number } } = {} -- au retour d'un match : le groupe d'avant, chef en premier

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function nameOf(id: number): string
	local player = Players:GetPlayerByUserId(id)
	return if player then player.DisplayName else "?"
end

local function sendState(player: Player)
	local members = {}
	for index, id in parties:members(player.UserId) do
		table.insert(members, { Id = id, Name = nameOf(id), Leader = index == 1 })
	end
	local invites = {}
	for _, invite in parties:invitesFor(player.UserId, now()) do
		table.insert(invites, { Id = invite.From, Name = nameOf(invite.From), ExpiresAt = invite.ExpiresAt })
	end
	PartyState:FireClient(player, { Members = members, Invites = invites })
end

local function sendAll(ids: { number })
	for _, id in ids do
		local player = Players:GetPlayerByUserId(id)
		if player then
			sendState(player)
		end
	end
end

-- Les joueurs du groupe, chef en premier. Un joueur seul est dans un groupe de 1.
function PartyService.membersOf(player: Player): { Player }
	local found: { Player } = {}
	for _, id in parties:members(player.UserId) do
		local member = Players:GetPlayerByUserId(id)
		if member then
			table.insert(found, member)
		end
	end
	return found
end

local function sameParty(first: { number }, second: { number }?): boolean
	return second ~= nil and table.concat(first, " ") == table.concat(second, " ")
end

-- Un joueur revient d'un match sur un autre serveur : il retrouve ceux de son groupe qui sont revenus ici aussi.
-- Chacun doit annoncer la même liste : on ne peut pas s'inviter dans le groupe d'un autre.
function PartyService.expect(player: Player, ids: { number })
	expected[player.UserId] = ids
	local present: { number } = {}
	for _, id in ids do
		if Players:GetPlayerByUserId(id) and sameParty(ids, expected[id]) then
			table.insert(present, id)
		end
	end
	if #present > 1 then
		parties:restore(present)
		sendAll(present)
	end
end

-- Attend un peu que tout le groupe soit revenu.
function PartyService.waitForParty(player: Player, duration: number)
	local ids = expected[player.UserId] or {}
	local deadline = os.clock() + duration
	while #parties:members(player.UserId) < #ids and os.clock() < deadline and player.Parent do
		task.wait(0.2)
	end
end

local function onRequest(player: Player, action: unknown, targetId: unknown)
	local id = player.UserId
	-- Tous ceux dont l'affichage peut changer : l'ancien groupe, le nouveau et la cible
	local affected = table.clone(parties:members(id))

	if action == "Leave" then
		parties:leave(id)
	elseif action == "Refresh" then
		affected = { id }
	elseif typeof(targetId) ~= "number" then
		return
	elseif action == "Invite" then
		if not Players:GetPlayerByUserId(targetId) or not parties:invite(now(), id, targetId) then
			return
		end
		affected = { targetId }
	elseif action == "Accept" then
		parties:accept(now(), id, targetId)
		table.insert(affected, id)
		for _, member in parties:members(id) do
			table.insert(affected, member)
		end
	elseif action == "Decline" then
		parties:decline(id, targetId)
		affected = { id }
	elseif action == "Kick" then
		if not parties:kick(id, targetId) then
			return
		end
	else
		return
	end
	sendAll(affected)
end

function PartyService.start()
	PartyRequest.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player: Player)
		local members = table.clone(parties:members(player.UserId))
		parties:forget(player.UserId)
		expected[player.UserId] = nil
		table.remove(members, table.find(members, player.UserId))
		sendAll(members)
	end)
end

return PartyService
