--!strict
-- LE SEUL ENDROIT OÙ METTRE LES SONS.
-- Colle le numéro d'un son Roblox à la place du 0. Tant qu'il vaut 0, le son est simplement ignoré.

local SoundIds = {
	Swing = 0, -- coup dans le vide
	HeavySwing = 0,
	Light = 0, -- coup normal qui touche
	Heavy = 0, -- gros coup qui touche
	Blocked = 0,
	GuardBreak = 0,
	Dodged = 0,
	WallStun = 0,
	KO = 0,
	Jump = 0,
	Slide = 0,
	Bar = 0,
	Zipline = 0,
	Countdown = 0,
	RoundStart = 0,
	Victory = 0,
	Defeat = 0,
}

return SoundIds :: { [string]: number }
