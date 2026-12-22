--!strict
-- Règles des duels, sans rien de Roblox dedans pour pouvoir les tester à part.

local Config = require("./Config")

local MatchRules = {}

export type Side = { Alive: number, Health: number }

-- nil : la manche continue. 0 : égalité. 1 ou 2 : équipe gagnante.
function MatchRules.roundResult(first: Side, second: Side, timeUp: boolean): number?
	if first.Alive == 0 and second.Alive == 0 then
		return 0
	elseif second.Alive == 0 then
		return 1
	elseif first.Alive == 0 then
		return 2
	elseif not timeUp then
		return nil
	end
	-- Temps écoulé : le plus de survivants, puis le plus de vie.
	if first.Alive ~= second.Alive then
		return if first.Alive > second.Alive then 1 else 2
	elseif math.abs(first.Health - second.Health) < 0.5 then
		return 0
	end
	return if first.Health > second.Health then 1 else 2
end

-- nil : le duel continue. 0 : égalité. 1 ou 2 : équipe gagnante.
function MatchRules.matchResult(scores: { number }, roundsPlayed: number): number?
	for team = 1, 2 do
		if scores[team] >= Config.Match.RoundsToWin then
			return team
		end
	end
	if roundsPlayed < Config.Match.MaxRounds then
		return nil
	elseif scores[1] == scores[2] then
		return 0
	end
	return if scores[1] > scores[2] then 1 else 2
end

-- Forme deux équipes à partir de groupes (un joueur seul est un groupe de 1).
-- Un groupe reste dans la même équipe, sauf s'il est trop grand pour elle : il se partage alors en deux.
-- Renvoie nil si on ne peut pas remplir exactement les deux équipes. Les premiers arrivés passent d'abord.
function MatchRules.makeTeams<T>(groups: { { T } }, teamSize: number): ({ { T } }?, number)
	local function try(index: number, first: { T }, second: { T }, used: number): ({ { T } }?, number)
		if #first == teamSize and #second == teamSize then
			return { first, second }, used
		elseif index > #groups then
			return nil, 0
		end
		local group = groups[index]

		if #group <= teamSize then
			for _, order in { { first, second }, { second, first } } do
				local target, other = order[1], order[2]
				if #target + #group <= teamSize then
					local filled = table.clone(target)
					table.move(group, 1, #group, #filled + 1, filled)
					local isFirst = target == first
					local teams, count = try(
						index + 1,
						if isFirst then filled else other,
						if isFirst then other else filled,
						used + 1
					)
					if teams then
						return teams, count
					end
				end
			end
		elseif #first + #second + #group <= teamSize * 2 then
			local left, right = table.clone(first), table.clone(second)
			for _, player in group do
				table.insert(if #left <= #right and #left < teamSize then left else right, player)
			end
			if #left <= teamSize and #right <= teamSize then
				local teams, count = try(index + 1, left, right, used + 1)
				if teams then
					return teams, count
				end
			end
		end
		-- Ce groupe ne rentre pas : on essaie sans lui.
		return try(index + 1, first, second, used)
	end
	return try(1, {}, {}, 0)
end

return MatchRules
