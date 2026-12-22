--!strict
-- stylua: ignore start
-- TOUS LES RÉGLAGES DU JEU SONT ICI.
-- Distances en studs, durées en secondes. La vie d'un joueur est de 100.

export type Attack = {
	Damage: number, -- dégâts
	GuardDamage: number, -- ce que le coup enlève à la barre de garde s'il est bloqué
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

Config.Camera = {
	Mode = "FirstPerson", -- "FirstPerson" ou "ThirdPerson"
	-- Ajoutés au champ de vision choisi par le joueur (src/shared/PlayerSettings.luau)
	SprintFieldOfViewBonus = 8,
	SlideFieldOfViewBonus = 14,
	ThirdPersonDistance = 9,
	ThirdPersonShoulder = 1.75,
	CrouchDrop = 1.4, -- de combien la caméra descend accroupi ou en glissade
	WallRunTilt = 10, -- inclinaison en degrés
}

Config.Movement = {
	WalkSpeed = 18,
	SprintSpeed = 27,
	CrouchSpeed = 9,
	JumpPower = 50,

	SlideSpeed = 44, -- vitesse au début de la glissade
	SlideEndSpeed = 18,
	SlideDuration = 0.8,
	SlideCooldown = 0.5,

	WallRunSpeed = 30,
	WallRunDuration = 1.6,
	WallRunRise = 7, -- monte un peu au début, puis redescend
	WallRunDistance = 2.6, -- distance maximum entre le joueur et le mur
	WallRunMinHeight = 4.2,
	WallJumpUp = 48,
	WallJumpPush = 34,
	WallJumpPushTime = 0.3,

	-- Barres : sauter à côté en l'air pour s'accrocher et repartir plus haut
	BarGrabDistance = 5.5,
	BarSwingTime = 0.16,
	BarLaunchUp = 75,
	BarLaunchForward = 28,

	-- Tyroliennes : sauter à côté pour s'accrocher, sauter encore pour lâcher
	ZiplineGrabDistance = 7,
	ZiplineSpeed = 58,
	ZiplineHang = 3.4, -- distance entre le câble et le centre du personnage
	ZiplineJumpUp = 45,
	GrabCooldown = 0.35,

	DodgeDistance = 9,
	DodgeDuration = 0.22,
}

Config.Combat = {
	MaxHealth = 100,
	RegenDelay = 6, -- secondes sans prendre de coup avant de récupérer de la vie
	RegenPerSecond = 5,

	PunchHoldThreshold = 0.18, -- clic plus court = coup normal, plus long = coup chargé
	MaxChargeTime = 1, -- charge maximum
	ChargeAutoRelease = 1.6, -- le coup part tout seul après ce temps
	ChargeMoveMultiplier = 0.9, -- au-dessus de 0,75, on peut sprinter en chargeant
	ChargeDamageBonus = 20, -- dégâts ajoutés à charge maximum
	ChargeKnockbackBonus = 5,
	ComboWindow = 0.6, -- temps pour continuer le combo après un coup
	InputBuffer = 0.25, -- un clic un peu trop tôt est gardé en mémoire

	BlockAngle = 75, -- on bloque ce qui arrive à moins de 75° devant soi
	BlockDamageMultiplier = 0.15,
	BlockKnockbackMultiplier = 0.5,
	BlockMoveMultiplier = 0.5,
	MaxGuard = 100,
	GuardRegenDelay = 1.5,
	GuardRegenPerSecond = 25,
	GuardBreakStun = 1.2,

	DodgeInvulnerability = 0.3,
	DodgeCooldown = 1.1,

	KnockbackDuration = 0.3,
	WallStunDuration = 1.5,
	WallStunImmunity = 4, -- évite d'être étourdi contre un mur en boucle
	StunMoveMultiplier = 0.2,

	KnockoutDuration = 3, -- temps au sol avant de réapparaître
	MaxTargetsPerAttack = 4,

	-- Tolérance réseau du serveur
	LatencyTolerance = 0.3,
	RangeTolerance = 6,
}

Config.Attacks = {
	-- Combo de 4 coups de poing : gauche, droite, crochet, uppercut. On frappe sans ralentir, même en sprintant.
	Punch1 = {
		Damage = 6, GuardDamage = 10, Windup = 0.07, Active = 0.1, Recovery = 0.13,
		Range = 6, Width = 4.5, Height = 5, Knockback = 1, Stun = 0.25, Lunge = 1.5,
		MoveMultiplier = 1, Cooldown = 0, Heavy = false, WallStun = false,
	},
	Punch2 = {
		Damage = 6, GuardDamage = 10, Windup = 0.07, Active = 0.1, Recovery = 0.13,
		Range = 6, Width = 4.5, Height = 5, Knockback = 1, Stun = 0.25, Lunge = 1.5,
		MoveMultiplier = 1, Cooldown = 0, Heavy = false, WallStun = false,
	},
	Punch3 = {
		Damage = 8, GuardDamage = 14, Windup = 0.1, Active = 0.12, Recovery = 0.16,
		Range = 6, Width = 6, Height = 5, Knockback = 1.5, Stun = 0.32, Lunge = 2,
		MoveMultiplier = 1, Cooldown = 0, Heavy = false, WallStun = false,
	},
	Punch4 = {
		Damage = 12, GuardDamage = 22, Windup = 0.13, Active = 0.12, Recovery = 0.35,
		Range = 6, Width = 5, Height = 6.5, Knockback = 5, Stun = 0.45, Lunge = 2.5,
		MoveMultiplier = 1, Cooldown = 0, Heavy = true, WallStun = false,
	},
	ChargedPunch = {
		Damage = 12, GuardDamage = 45, Windup = 0.08, Active = 0.14, Recovery = 0.4,
		Range = 7, Width = 5, Height = 5.5, Knockback = 4, Stun = 0.5, Lunge = 5,
		MoveMultiplier = 1, Cooldown = 0, Heavy = true, WallStun = false,
	},
	-- Frontkick : repousse, et étourdit contre un mur
	FrontKick = {
		Damage = 8, GuardDamage = 35, Windup = 0.16, Active = 0.12, Recovery = 0.35,
		Range = 8, Width = 4.5, Height = 5, Knockback = 9, Stun = 0.4, Lunge = 2,
		MoveMultiplier = 0.35, Cooldown = 2.5, Heavy = true, WallStun = true,
	},
	-- En l'air : plonge vers le sol et frappe tout autour de l'impact (voir Config.Slam)
	-- Damage, GuardDamage et Knockback sont les valeurs au centre, Range est le rayon de l'impact.
	-- Active est la durée maximum du plongeon.
	GroundSlam = {
		Damage = 28, GuardDamage = 50, Windup = 0.14, Active = 1.5, Recovery = 0.35,
		Range = 12, Width = 0, Height = 0, Knockback = 9, Stun = 0.45, Lunge = 0,
		MoveMultiplier = 0.4, Cooldown = 3, Heavy = true, WallStun = false,
	},
} :: { [string]: Attack }

Config.Slam = {
	DiveSpeed = 110,
	MaxForwardSpeed = 60, -- le plongeon va là où on vise, avec cette vitesse horizontale au maximum
	MinHeight = 2.5, -- hauteur minimum au-dessus du sol pour plonger
	FullPowerRadius = 2.5, -- dégâts maximum jusqu'à cette distance de l'impact
	EdgePower = 0.25, -- part des dégâts tout au bord de l'impact
	MaxHeightGap = 4, -- on évite l'onde de choc en sautant plus haut que ça
	-- Écart accepté par le serveur entre l'atterrissage annoncé et la position qu'il connaît
	LandToleranceFlat = 18,
	LandToleranceUp = 40,
}

Config.Match = {
	RoundsToWin = 5, -- manches gagnées pour remporter le duel
	MaxRounds = 12, -- au-delà, le meilleur score gagne (utile si beaucoup d'égalités)
	CountdownTime = 3,
	RoundTime = 90,
	RoundEndTime = 2.5,
	MatchEndTime = 5,
	QueueRadius = 5.5, -- distance au centre d'une plateforme de duel
	QueueDelay = 2, -- temps à attendre une fois les deux équipes complètes
}

Config.Zone = {
	SpawnProtection = 2, -- secondes sans prendre de coup en arrivant dans la zone d'entraînement
}

Config.Party = {
	MaxSize = 4,
	InviteTime = 30, -- durée d'une invitation, et temps avant de pouvoir réinviter la même personne
}

Config.Bot = {
	WalkSpeed = 19,
	ReactionTime = 0.22, -- plus petit = bot plus fort
	BlockChance = 0.45, -- chance de bloquer quand il voit un coup arriver
	DodgeChance = 0.2,
	BlockTime = 0.6,
	AttackPause = 0.45, -- pause moyenne entre deux enchaînements
	FrontKickChance = 0.25, -- sinon, combo de coups de poing
	SlamPause = 7, -- temps moyen entre deux coups de pied vers le sol
	SlamMinDistance = 6,
	SlamMaxDistance = 15,
	SlamJumpUp = 62, -- le bot saute, puis plonge sur sa cible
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
	SpotBrightness = 2.2,
	-- Rien ne doit gêner la vue en combat : les faisceaux et les lasers restent au-dessus des joueurs.
	BeamClearance = 16, -- un faisceau s'arrête à cette hauteur au-dessus de ce qu'il éclaire
	DimDistance = 28, -- plus près que ça du joueur, un projecteur baisse sa lumière
	LaserTime = 12,
	LaserWidth = 0.15,
	LaserRise = 14, -- les lasers partent au-dessus des murs et montent encore
	CelebrationTime = 4, -- durée du spectacle des néons, des lasers et du public après un K.O.
	BodyLightTime = 11, -- temps pendant lequel les projecteurs restent sur le corps
	BodyLightBrightness = 7, -- partagée entre les projecteurs braqués sur lui
	ConfettiCount = 120,
	JumpHeight = 2.2, -- le public saute au K.O.
}

Config.Crowd = {
	LobbyVolume = 0.08,
	QuietVolume = 0.18, -- bruit de fond quand il ne se passe rien
	LoudVolume = 0.6, -- au maximum de l'excitation
	CalmTime = 9, -- secondes pour que le public se calme
	ReactionPause = 2.5, -- temps minimum entre deux « ooh »
}

Config.Music = {
	Volume = 0.35,
	DuckTime = 4.5, -- secondes de musique plus basse après un K.O.
	DuckedShare = 0.35, -- ce qu'il reste du volume pendant ce temps
	FadeSpeed = 3, -- plus grand = le volume change plus vite
}

Config.Announcer = {
	VoiceId = "11", -- voix Roblox « Narrator ». "3" et "5" : hommes américains
	Pitch = -2,
	Speed = 0.92,
	Volume = 1.4,
	Pause = 5, -- temps minimum entre deux annonces parlées (Roblox en limite le nombre)
	BannerTime = 3.5,
}

Config.Debug = {
	ShowHitboxes = true, -- montre la zone des coups, seulement dans Studio
}

return Config
