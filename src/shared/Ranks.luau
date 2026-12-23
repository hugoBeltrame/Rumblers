--!strict
-- Les règles du mode ranked : rangs, points gagnés ou perdus, choix des adversaires.
-- Que du calcul : tout se teste sans lancer le jeu (tests/ranked.luau).

export type Tier = { Name: string, Color: Color3, Light: Color3 }
export type Rank = {
	Tier: Tier,
	Index: number, -- 1 : Bronze ... 8 : Divin
	Division: number, -- 3, 2 puis 1. 0 pour Divin
	Name: string, -- « Or II »
	Progress: number, -- 0 à 1, jusqu'à la prochaine division
	Missing: number, -- points avant la prochaine division. 0 pour Divin
}
export type Entry<T> = { Members: { T }, Points: number, Since: number }
export type Score = { Id: number, Name: string, Points: number }

local Ranks = {}

-- stylua: ignore start
Ranks.TIERS = {
	{ Name = "Bronze", Color = Color3.fromRGB(190, 110, 60), Light = Color3.fromRGB(255, 190, 140) },
	{ Name = "Argent", Color = Color3.fromRGB(140, 155, 185), Light = Color3.fromRGB(235, 242, 255) },
	{ Name = "Or", Color = Color3.fromRGB(235, 165, 30), Light = Color3.fromRGB(255, 236, 140) },
	{ Name = "Platine", Color = Color3.fromRGB(40, 175, 165), Light = Color3.fromRGB(180, 255, 240) },
	{ Name = "Diamant", Color = Color3.fromRGB(40, 130, 255), Light = Color3.fromRGB(170, 225, 255) },
	{ Name = "Maître", Color = Color3.fromRGB(150, 60, 240), Light = Color3.fromRGB(225, 180, 255) },
	{ Name = "Légende", Color = Color3.fromRGB(235, 40, 70), Light = Color3.fromRGB(255, 170, 160) },
	{ Name = "Divin", Color = Color3.fromRGB(255, 53, 173), Light = Color3.fromRGB(255, 240, 190) },
} :: { Tier }
Ranks.NUMERALS = { "I", "II", "III" }
Ranks.DIVISION = 100 -- points par division
Ranks.DIVISIONS = 3 -- divisions par rang, sauf Divin
Ranks.WIN = 28
Ranks.LOSS = 20
Ranks.MAX_BONUS = 10 -- battre plus fort que soi rapporte plus, perdre contre plus faible coûte plus
Ranks.GAP = 300 -- l'écart de points qui donne tout ce bonus
Ranks.TOP = 3
Ranks.MODES = { ["1V1"] = 1, ["2V2"] = 2 } :: { [string]: number } -- joueurs par équipe
-- stylua: ignore end

-- Les points à partir desquels on est Divin, et donc candidat au top 3
Ranks.DIVINE = (#Ranks.TIERS - 1) * Ranks.DIVISIONS * Ranks.DIVISION

function Ranks.of(points: number): Rank
	local step = math.floor(points / Ranks.DIVISION)
	local index = math.min(#Ranks.TIERS, step // Ranks.DIVISIONS + 1)
	local tier = Ranks.TIERS[index]
	if index == #Ranks.TIERS then
		return { Tier = tier, Index = index, Division = 0, Name = tier.Name, Progress = 1, Missing = 0 }
	end
	local division = Ranks.DIVISIONS - step % Ranks.DIVISIONS
	local inside = points % Ranks.DIVISION
	return {
		Tier = tier,
		Index = index,
		Division = division,
		Name = `{tier.Name} {Ranks.NUMERALS[division]}`,
		Progress = inside / Ranks.DIVISION,
		Missing = Ranks.DIVISION - inside,
	}
end

-- Le nom affiché : « TOP 2 » pour les trois meilleurs Divins, sinon le rang.
function Ranks.title(points: number, place: number?): string
	return if place then `TOP {place}` else Ranks.of(points).Name
end

-- Le nouveau total après un match. `enemy` : la moyenne des points de l'équipe d'en face.
function Ranks.after(points: number, enemy: number, won: boolean): number
	local bonus = math.clamp((enemy - points) / Ranks.GAP, -1, 1) * Ranks.MAX_BONUS
	local change = if won then Ranks.WIN + bonus else bonus - Ranks.LOSS
	return math.max(0, points + math.round(change))
end

-- Les meilleurs Divins, du premier au dernier.
function Ranks.top(scores: { Score }): { Score }
	local divine: { Score } = {}
	for _, score in scores do
		if score.Points >= Ranks.DIVINE then
			table.insert(divine, score)
		end
	end
	table.sort(divine, function(a: Score, b: Score): boolean
		return if a.Points == b.Points then a.Id < b.Id else a.Points > b.Points
	end)
	return table.move(divine, 1, math.min(Ranks.TOP, #divine), 1, {})
end

-- L'écart de points accepté grandit avec l'attente : mieux vaut un match un peu déséquilibré que pas de match.
function Ranks.tolerance(waited: number): number
	return 150 + waited * 30
end

-- Cherche deux équipes complètes, en partant de ceux qui attendent depuis le plus longtemps.
-- Un groupe reste toujours dans la même équipe.
function Ranks.pickTeams<T>(queue: { Entry<T> }, teamSize: number, now: number): { { Entry<T> } }?
	local waiting = table.clone(queue)
	table.sort(waiting, function(a, b)
		return a.Since < b.Since
	end)
	for _, first in waiting do
		local others: { Entry<T> } = {}
		for _, entry in waiting do
			local gap = math.abs(entry.Points - first.Points)
			if entry ~= first and gap <= Ranks.tolerance(now - math.min(entry.Since, first.Since)) then
				table.insert(others, entry)
			end
		end
		-- D'abord les plus proches en points. Si ça ne tombe pas juste, d'abord les plus gros groupes.
		for _, bySize in { false, true } do
			table.sort(others, function(a, b)
				if bySize and #a.Members ~= #b.Members then
					return #a.Members > #b.Members
				end
				return math.abs(a.Points - first.Points) < math.abs(b.Points - first.Points)
			end)
			local teams: { { Entry<T> } } = { { first }, {} }
			local counts = { #first.Members, 0 }
			for _, entry in others do
				for team = 2, 1, -1 do
					if counts[team] + #entry.Members <= teamSize then
						table.insert(teams[team], entry)
						counts[team] += #entry.Members
						break
					end
				end
			end
			if counts[1] == teamSize and counts[2] == teamSize then
				return teams
			end
		end
	end
	return nil
end

-- La map la plus votée. En cas d'égalité, `pick` (0 à 1) choisit.
function Ranks.winner(maps: { string }, votes: { [string]: number }, pick: number): string
	local best, leaders = 0, {}
	for _, map in maps do
		local count = votes[map] or 0
		if count > best then
			best, leaders = count, { map }
		elseif count == best then
			table.insert(leaders, map)
		end
	end
	return leaders[math.min(#leaders, 1 + math.floor(pick * #leaders))]
end

return Ranks
