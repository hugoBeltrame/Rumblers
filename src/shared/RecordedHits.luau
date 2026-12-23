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
-- L'air fendu par un coup dans le vide
local AIR_1 = { Id = 9120711836, Region = NumberRange.new(0.3, 0.72) }
local AIR_2 = { Id = 9120714219, Region = NumberRange.new(0.37, 0.8) }
local AIR_3 = { Id = 9120711313, Region = NumberRange.new(0.41, 0.85) }
local AIR_4 = { Id = 9120716870, Region = NumberRange.new(0.35, 0.8) }

-- Déplacements, manches et menus
local SWISH = { Id = 9118159730, Region = NumberRange.new(0.05, 0.3) }
local SWISH_2 = { Id = 9118159730, Region = NumberRange.new(0.42, 0.7) }
local SCRAPE = { Id = 9119197706, Region = NumberRange.new(0.15, 0.7) }
local WHIRR = { Id = 9125772217, Region = NumberRange.new(0.35, 1.2) }
local BEEP = { Id = 9117060548, Region = NumberRange.new(0, 0.33) }
local BLIP = { Id = 9117060548, Region = NumberRange.new(0, 0.08) }
local BELL = { Id = 9113584300, Region = NumberRange.new(0.04, 0.95) }
local BELLS = { Id = 9113584435, Region = NumberRange.new(0, 2.4) }
local STEP_1 = { Id = 9113513536, Region = NumberRange.new(0, 0.12) }
local STEP_2 = { Id = 9113513576, Region = NumberRange.new(0, 0.12) }

-- Les oiseaux de l'étourdissement
local CHIRPS = { Id = 9113239097, Region = NumberRange.new(0.4, 2.9) }

local AIR_VOLUME = 1 / 6 -- les coups dans le vide restent discrets

local function take(source: { Id: number, Region: NumberRange }, volume: number, speed: number): Take
	return { Id = source.Id, Region = source.Region, Volume = volume, Speed = speed }
end

local RecordedHits: { [string]: { Take } } = {
	Swing = {
		take(AIR_1, AIR_VOLUME, 1.5),
		take(AIR_2, AIR_VOLUME, 1.5),
		take(AIR_3, AIR_VOLUME, 1.5),
		take(AIR_4, AIR_VOLUME, 1.5),
	},
	HeavySwing = { take(AIR_1, 1.3 * AIR_VOLUME, 1.1), take(AIR_3, 1.3 * AIR_VOLUME, 1.1) },
	KickSwing = { take(AIR_2, 1.3 * AIR_VOLUME, 1), take(AIR_4, 1.3 * AIR_VOLUME, 1) },
	SlamDive = { take(AIR_3, 1.4 * AIR_VOLUME, 0.8), take(AIR_4, 1.4 * AIR_VOLUME, 0.8) },
	Light = { take(GLOVE_1, 1, 1.05), take(GLOVE_2, 1.1, 1.1), take(GLOVE_3, 1.1, 1.1), take(CHIN, 1.1, 1.05) },
	Heavy = { take(THUMP, 0.9, 1), take(THUMP, 0.9, 0.85) },
	Blocked = { take(GLOVE_3, 0.7, 0.75) },
	Countered = { take(THUMP, 0.9, 1.2) },
	WallStun = { take(FALL, 0.9, 1) },
	Stunned = { take(CHIRPS, 0.6, 1.7) },
	Slam = { take(BOOM, 1, 1.15) },
	KO = { take(BOOM_2, 1, 1.1) },
	Dodged = { take(SWISH, 0.9, 1.2) },
	Jump = { take(SWISH_2, 0.35, 1.1) },
	Slide = { take(SCRAPE, 0.4, 0.9) },
	JumpPad = { take(WHIRR, 0.35, 2.2), take(WHIRR, 0.35, 2) },
	Zipline = { take(WHIRR, 0.4, 1.2) },
	Step = { take(STEP_1, 0.12, 0.7), take(STEP_2, 0.12, 0.7) },
	Countdown = { take(BEEP, 0.6, 1) },
	RoundStart = { take(BELL, 0.45, 1) },
	Victory = { take(BELLS, 0.45, 1) },
	Defeat = { take(BOOM, 0.6, 0.7) },
	MenuHover = { take(BLIP, 0.15, 1.9) },
	MenuClick = { take(BLIP, 0.4, 1.3) },
	MenuOpen = { take(SWISH_2, 0.6, 1.4) },
	MenuClose = { take(SWISH, 0.5, 1) },
}

return RecordedHits
