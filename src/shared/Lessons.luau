--!strict
-- Les étapes du tutoriel, dans l'ordre. Le serveur vérifie qu'elles sont faites (TutorialService), le client les
-- explique (TutorialHud). Les points sont des pièces invisibles de la map (tools/build_maps.py, `tutoriel`).

export type Lesson = {
	Id: string,
	Title: string,
	Point: string, -- où aller : la flèche le montre
	Reach: boolean?, -- finie dès qu'on arrive au point
	Move: string?, -- finie quand le joueur fait ce déplacement (voir MovementController.mode)
	Dummy: boolean?, -- un mannequin attend au point
	Attack: string?, -- finie en touchant avec ce coup ; « Punch » : n'importe quel coup de poing
	Count: number?, -- nombre de coups à toucher
	Block: boolean?, -- finie en bloquant un coup du mannequin
	Fight: boolean?, -- finie en mettant le bot K.O.
}

return {
	{ Id = "Marche", Title = "AVANCE", Point = "Marche", Reach = true },
	{ Id = "Saut", Title = "DOUBLE SAUT", Point = "Saut", Reach = true },
	{ Id = "Glissade", Title = "GLISSADE", Point = "Glissade", Move = "Slide" },
	{ Id = "Mur", Title = "COURSE SUR LE MUR", Point = "Couloir", Move = "WallRun" },
	{ Id = "Pad", Title = "JUMP PAD", Point = "Pad", Reach = true },
	{ Id = "Poing", Title = "COUPS DE POING", Point = "Centre", Dummy = true, Attack = "Punch", Count = 4 },
	{ Id = "Charge", Title = "COUP CHARGÉ", Point = "Centre", Dummy = true, Attack = "ChargedPunch" },
	{ Id = "Kick", Title = "FRONT KICK", Point = "Fond", Dummy = true, Attack = "FrontKick" },
	{ Id = "Garde", Title = "BLOCAGE", Point = "Centre", Dummy = true, Block = true },
	{ Id = "Impact", Title = "COUP VERS LE SOL", Point = "Centre", Dummy = true, Attack = "GroundSlam" },
	{ Id = "Combat", Title = "À TOI DE JOUER", Point = "Fond", Fight = true },
} :: { Lesson }
