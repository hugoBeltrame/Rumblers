--!strict
-- LE SEUL ENDROIT OÙ METTRE LES SONS.
-- Colle le numéro d'un son Roblox à la place du 0. Tant qu'il vaut 0, le son est simplement ignoré.

local SoundIds = {
	-- Tous les sons de combat, dans un seul fichier : sons/coups.ogg (fabriqué par tools/build_sounds.py).
	Bank = 0,

	-- Pour remplacer un de ces sons par un autre, mets son numéro ici.
	Swing = 0, -- coup dans le vide
	HeavySwing = 0,
	KickSwing = 0, -- frontkick dans le vide
	SlamDive = 0, -- départ du coup de pied vers le sol
	Light = 0, -- coup normal qui touche
	Heavy = 0, -- gros coup qui touche
	Blocked = 0,
	Countered = 0, -- gros coup arrêté par un blocage
	Slam = 0, -- impact du coup de pied vers le sol
	Dodged = 0,
	WallStun = 0,
	KO = 0,
	Jump = 0,
	Slide = 0,
	JumpPad = 0,
	Zipline = 0,
	Countdown = 0,
	RoundStart = 0,
	Victory = 0,
	Defeat = 0,

	-- Le public du stade (fichiers prêts dans le dossier `sons/`)
	CrowdLoop = 97952809026409, -- bruit de fond, en boucle : sons/stade_ambiance.ogg
	CrowdOoh = 95083602100450, -- gros coup, mur, début de manche : sons/stade_ooh.ogg
	CrowdRoar = 71016050382605, -- K.O. : sons/stade_cri_ko.ogg
	CrowdCheer = 138096650076212, -- fin du duel : sons/stade_victoire.ogg

	-- La musique de combat. On peut en ajouter (Music2, Music3...) : le jeu en tire une au hasard par duel.
	Music1 = 86292588456935, -- « Brute Force » : sons/musique_combat.mp3
}

return SoundIds :: { [string]: number }
