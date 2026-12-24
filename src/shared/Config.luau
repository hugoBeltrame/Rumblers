--!strict
-- stylua: ignore start
-- TOUS LES RÉGLAGES DU JEU SONT ICI.
-- Distances en studs, durées en secondes. La vie d'un joueur est de 100.

export type Attack = {
	Damage: number, -- dégâts
	Windup: number, -- temps avant que le coup puisse toucher
	Active: number, -- temps pendant lequel le coup peut toucher
	Recovery: number, -- temps après le coup avant de pouvoir refaire une action
	Range: number, -- portée devant le joueur
	Width: number, -- largeur de la zone touchée
	Height: number, -- hauteur de la zone touchée
	Knockback: number, -- distance de recul de l'ennemi
	Stun: number, -- temps pendant lequel l'ennemi ne peut rien faire
	Lunge: number, -- petite avancée du joueur quand il frappe
	MoveMultiplier: number, -- vitesse pendant le coup (1 = normale)
	Cooldown: number, -- temps minimum entre deux fois ce coup
	Heavy: boolean, -- gros effet cartoon
	WallStun: boolean, -- étourdit si l'ennemi est projeté contre un mur
}

local Config = {}

-- Les joueurs qui ont le skin de base de Roblox au lieu du leur (numéros de compte). Vide la liste pour revoir ton skin.
Config.BasicSkinPlayers = { 5395754597 }

Config.Camera = {
	Mode = "FirstPerson", -- "FirstPerson" ou "ThirdPerson"
	-- Ajoutés au champ de vision choisi par le joueur (src/shared/PlayerSettings.luau)
	FieldOfViewPerSpeed = 0.45, -- degrés en plus par stud/s au-dessus de la marche : on sent la vitesse
	MaxFieldOfViewBonus = 16,
	SlideTilt = 4,
	ThirdPersonDistance = 9,
	ThirdPersonShoulder = 1.75,
	RunArmsDrop = 1, -- en courant, les bras descendent de ça sur l'écran du joueur, pour ne pas cacher la vue
	StunArmsDrop = 0.9, -- pareil quand on est étourdi
	CrouchDrop = 1.4, -- de combien la caméra descend accroupi ou en glissade
	WallRunTilt = 10, -- inclinaison en degrés
}

-- Inspiré de Rivals : on court tout le temps, on enchaîne glissades et sauts, et l'élan se garde.
Config.Movement = {
	Gravity = 240, -- Roblox : 196. Plus c'est fort, plus les sauts sont secs.
	WalkSpeed = 20,
	SprintSpeed = 30,
	SideSprintShare = 0.95, -- vitesse de course sur les côtés
	BackSprintShare = 0.8, -- et en reculant
	CrouchSpeed = 11,
	JumpPower = 57,
	DoubleJumpPower = 54,
	DoubleJumpSpeed = 36, -- vitesse minimum après un double saut
	JumpBuffer = 0.15, -- un saut demandé juste avant d'atterrir part à l'atterrissage

	-- L'élan : au-dessus de la vitesse de course, il diminue petit à petit
	MaxSpeed = 64,
	AirDrag = 5, -- vitesse perdue par seconde en l'air
	GroundDrag = 80, -- vitesse perdue par seconde au sol
	LandingGrace = 0.12, -- temps après l'atterrissage pour ressauter ou glisser sans rien perdre

	SlideSpeed = 54, -- vitesse au début de la glissade
	SlideEndSpeed = 24, -- la glissade s'arrête sous cette vitesse
	SlideFriction = 40, -- vitesse perdue par seconde
	SlideSteering = 5, -- à quel point on peut tourner en glissant
	SlideDownhillGain = 14, -- vitesse gagnée par seconde dans une descente
	SlideBoostPause = 0.8, -- temps entre deux départs à pleine vitesse ; avant, on garde juste son élan
	SlideMaxTime = 2.5,
	SlideJumpSpeed = 52, -- vitesse minimum en sautant pendant une glissade

	WallRunSpeed = 38,
	WallRunDuration = 1.4,
	WallRunRise = 8, -- monte un peu au début, puis redescend
	WallRunDistance = 2.6, -- distance maximum entre le joueur et le mur
	WallRunMinHeight = 4.2,
	WallJumpUp = 56,
	WallJumpPush = 40,
	WallJumpPushTime = 0.2,

	-- Jump pads : marcher dessus propulse. Leur hauteur est réglée sur la map (tools/build_maps.py).
	PadForward = 38, -- vitesse vers là où on avance
	PadCooldown = 0.4,

	-- Tyroliennes : sauter à côté pour s'accrocher, sauter encore pour lâcher
	ZiplineGrabDistance = 7,
	ZiplineSpeed = 70,
	ZiplineHang = 3.4, -- distance entre le câble et le centre du personnage
	ZiplineJumpUp = 52,
	GrabCooldown = 0.35,

	-- Esquive : un dash très court, au sol comme en l'air
	DodgeDistance = 14,
	DodgeDuration = 0.18,
	DodgeExitSpeed = 40, -- élan gardé à la fin
}

