--!strict
-- Ce qui s'achète avec des Robux. Id : le numéro du « produit développeur » créé sur create.roblox.com.
-- Tant qu'un Id vaut 0, le bouton affiche « BIENTÔT » (et dans Studio, l'achat est gratuit, pour tester).
-- Le prix en Robux se règle sur le site : le jeu l'affiche tout seul.

export type Product = { Key: string, Id: number, Name: string, Coins: number?, PremiumCrates: number?, Pass: boolean? }

return {
	{ Key = "Coins1", Id = 3750748463, Name = "Poignée de pièces", Coins = 500 },
	{ Key = "Coins2", Id = 3750748603, Name = "Sac de pièces", Coins = 1300 },
	{ Key = "Coins3", Id = 3750748609, Name = "Coffre de pièces", Coins = 3500 },
	{ Key = "Coins4", Id = 3750748614, Name = "Montagne de pièces", Coins = 10000 },
	{ Key = "Premium", Id = 3750748619, Name = "Caisse premium", PremiumCrates = 1 },
	{ Key = "Passe", Id = 3750748631, Name = "Passe de combat", Pass = true }, -- la partie payante, pour la saison en cours
} :: { Product }
