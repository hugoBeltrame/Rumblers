--!strict
-- Les règles des échanges. Aucun accès à Roblox ici : tout se teste sans lancer le jeu.
-- On n'échange que des objets sortis des caisses : jamais les pièces, ni ce qui vient des niveaux ou du passe.

local Cosmetics = require(script.Parent.Cosmetics)
local Progress = require(script.Parent.Progress)

local Trading = {}

Trading.MAX_ITEMS = 4 -- par joueur
Trading.INVITE_TIME = 30
Trading.LOCK_TIME = 2 -- après un changement, on ne peut pas accepter tout de suite : plus d'arnaque de dernière seconde
Trading.CONFIRM_TIME = 4 -- entre les deux « Accepter » et l'échange

function Trading.isTradable(id: string): boolean
	local item = Cosmetics.BY_ID[id]
	return item ~= nil and item.Crate ~= nil
end

function Trading.canGive(giver: Progress.Profile, receiver: Progress.Profile, id: string): boolean
	return Trading.isTradable(id) and (giver.Owned[id] or 0) > 0 and not receiver.Owned[id]
end

local function valid(giver: Progress.Profile, receiver: Progress.Profile, offer: { string }): boolean
	local seen: { [string]: boolean } = {}
	for _, id in offer do
		if seen[id] or not Trading.canGive(giver, receiver, id) then
			return false
		end
		seen[id] = true
	end
	return #offer <= Trading.MAX_ITEMS
end

local function move(giver: Progress.Profile, receiver: Progress.Profile, offer: { string })
	for _, id in offer do
		local left = giver.Owned[id] - 1
		giver.Owned[id] = if left > 0 then left else nil :: any
		if left <= 0 then
			local kind = Cosmetics.BY_ID[id].Kind
			if giver.Equipped[kind] == id then
				giver.Equipped[kind] = nil :: any
			end
		end
		Progress.give(receiver, id)
	end
end

-- Fait l'échange en entier, ou ne touche à rien et renvoie faux.
function Trading.swap(first: Progress.Profile, second: Progress.Profile, firstOffer: { string }, secondOffer: { string }): boolean
	if #firstOffer + #secondOffer == 0 or not valid(first, second, firstOffer) or not valid(second, first, secondOffer) then
		return false
	end
	move(first, second, firstOffer)
	move(second, first, secondOffer)
	return true
end

return Trading