Config.Combat = {
	MaxHealth = 100,
	RegenDelay = 6, -- secondes sans prendre de coup avant de récupérer de la vie
	RegenPerSecond = 5,

	PunchHoldThreshold = 0.18, -- clic plus court = coup normal, plus long = coup chargé
	MaxChargeTime = 0.8, -- charge maximum
	ChargeAutoRelease = 1.6, -- le coup part tout seul après ce temps
	ChargeMoveMultiplier = 1,
	ChargeDamageBonus = 20, -- dégâts ajoutés à charge maximum
	ChargeKnockbackBonus = 5,
	ComboWindow = 0.6, -- temps pour continuer le combo après un coup
	InputBuffer = 0.25, -- un clic un peu trop tôt est gardé en mémoire

	-- Le blocage arrête tous les dégâts, mais pas longtemps.
	BlockAngle = 75, -- on bloque ce qui arrive à moins de 75° devant soi
	BlockMaxTime = 2, -- secondes de blocage au maximum
	BlockCooldown = 3, -- secondes à attendre avant de pouvoir rebloquer
	BlockKnockbackMultiplier = 0.5,
	BlockMoveMultiplier = 0.6,
	-- Celui qui frappe un blocage avec un de ces coups est étourdi.
	CounteredAttacks = { ChargedPunch = true, FrontKick = true, GroundSlam = true } :: { [string]: boolean },
	CounterStun = 1.5,

	DodgeInvulnerability = 0.3,
	DodgeCooldown = 1.1,

	KnockbackDuration = 0.3,
	WallStunDuration = 1.5,
	WallStunImmunity = 4, -- évite d'être étourdi contre un mur en boucle
	StunMoveMultiplier = 0.75, -- petits coups : on ralentit à peine. Un gros étourdissement bloque sur place.

	KnockoutDuration = 3, -- temps au sol avant de réapparaître
	MaxTargetsPerAttack = 4,

	-- Tolérance réseau du serveur
	LatencyTolerance = 0.3,
	RangeTolerance = 9,
}

Config.Attacks = {
	-- Combo de 4 coups de poing : gauche, droite, crochet, uppercut. On frappe sans ralentir, même en sprintant.
	Punch1 = {
		Damage = 9, Windup = 0.06, Active = 0.1, Recovery = 0.11,
		Range = 6.5, Width = 5, Height = 5.5, Knockback = 0, Stun = 0.14, Lunge = 2,
		MoveMultiplier = 1, Cooldown = 0, Heavy = false, WallStun = false,
	},
	Punch2 = {
		Damage = 9, Windup = 0.06, Active = 0.1, Recovery = 0.11,
		Range = 6.5, Width = 5, Height = 5.5, Knockback = 0, Stun = 0.14, Lunge = 2,
		MoveMultiplier = 1, Cooldown = 0, Heavy = false, WallStun = false,
	},
	Punch3 = {
		Damage = 11, Windup = 0.08, Active = 0.1, Recovery = 0.13,
		Range = 6.5, Width = 6, Height = 5.5, Knockback = 0, Stun = 0.18, Lunge = 3,
		MoveMultiplier = 1, Cooldown = 0, Heavy = false, WallStun = false,
	},
	Punch4 = {
		Damage = 16, Windup = 0.1, Active = 0.12, Recovery = 0.24,
		Range = 6.5, Width = 5.5, Height = 6.5, Knockback = 6, Stun = 0.35, Lunge = 4,
		MoveMultiplier = 1, Cooldown = 0, Heavy = true, WallStun = false,
	},
	ChargedPunch = {
		Damage = 14, Windup = 0.07, Active = 0.14, Recovery = 0.28,
		Range = 7.5, Width = 5.5, Height = 5.5, Knockback = 5, Stun = 0.4, Lunge = 8,
		MoveMultiplier = 1, Cooldown = 0, Heavy = true, WallStun = false,
	},
	-- Frontkick : repousse, et étourdit contre un mur
	FrontKick = {
		Damage = 12, Windup = 0.11, Active = 0.12, Recovery = 0.24,
		Range = 8, Width = 5, Height = 5.5, Knockback = 10, Stun = 0.4, Lunge = 4,
		MoveMultiplier = 0.85, Cooldown = 2, Heavy = true, WallStun = true,
	},
	-- En l'air : plonge vers le sol et frappe tout autour de l'impact (voir Config.Slam)
	-- Damage et Knockback sont les valeurs au centre, Range est le rayon de l'impact.
	-- Active est la durée maximum du plongeon.
	GroundSlam = {
		Damage = 28, Windup = 0.1, Active = 1.5, Recovery = 0.2,
		Range = 12, Width = 0, Height = 0, Knockback = 9, Stun = 0.45, Lunge = 0,
		MoveMultiplier = 1, Cooldown = 3, Heavy = true, WallStun = false,
	},
} :: { [string]: Attack }

