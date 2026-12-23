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

-- Les membres d'un groupe, séparés selon la plateforme où ils se tiennent.
local function split<T>(group: Group<T>): { { T } }
	local leaderTeam = group.Places[group.Members[1]]
	local sides: { { T } } = { {}, {} }
	for _, member in group.Members do
		table.insert(sides[group.Places[member] or leaderTeam], member)
	end
	return sides
end

local function fits<T>(teams: { { T } }, sides: { { T } }, teamSize: number): boolean
	return #teams[1] + #sides[1] <= teamSize and #teams[2] + #sides[2] <= teamSize
end

local function add<T>(teams: { { T } }, sides: { { T } })
	for team, members in sides do
		table.move(members, 1, #members, #teams[team] + 1, teams[team])
	end
end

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
		local sides = split(group)
		if #sides[1] > teamSize or #sides[2] > teamSize then
			tooBig[group.Places[group.Members[1]]] = true
		elseif fits(teams, sides, teamSize) then
			used += 1
			add(teams, sides)
		end
	end
	return teams, used, tooBig
end

-- Réunit tous ceux qui attendent le même mode, quel que soit leur stand ; des bots prendront les places vides.
-- S'ils tiennent dans une seule équipe, ils jouent tous ensemble contre les bots. Sinon ils se partagent les deux équipes,
-- sans jamais couper un groupe, sauf s'il est plus grand qu'une équipe. Renvoie aussi le nombre de groupes pris.
function MatchRules.gather<T>(groups: { Group<T> }, teamSize: number): ({ { T } }, number)
	local teams: { { T } } = { {}, {} }
	local used, total = 0, 0
	local whole: { Group<T> } = {}
	for _, group in groups do
		local size = #group.Members
		if size > teamSize then
			local sides = split(group)
			if total == 0 and fits(teams, sides, teamSize) then
				add(teams, sides)
				used += 1
				total += size
			end
		elseif total + size <= teamSize * 2 then
			table.insert(whole, group)
			total += size
		end
	end
	if used == 0 and total <= teamSize then
		for _, group in whole do
			add(teams, { group.Members, {} })
		end
		return teams, #whole
	end
	-- Les plus grands groupes d'abord, chacun dans l'équipe la moins remplie.
	for size = teamSize, 1, -1 do
		for _, group in whole do
			if #group.Members == size then
				local first = if #teams[1] <= #teams[2] then 1 else 2
				local sides: { { T } } = { {}, {} }
				sides[first] = group.Members
				if fits(teams, sides, teamSize) then
					add(teams, sides)
					used += 1
				end
			end
		end
	end
	return teams, used
end

return MatchRules
