--!strict
-- De vrais coups enregistrés, de la bibliothèque officielle de Roblox (Pro Sound Effects), gratuits dans les jeux Roblox.
-- Region : la partie du fichier à jouer. Speed : plus petit = plus grave.

export type Take = { Id: number, Region: NumberRange, Volume: number, Speed: number }

local GLOVE_1 = { Id = 9113506504, Region = NumberRange.new(0.36, 0.7) }
local GLOVE_2 = { Id = 9113513576, Region = NumberRange.new(0, 0.45) }
local GLOVE_3 = { Id = 9113513536, Region = NumberRange.new(0, 0.42) }
local CHIN = { Id = 9113522776, Region = NumberRange.new(0, 0.4) }
local THUMP = { Id = 9113524242, Region = NumberRange.new(0.27, 0.6) }
local FALL = { Id = 9113524242, Region = NumberRange.new(0.79, 1.4) }
local BOOM = { Id = 9125484526, Region = NumberRange.new(0.03, 2.2) }
local BOOM_2 = { Id = 9125484367, Region = NumberRange.new(0.02, 2.4) }

local function take(source: { Id: number, Region: NumberRange }, volume: number, speed: number): Take
	return { Id = source.Id, Region = source.Region, Volume = volume, Speed = speed }
end

local RecordedHits: { [string]: { Take } } = {
	Light = { take(GLOVE_1, 1, 1.05), take(GLOVE_2, 1.1, 1.1), take(GLOVE_3, 1.1, 1.1), take(CHIN, 1.1, 1.05) },
	Heavy = { take(THUMP, 0.9, 1), take(THUMP, 0.9, 0.85) },
	Blocked = { take(GLOVE_3, 0.7, 0.75) },
	GuardBreak = { take(THUMP, 0.9, 1.2) },
	WallStun = { take(FALL, 0.9, 1) },
	Slam = { take(BOOM, 1, 1.15) },
	KO = { take(BOOM_2, 1, 1.1) },
}

return RecordedHits