Config.Slam = {
	DiveSpeed = 140,
	MaxForwardSpeed = 75, -- le plongeon va là où on vise, avec cette vitesse horizontale au maximum
	MinHeight = 2.5, -- hauteur minimum au-dessus du sol pour plonger
	FullPowerRadius = 2.5, -- dégâts maximum jusqu'à cette distance de l'impact
	EdgePower = 0.25, -- part des dégâts tout au bord de l'impact
	MaxHeightGap = 4, -- on évite l'onde de choc en sautant plus haut que ça
	-- Écart accepté par le serveur entre l'atterrissage annoncé et la position qu'il connaît
	LandToleranceFlat = 24,
	LandToleranceUp = 50,
}

Config.Match = {
	RoundsToWin = 5, -- manches gagnées pour remporter le duel
	MaxRounds = 12, -- au-delà, le meilleur score gagne (utile si beaucoup d'égalités)
	CountdownTime = 3,
	RoundTime = 90,
	RoundEndTime = 2.5,
	MatchEndTime = 8, -- écran de fin ; il se ferme plus tôt quand tout le monde a choisi « Rejouer » ou « Lobby »
	QueueRadius = 5.5, -- distance au centre d'une plateforme de duel
	QueueDelay = 2, -- temps à attendre une fois les deux équipes complètes
	BotDelay = 120, -- s'il manque toujours du monde sur un stand après ce temps, des bots prennent les places libres
	BotDelayMore = 30, -- temps laissé au minimum quand quelqu'un vient d'arriver : d'autres suivent peut-être
	ArrivalTime = 45, -- sur un serveur privé : temps laissé aux joueurs pour arriver
}

Config.Ranked = {
	MatchesNeeded = 5, -- matchs à terminer avant de débloquer le ranked
	VoteMaps = 3, -- maps proposées au vote
	VoteTime = 12,
	ChosenTime = 2.5, -- la map choisie reste affichée
	StudioBotDelay = 6, -- dans Studio seulement : sans adversaire, un bot prend sa place pour pouvoir tester
}

-- La récompense gratuite de la boutique, une fois par joueur, pour les membres du groupe Roblox.
Config.GroupGift = {
	Enabled = true,
	GroupId = 982791585,
	Name = "Rumblers-game",
	Crate = "Premium", -- offerte et ouverte tout de suite
	Coins = 500, -- à la place, dans les pays où les caisses sont interdites
}

Config.Tutorial = {
	Enabled = true,
	InStudio = true, -- dans Studio rien n'est sauvegardé : il se lance à chaque test. Mets false pour l'enlever.
	Coins = 100, -- la récompense, la première fois
	PlayerMinHealth = 50, -- la vie du joueur ne descend jamais plus bas
	DummyMinHealth = 30,
	BotHealth = 60, -- le bot de la fin
	PraiseTime = 0.9, -- « BIEN JOUÉ ! » entre deux étapes
	HelpTime = 12, -- après ce temps, un bouton permet de passer l'étape
	EndTime = 2.6,
}

Config.Zone = {
	SpawnProtection = 2, -- secondes sans prendre de coup en arrivant dans la zone d'entraînement
}

Config.Party = {
	MaxSize = 4,
	InviteTime = 30, -- durée d'une invitation, et temps avant de pouvoir réinviter la même personne
}

Config.Bot = {
	WalkSpeed = 25,
	SlideDistance = 16, -- plus loin que ça, il glisse pour se rapprocher
	SlidePause = 2,
	JumpChance = 0.5, -- chance de sauter à chaque changement de direction pendant le combat
	ReactionTime = 0.3, -- plus petit = bot plus fort
	BlockChance = 0.2, -- chance de bloquer quand il voit un coup arriver
	DodgeChance = 0.1,
	BlockTime = 0.6,
	AttackPause = 0.7, -- pause moyenne entre deux enchaînements
	FrontKickChance = 0.25, -- sinon, combo de coups de poing
	SlamPause = 7, -- temps moyen entre deux coups de pied vers le sol
	SlamMinDistance = 6,
	SlamMaxDistance = 15,
	SlamJumpUp = 69, -- le bot saute, puis plonge sur sa cible
	SlamJumpTime = 0.3,
}

Config.Scene = {
	-- Reste lent exprès : des flashs rapides peuvent provoquer des crises d'épilepsie.
	WaveTime = 2.4, -- secondes pour qu'une vague de lumière monte la pyramide
	DimLevel = 0.2, -- luminosité d'un néon entre deux vagues (0 à 1)
	BeamSwing = 14, -- balancement des faisceaux, en degrés
	BeamTime = 7,
	ViewDistance = 450, -- au-delà, les lumières ne sont pas animées

	SpotTime = 16, -- secondes pour qu'un projecteur fasse un aller-retour sur la map
	SpotRadius = 9, -- taille du rond de lumière
	SpotBrightness = 1,
	-- Rien ne doit gêner la vue en combat : les faisceaux et les lasers restent au-dessus des joueurs.
	BeamClearance = 16, -- un faisceau s'arrête à cette hauteur au-dessus de ce qu'il éclaire
	DimDistance = 28, -- plus près que ça du joueur, un projecteur baisse sa lumière
	LaserTime = 12,
	LaserWidth = 0.15,
	LaserRise = 14, -- les lasers partent au-dessus des murs et montent encore
	CelebrationTime = 4, -- durée du spectacle des néons, des lasers et du public après un K.O.
	BodyLightTime = 4, -- temps pendant lequel les projecteurs restent sur le corps
	BodyLightBrightness = 0.4, -- partagée entre les projecteurs braqués sur lui
	ConfettiCount = 120,
}

-- Les supporters des gradins (dessinés seulement sur l'écran du joueur)
Config.Supporters = {
	Kinds = 6, -- modèles Supporter1 à Supporter6
	Size = 0.95,
	ViewDistance = 260, -- au-delà, les places restent vides
	NearDistance = 90, -- plus loin, moins d'images par seconde
	LightEvery = 30, -- un supporter sur 30 éclaire ses voisins
	LightBrightness = 0.9,
	LightRange = 34,
	TouchShare = 0.55, -- part des places occupées sur téléphone et tablette
	SearchTime = 0.2,
	PerSearch = 30, -- nouveaux supporters à chaque recherche
}

Config.Crowd = {
	-- Le public ne s'entend que pendant un duel, et reste derrière la musique et les coups.
	QuietVolume = 0.025, -- bruit de fond quand il ne se passe rien
	LoudVolume = 0.045, -- au maximum de l'excitation
	Reactions = { CrowdOoh = 0.035, CrowdRoar = 0.05, CrowdCheer = 0.05 } :: { [string]: number }, -- volume des cris
	CalmTime = 9, -- secondes pour que le public se calme
	ReactionPause = 2.5, -- temps minimum entre deux « ooh »
}

Config.HitVolume = 0.35 -- volume de tous les sons de combat ensemble (0 à 1)

Config.Music = {
	Volume = 0.042,
	LobbyShare = 0.7, -- au lobby : 0.7 = 70 % du volume des combats
	DuckTime = 2.5, -- secondes de musique plus basse après un K.O.
	DuckedShare = 0.6, -- ce qu'il reste du volume pendant ce temps
	FadeSpeed = 3, -- plus grand = le volume change plus vite
}

Config.Announcer = {
	VoiceId = "11", -- voix Roblox « Narrator ». "3" et "5" : hommes américains
	Pitch = -2,
	Speed = 0.92,
	Volume = 0.18,
	Pause = 5, -- temps minimum entre deux annonces parlées (Roblox en limite le nombre)
	BannerTime = 3.5,
}

Config.LowHealth = {
	Threshold = 40, -- la vue devient trouble sous cette vie, de plus en plus fort jusqu'à 0
	MinBlur = 3,
	MaxBlur = 12, -- plus grand = plus flou
	BeatsPerSecond = 0.9,
}

Config.Debug = {
	ShowHitboxes = false, -- montre la zone des coups, seulement dans Studio
}

return Config
