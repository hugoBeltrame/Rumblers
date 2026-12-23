--!strict
-- LE SEUL ENDROIT OÙ METTRE LES ANIMATIONS.
-- Quand une animation Blender est publiée sur Roblox, colle son numéro ici à la place du 0.
-- Tant que le numéro vaut 0, le jeu marche quand même, sans cette animation.
-- La vitesse des coups s'adapte toute seule à la durée réglée dans Config.luau.

local AnimationIds = {
	-- Déplacements (animations en boucle)
	Idle = 126374031574233, -- garde, à l'arrêt
	Walk = 0,
	Run = 122530911322287,
	Fall = 110520423162024,
	CrouchIdle = 0,
	CrouchWalk = 0,
	Slide = 126352456801961,
	WallRunLeft = 86905527456940, -- mur à gauche
	WallRunRight = 80696645047768, -- mur à droite
	Zipline = 0, -- accroché à une tyrolienne

	-- Déplacements (jouées une fois)
	Jump = 98205273351738,
	DoubleJump = 129698507446073,
	WallJump = 71842485919811,
	BarSwing = 0, -- s'accroche à une barre et se propulse
	DodgeForward = 0,
	DodgeBack = 0,
	DodgeLeft = 0,
	DodgeRight = 0,

	-- Attaques. Les poings se donnent aussi en courant : n'animer que le haut du corps.
	Punch1 = 89324269425875,
	Punch2 = 109955648098904,
	Punch3 = 72500889252776,
	Punch4 = 74243107759531,
	ChargeHold = 0, -- en boucle pendant la charge
	ChargedPunch = 0,
	FrontKick = 103086651680262,
	GroundSlam = 96638307663301, -- coup de pied vers le sol : pose tenue pendant la chute, en boucle
	GroundSlamLand = 139926496947253, -- l'impact au sol

	-- Inspection des gants (touche F), haut du corps seul. Les gants premium ont chacun la leur (voir Inspections.luau).
	Inspect = 104992167709478,
	InspectDragon = 115972367437456,
	InspectAnge = 133479256832813,
	InspectCristal = 115164943837968,

	-- Défense et réactions
	BlockHold = 71972532465592, -- en boucle
	BlockHit = 114121856487229,
	Countered = 0, -- étourdi parce que son gros coup a été bloqué
	HitLight = 0,
	HitHeavy = 0,
	Knockback = 0,
	WallStun = 0,
	KO = 0, -- sans cette animation, le personnage tombe simplement au sol
}

return AnimationIds :: { [string]: number }
