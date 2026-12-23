-- Les règles du mode ranked. Elles utilisent Color3 : à coller dans la barre de commandes de Studio.
local Shared = game.ReplicatedStorage.Shared
local Maps = require(Shared.Maps)
local Parties = require(Shared.Parties)
local Ranks = require(Shared.Ranks)

-- Les rangs
assert(Ranks.of(0).Name == "Bronze III")
assert(Ranks.of(299).Name == "Bronze I" and Ranks.of(299).Missing == 1)
assert(Ranks.of(300).Name == "Argent III")
assert(Ranks.of(Ranks.DIVINE - 1).Name == "Légende I")
assert(Ranks.of(Ranks.DIVINE).Name == "Divin" and Ranks.of(9999).Name == "Divin")
assert(Ranks.title(2500, 2) == "TOP 2" and Ranks.title(350, nil) == "Argent III")

-- Les points : jamais sous zéro, et battre plus fort que soi rapporte plus
assert(Ranks.after(0, 0, false) == 0)
assert(Ranks.after(500, 500, true) == 528 and Ranks.after(500, 500, false) == 480)
assert(Ranks.after(500, 900, true) == 538 and Ranks.after(500, 0, true) == 518)
assert(Ranks.after(500, 900, false) == 490 and Ranks.after(500, 0, false) == 470)

-- Le top 3 : seulement des Divins, les meilleurs d'abord
local top = Ranks.top({
	{ Id = 1, Name = "a", Points = 2099 },
	{ Id = 2, Name = "b", Points = 2200 },
	{ Id = 3, Name = "c", Points = 2600 },
	{ Id = 4, Name = "d", Points = 2100 },
	{ Id = 5, Name = "e", Points = 2300 },
})
assert(#top == 3 and top[1].Id == 3 and top[2].Id == 5 and top[3].Id == 2)

-- La file d'attente
local function entry(names, points, since)
	return { Members = names, Points = points, Since = since }
end
local function names(team)
	local all = {}
	for _, group in team do
		for _, name in group.Members do
			table.insert(all, name)
		end
	end
	table.sort(all)
	return table.concat(all, " ")
end
assert(Ranks.pickTeams({}, 1, 0) == nil)
assert(Ranks.pickTeams({ entry({ "a" }, 0, 0) }, 1, 100) == nil)
assert(Ranks.pickTeams({ entry({ "a" }, 0, 0), entry({ "b" }, 600, 0) }, 1, 5) == nil, "trop d'écart")
assert(Ranks.pickTeams({ entry({ "a" }, 0, 0), entry({ "b" }, 600, 0) }, 1, 15), "l'écart accepté grandit")
local teams = Ranks.pickTeams({ entry({ "a" }, 500, 0), entry({ "b" }, 400, 1), entry({ "c" }, 510, 2) }, 1, 3)
assert(names(teams[1]) == "a" and names(teams[2]) == "c", "le plus proche en points")
teams = Ranks.pickTeams({ entry({ "a" }, 0, 0), entry({ "b", "c" }, 0, 1), entry({ "d" }, 0, 2) }, 2, 3)
assert(names(teams[1]) == "a d" and names(teams[2]) == "b c", "un groupe reste ensemble")
assert(Ranks.pickTeams({ entry({ "a", "b" }, 0, 0), entry({ "c" }, 0, 0) }, 2, 9) == nil)

-- Le vote
assert(Ranks.winner({ "x", "y", "z" }, { y = 2, z = 1 }, 0.99) == "y")
assert(Ranks.winner({ "x", "y" }, {}, 0) == "x" and Ranks.winner({ "x", "y" }, {}, 0.999) == "y")
assert(Ranks.winner({ "x", "y", "z" }, { x = 1, z = 1 }, 1) == "z")

-- Chaque map a son nom
for _, map in game.ServerStorage.Arenes:GetChildren() do
	assert(Maps[map.Name], map.Name .. " : absente de Maps.luau")
end

-- Un groupe refait après un match
local parties = Parties.new()
parties:restore({ 7, 8 })
assert(parties:isLeader(7) and #parties:members(8) == 2)
parties:restore({ 7, 8, 9 })
assert(#parties:members(9) == 3 and parties:isLeader(7))
print("tests ranked : tout est bon")
