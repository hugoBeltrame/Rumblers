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

-- `Members[1]` est le chef. `Places` dit sur la plateforme de quelle équipe se tient chaque membre présent.
export type Group<T> = { Members: { T }, Places: { [T]: number } }

-- Remplit les deux équipes. Un membre va là où il se tient ; ceux qui ne sont pas là suivent leur chef.
-- Un groupe entre en entier ou pas du tout, et les premiers arrivés passent d'abord.
-- Renvoie les équipes, le nombre de groupes pris, et les équipes où un groupe trop grand attend.
function MatchRules.fillTeams<T>(
	groups: { Group<T> },
	teamSize: number
): ({ { T } }, number, { [number]: boolean })
	local teams: { { T } } = { {}, {} }
	local used = 0
	local tooBig: { [number]: boolean } = {}
	for _, group in groups do
		local leaderTeam = group.Places[group.Members[1]]
		local split: { { T } } = { {}, {} }
		for _, member in group.Members do
			table.insert(split[group.Places[member] or leaderTeam], member)
		end
		if #split[1] > teamSize or #split[2] > teamSize then
			tooBig[leaderTeam] = true
		elseif #teams[1] + #split[1] <= teamSize and #teams[2] + #split[2] <= teamSize then
			used += 1
			for team, members in split do
				table.move(members, 1, #members, #teams[team] + 1, teams[team])
			end
		end
	end
	return teams, used, tooBig
end

return MatchRules
