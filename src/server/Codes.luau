--!strict
-- TOUS LES CODES DU JEU SONT ICI, à entrer dans RÉGLAGES > CODES. Chaque joueur peut utiliser chaque code une fois.
-- Ce fichier reste sur le serveur : personne ne peut lire les codes dans le jeu.
-- Pour ajouter un code : une ligne, en MAJUSCULES et sans espace. Pour l'arrêter : enlever sa ligne.

local Progress = require(game:GetService("ReplicatedStorage").Shared.Progress)

local Codes: { [string]: Progress.CodeReward } = {
	BETA = {
		Items = { "beta_gants", "titre_beta", "eff_beta", "fin_beta" },
		Text = "Pack bêta-testeur débloqué !",
	},
	TIKTOK = { Coins = 500, Text = "500 pièces !" },
}

return Codes
