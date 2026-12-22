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

return MatchRules
