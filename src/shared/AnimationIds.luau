--!strict
-- LE SEUL ENDROIT OÙ METTRE LES ANIMATIONS.
-- Quand une animation Blender est publiée sur Roblox, colle son numéro ici à la place du 0.
-- Tant que le numéro vaut 0, le jeu marche quand même, sans cette animation.
-- La vitesse des coups s'adapte toute seule à la durée réglée dans Config.luau.

local AnimationIds = {
	-- Déplacements (animations en boucle)
	Idle = 0, -- garde, à l'arrêt
	Walk = 0,
	Run = 0,
	Fall = 0,
	CrouchIdle = 0,
	CrouchWalk = 0,
	Slide = 0,
	WallRunLeft = 0, -- mur à gauche
	WallRunRight = 0, -- mur à droite
	Zipline = 0, -- accroché à une tyrolienne

	-- Déplacements (jouées une fois)
	Jump = 0,
	DoubleJump = 0,
	WallJump = 0,
	BarSwing = 0, -- s'accroche à une barre et se propulse
	DodgeForward = 0,
	DodgeBack = 0,
	DodgeLeft = 0,
	DodgeRight = 0,

	-- Attaques. Les poings se donnent aussi en courant : n'animer que le haut du corps.
	Punch1 = 0,
	Punch2 = 0,
	Punch3 = 0,
	Punch4 = 0,
	ChargeHold = 0, -- en boucle pendant la charge
	ChargedPunch = 0,
	FrontKick = 0,
	GroundSlam = 0, -- coup de pied vers le sol : pose tenue pendant la chute, en boucle
	GroundSlamLand = 0, -- l'impact au sol

	-- Défense et réactions
	BlockHold = 0, -- en boucle
	BlockHit = 0,
	GuardBreak = 0,
	HitLight = 0,
	HitHeavy = 0,
	Knockback = 0,
	WallStun = 0,
	KO = 0, -- sans cette animation, le personnage tombe simplement au sol
}

return AnimationIds :: { [string]: number }
