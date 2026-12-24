--!strict
-- TOUS LES CODES DU JEU SONT ICI, à entrer dans RÉGLAGES > CODES. Chaque joueur peut utiliser chaque code une fois.
-- Ce fichier reste sur le serveur : personne ne peut lire les codes dans le jeu.
-- Pour ajouter un code : une ligne, en MAJUSCULES et sans espace. Pour l'arrêter : enlever sa ligne.

local Progress = require(game:GetService("ReplicatedStorage").Shared.Progress)

local Codes: { [string]: Progress.CodeReward } = {
	-- Le pack bêta-testeur, en quatre codes : un par vidéo TikTok.
	BETAGLOVES = { Items = { "beta_gants" }, Text = "Gants bêta-testeur débloqués !" },
	BETATITLE = { Items = { "titre_beta" }, Text = "Titre bêta-testeur débloqué !" },
	BETAEFFECT = { Items = { "eff_beta" }, Text = "Effet bêta-testeur débloqué !" },
	BETAFINISH = { Items = { "fin_beta" }, Text = "Finisher bêta-testeur débloqué !" },
	TIKTOK = { Coins = 500, Text = "500 pièces !" },
}

return Codes
