--!strict
-- Règles des groupes, sans rien de Roblox dedans pour pouvoir les tester à part.
-- Le premier membre d'un groupe est toujours le chef. Un joueur seul n'a pas de groupe.

local Config = require("./Config")

local settings = Config.Party

export type Id = number

type Fields = {
	_partyOf: { [Id]: { Id } },
	_invites: { [Id]: { [Id]: number } }, -- [invité][chef] = heure d'expiration
	_nextInvite: { [Id]: { [Id]: number } }, -- [chef][invité] = quand il pourra réinviter
}

local Parties = {}
Parties.__index = Parties

export type Parties = typeof(setmetatable({} :: Fields, Parties))

function Parties.new(): Parties
	return setmetatable({ _partyOf = {}, _invites = {}, _nextInvite = {} } :: Fields, Parties)
end

-- Les membres du groupe, chef en premier. Un joueur seul est son propre chef.
function Parties.members(self: Parties, id: Id): { Id }
	return self._partyOf[id] or { id }
end

function Parties.isLeader(self: Parties, id: Id): boolean
	return self:members(id)[1] == id
end

function Parties.invitesFor(self: Parties, id: Id, now: number): { { From: Id, ExpiresAt: number } }
	local list: { { From: Id, ExpiresAt: number } } = {}
	for from, expiresAt in self._invites[id] or {} do
		if now < expiresAt then
			table.insert(list, { From = from, ExpiresAt = expiresAt })
		end
	end
	table.sort(list, function(a: { From: Id, ExpiresAt: number }, b: { From: Id, ExpiresAt: number })
		return a.ExpiresAt < b.ExpiresAt
	end)
	return list
end

function Parties.invite(self: Parties, now: number, from: Id, to: Id): boolean
	local members = self:members(from)
	if from == to or members[1] ~= from or #members >= settings.MaxSize or table.find(members, to) then
		return false
	end
	local waiting = self._nextInvite[from] or {}
	if now < (waiting[to] or 0) then
		return false
	end
	waiting[to] = now + settings.InviteTime
	self._nextInvite[from] = waiting

	local invites = self._invites[to] or {}
	invites[from] = now + settings.InviteTime
	self._invites[to] = invites
	return true
end

function Parties.decline(self: Parties, id: Id, from: Id)
	local invites = self._invites[id]
	if invites then
		invites[from] = nil
	end
end

function Parties.leave(self: Parties, id: Id)
	local members = self._partyOf[id]
	if not members then
		return
	end
	local wasLeader = members[1] == id
	table.remove(members, table.find(members, id))
	self._partyOf[id] = nil
	if wasLeader then
		self:_cancelInvitesFrom(id)
	end
	if #members == 1 then
		self._partyOf[members[1]] = nil
	end
end

function Parties.accept(self: Parties, now: number, id: Id, from: Id): boolean
	local expiresAt = (self._invites[id] or {})[from]
	self:decline(id, from)
	local members = self:members(from)
	if not expiresAt or now >= expiresAt or members[1] ~= from or #members >= settings.MaxSize then
		return false
	end
	self:leave(id)
	-- Ses propres invitations ne sont plus valables : il n'est plus chef.
	self:_cancelInvitesFrom(id)
	table.insert(members, id)
	self._partyOf[from] = members
	self._partyOf[id] = members
	return true
end

-- Refait un groupe d'un coup, chef en premier, sans invitation.
function Parties.restore(self: Parties, ids: { Id })
	for _, id in ids do
		self:leave(id)
	end
	local members = table.move(ids, 1, math.min(#ids, settings.MaxSize), 1, {})
	for _, id in members do
		self._partyOf[id] = members
	end
end

function Parties.kick(self: Parties, leader: Id, id: Id): boolean
	local members = self:members(leader)
	if leader == id or members[1] ~= leader or not table.find(members, id) then
		return false
	end
	self:leave(id)
	return true
end

function Parties._cancelInvitesFrom(self: Parties, from: Id)
	for _, invites in self._invites do
		invites[from] = nil
	end
	self._nextInvite[from] = nil
end

-- Quand un joueur quitte le jeu
function Parties.forget(self: Parties, id: Id)
	self:leave(id)
	self:_cancelInvitesFrom(id)
	self._invites[id] = nil
	for _, waiting in self._nextInvite do
		waiting[id] = nil
	end
end

return Parties
