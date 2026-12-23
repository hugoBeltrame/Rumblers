--!strict
-- stylua: ignore start
-- TOUS LES SKINS, FINISHERS, EFFETS ET CAISSES SONT ICI.
-- Une peinture : { couleur, matière Roblox (facultatif), transparence (facultatif) }, une par morceau du modèle.
-- « Arc = true » : les morceaux Neon, Lueur et Gemme changent de couleur sans arrêt.
-- « Options » : les morceaux cachés par défaut (Pointes, MotifA...) que ce skin montre.

export type Paint = { any }
export type Item = {
	Id: string, -- ne jamais changer un Id : il est écrit dans la sauvegarde des joueurs
	Kind: string, -- « Gants », « Finisher » ou « Effet »
	Name: string,
	Rarity: string,
	Crate: string?, -- la caisse où on le trouve
	Level: number?, -- ou le niveau qui le donne
	Model: string?, -- gants : le modèle Blender
	Paint: { [string]: Paint }?,
	Options: { string }?,
	Arc: boolean?,
	Colors: { Color3 }?, -- finishers et effets
}
export type Crate = {
	Id: string,
	Name: string,
	Text: string,
	Model: string,
	Price: number?, -- en pièces ; rien = caisse en Robux
	Color: Color3,
	Paint: { [string]: Paint },
	Odds: { [string]: number }, -- en %, le total fait 100
}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local Cosmetics = {}

Cosmetics.RARITY_ORDER = { "Commun", "Rare", "Epique", "Legendaire", "Mythique" }
Cosmetics.RARITIES = {
	-- Price : prix direct dans la boutique du jour. Refund : pièces rendues pour un doublon.
	Commun = { Name = "COMMUN", Color = hex("9fb4c8"), Price = 250, Refund = 60 },
	Rare = { Name = "RARE", Color = hex("2f9bff"), Price = 600, Refund = 120 },
	Epique = { Name = "ÉPIQUE", Color = hex("b04bff"), Price = 1500, Refund = 350 },
	Legendaire = { Name = "LÉGENDAIRE", Color = hex("ffb020"), Price = 4000, Refund = 1000 },
	Mythique = { Name = "MYTHIQUE", Color = hex("ff2f6d"), Price = 9000, Refund = 2500 },
} :: { [string]: { Name: string, Color: Color3, Price: number, Refund: number } }

local ODDS = { Commun = 55, Rare = 27, Epique = 12, Legendaire = 5, Mythique = 1 }

Cosmetics.CRATES = {
	{ Id = "Laiton", Name = "CAISSE LAITON", Text = "Des poings américains", Model = "CaisseLaiton", Price = 250, Color = hex("ffb347"), Odds = ODDS,
		Paint = { Bois = { "5a3216", "Wood" }, Noir = { "17110d" }, Metal = { "d9a23a", "Metal" } } },
	{ Id = "Tactique", Name = "CAISSE TACTIQUE", Text = "Des gants de combat stylés", Model = "CaisseTactique", Price = 300, Color = hex("4de08a"), Odds = ODDS,
		Paint = { Coque = { "3d4a35" }, Noir = { "14161a" }, Neon = { "4dff9a", "Neon" } } },
	{ Id = "Punk", Name = "CAISSE PUNK", Text = "Du cuir, des clous et des piques", Model = "CaissePunk", Price = 350, Color = hex("ff3d8b"), Odds = ODDS,
		Paint = { Cuir = { "15131a", "Leather" }, Sangle = { "a3123f", "Leather" }, Metal = { "c9ced8", "Metal" }, Os = { "e8e4d6" }, Neon = { "ff2fa0", "Neon" } } },
	{ Id = "Cyber", Name = "CAISSE CYBER", Text = "Des gantelets de robot", Model = "CaisseCyber", Price = 400, Color = hex("26bfff"), Odds = ODDS,
		Paint = { Plaque = { "c8d2e6", "Metal" }, Joint = { "161a28" }, Neon = { "26d4ff", "Neon" } } },
	{ Id = "Spectacle", Name = "CAISSE SPECTACLE", Text = "Des finishers et des effets de coup", Model = "CaisseSpectacle", Price = 300, Color = hex("a55bff"), Odds = ODDS,
		Paint = { Satin = { "4a1fa0" }, Or = { "ffc545", "Metal" }, Neon = { "ff5ad0", "Neon" } } },
	{ Id = "Premium", Name = "CAISSE PREMIUM", Text = "Les plus beaux gants du jeu", Model = "CaissePremium", Color = hex("ffd65a"), Odds = { Epique = 60, Legendaire = 30, Mythique = 10 },
		Paint = { Email = { "1c0f4a" }, Or = { "ffc545", "Metal" }, Plumes = { "ffffff" }, Lueur = { "7af0ff", "Neon" } } },
} :: { Crate }

local ITEMS: { Item } = {
	-- CAISSE LAITON
	{ Id = "laiton_use", Kind = "Gants", Name = "Laiton usé", Rarity = "Commun", Crate = "Laiton", Model = "GantLaiton",
		Paint = { Tissu = { "cdbf9e", "Fabric" }, Bande = { "7d2b22", "Fabric" }, Metal = { "b98a34", "Metal" }, Gemme = { "5a3a18" } } },
	{ Id = "laiton_fer", Kind = "Gants", Name = "Fer rouillé", Rarity = "Commun", Crate = "Laiton", Model = "GantLaiton",
		Paint = { Tissu = { "5d6068", "Fabric" }, Bande = { "2b2d33", "Fabric" }, Metal = { "8a4a2a", "CorrodedMetal" }, Gemme = { "2b2d33" } } },
	{ Id = "laiton_acier", Kind = "Gants", Name = "Acier bleu", Rarity = "Rare", Crate = "Laiton", Model = "GantLaiton",
		Paint = { Tissu = { "e6ebf5", "Fabric" }, Bande = { "1d5fd0", "Fabric" }, Metal = { "4f8fe0", "Metal" }, Gemme = { "9fe8ff", "Neon" } } },
	{ Id = "laiton_rose", Kind = "Gants", Name = "Cuivre rose", Rarity = "Rare", Crate = "Laiton", Model = "GantLaiton",
		Paint = { Tissu = { "2a2030", "Fabric" }, Bande = { "ff6fae", "Fabric" }, Metal = { "e79a8c", "Metal" }, Gemme = { "ff4fa3", "Neon" } } },
	{ Id = "laiton_epines", Kind = "Gants", Name = "Épines noires", Rarity = "Epique", Crate = "Laiton", Model = "GantLaiton", Options = { "Pointes" },
		Paint = { Tissu = { "1a1a20", "Fabric" }, Bande = { "6a1fd0", "Fabric" }, Metal = { "26262e", "Metal" }, Gemme = { "b04bff", "Neon" }, Pointes = { "b04bff", "Neon" } } },
	{ Id = "laiton_or", Kind = "Gants", Name = "Or massif", Rarity = "Legendaire", Crate = "Laiton", Model = "GantLaiton", Options = { "Pointes" },
		Paint = { Tissu = { "15130f", "Leather" }, Bande = { "ffce4a", "Fabric" }, Metal = { "ffc02e", "Foil" }, Gemme = { "ff3030", "Neon" }, Pointes = { "ffe28a", "Metal" } } },
	{ Id = "laiton_sang", Kind = "Gants", Name = "Sang royal", Rarity = "Mythique", Crate = "Laiton", Model = "GantLaiton", Options = { "Pointes" },
		Paint = { Tissu = { "1b0509", "Leather" }, Bande = { "ff1f3d", "Neon" }, Metal = { "c4061f", "Glass", 0.15 }, Gemme = { "ffd65a", "Neon" }, Pointes = { "ff1f3d", "Neon" } } },
	-- CAISSE TACTIQUE
	{ Id = "tactique_recrue", Kind = "Gants", Name = "Recrue", Rarity = "Commun", Crate = "Tactique", Model = "GantTactique",
		Paint = { Tissu = { "6d6a58", "Fabric" }, Doigts = { "2a2b2c", "Leather" }, Coque = { "3b3e42" } } },
	{ Id = "tactique_foret", Kind = "Gants", Name = "Forêt", Rarity = "Commun", Crate = "Tactique", Model = "GantTactique", Options = { "MotifC" },
		Paint = { Tissu = { "3f5a34", "Fabric" }, Doigts = { "1e2a1a", "Leather" }, Coque = { "2a2f22" }, MotifC = { "87a05a", "Fabric" } } },
	{ Id = "tactique_tigre", Kind = "Gants", Name = "Tigre urbain", Rarity = "Rare", Crate = "Tactique", Model = "GantTactique", Options = { "MotifB" },
		Paint = { Tissu = { "ff8a1e", "Fabric" }, Doigts = { "17171b", "Leather" }, Coque = { "232329" }, MotifB = { "17171b" } } },
	{ Id = "tactique_tension", Kind = "Gants", Name = "Haute tension", Rarity = "Rare", Crate = "Tactique", Model = "GantTactique", Options = { "MotifA" },
		Paint = { Tissu = { "20242e", "Fabric" }, Doigts = { "ffd21e", "Leather" }, Coque = { "101318" }, MotifA = { "ffd21e", "Neon" } } },
	{ Id = "tactique_ruche", Kind = "Gants", Name = "Nid d'abeille", Rarity = "Epique", Crate = "Tactique", Model = "GantTactique", Options = { "MotifC" },
		Paint = { Tissu = { "141318", "Leather" }, Doigts = { "2a2018", "Leather" }, Coque = { "e09a18", "Metal" }, MotifC = { "ffb01e", "Neon" } } },
	{ Id = "tactique_tigreblanc", Kind = "Gants", Name = "Tigre blanc", Rarity = "Legendaire", Crate = "Tactique", Model = "GantTactique", Options = { "MotifB" },
		Paint = { Tissu = { "f4f6fb", "Fabric" }, Doigts = { "f4f6fb", "Leather" }, Coque = { "ffc545", "Metal" }, MotifB = { "3fd0ff", "Neon" } } },
	{ Id = "tactique_foudre", Kind = "Gants", Name = "Foudre violette", Rarity = "Mythique", Crate = "Tactique", Model = "GantTactique", Options = { "MotifA" }, Arc = true,
		Paint = { Tissu = { "12081f", "Leather" }, Doigts = { "5b19c9", "Leather" }, Coque = { "b9a0ff", "Metal" }, MotifA = { "c86bff", "Neon" } } },
	-- CAISSE PUNK
	{ Id = "punk_garage", Kind = "Gants", Name = "Garage", Rarity = "Commun", Crate = "Punk", Model = "GantPunk",
		Paint = { Cuir = { "1b1b1f", "Leather" }, Peau = { "3a3a40", "Fabric" }, Sangle = { "3a3a40", "Leather" }, Metal = { "a8adb5", "Metal" } } },
	{ Id = "punk_vieux", Kind = "Gants", Name = "Vieux cuir", Rarity = "Commun", Crate = "Punk", Model = "GantPunk",
		Paint = { Cuir = { "6b4124", "Leather" }, Peau = { "2c1c12", "Leather" }, Sangle = { "3d2413", "Leather" }, Metal = { "b08d57", "Metal" } } },
	{ Id = "punk_bonbon", Kind = "Gants", Name = "Rose bonbon", Rarity = "Rare", Crate = "Punk", Model = "GantPunk",
		Paint = { Cuir = { "ff4fa3", "Leather" }, Peau = { "17131a", "Fabric" }, Sangle = { "ffffff", "Leather" }, Metal = { "eef2ff", "Metal" } } },
	{ Id = "punk_toxique", Kind = "Gants", Name = "Toxique", Rarity = "Rare", Crate = "Punk", Model = "GantPunk",
		Paint = { Cuir = { "14181a", "Leather" }, Peau = { "2f4a12", "Fabric" }, Sangle = { "7dff1e", "Leather" }, Metal = { "9dff3a", "Neon" } } },
	{ Id = "punk_cobra", Kind = "Gants", Name = "Cobra", Rarity = "Epique", Crate = "Punk", Model = "GantPunk",
		Paint = { Cuir = { "0f5a3c", "Leather" }, Peau = { "0b0f0d", "Leather" }, Sangle = { "ffc02e", "Leather" }, Metal = { "ffc02e", "Metal" } } },
	{ Id = "punk_enfer", Kind = "Gants", Name = "Enfer", Rarity = "Legendaire", Crate = "Punk", Model = "GantPunk",
		Paint = { Cuir = { "1a0503", "CrackedLava" }, Peau = { "0d0605", "Leather" }, Sangle = { "ff5a1e", "Neon" }, Metal = { "ff7a1e", "Neon" } } },
	{ Id = "punk_crete", Kind = "Gants", Name = "Crête arc-en-ciel", Rarity = "Mythique", Crate = "Punk", Model = "GantPunk", Arc = true,
		Paint = { Cuir = { "0c0c10", "Leather" }, Peau = { "0c0c10", "Leather" }, Sangle = { "ffffff", "Leather" }, Metal = { "ff2fa0", "Neon" } } },
	-- CAISSE CYBER
	{ Id = "cyber_proto", Kind = "Gants", Name = "Prototype", Rarity = "Commun", Crate = "Cyber", Model = "GantCyber",
		Paint = { Joint = { "24262c" }, Plaque = { "a9b0bd", "Metal" }, Neon = { "e8f0ff", "Neon" } } },
	{ Id = "cyber_chantier", Kind = "Gants", Name = "Chantier", Rarity = "Commun", Crate = "Cyber", Model = "GantCyber",
		Paint = { Joint = { "1a1a1d" }, Plaque = { "ffb81e" }, Neon = { "ff7a1e", "Neon" } } },
	{ Id = "cyber_police", Kind = "Gants", Name = "Police du futur", Rarity = "Rare", Crate = "Cyber", Model = "GantCyber",
		Paint = { Joint = { "0f1420" }, Plaque = { "eef3ff" }, Neon = { "1e6bff", "Neon" } } },
	{ Id = "cyber_rose", Kind = "Gants", Name = "Néon rose", Rarity = "Rare", Crate = "Cyber", Model = "GantCyber",
		Paint = { Joint = { "140a1c" }, Plaque = { "3a1a55", "Metal" }, Neon = { "ff35ad", "Neon" } } },
	{ Id = "cyber_fantome", Kind = "Gants", Name = "Fantôme", Rarity = "Epique", Crate = "Cyber", Model = "GantCyber",
		Paint = { Joint = { "bff3ff", "Neon" }, Plaque = { "d8f6ff", "Glass", 0.45 }, Neon = { "ffffff", "Neon" } } },
	{ Id = "cyber_reacteur", Kind = "Gants", Name = "Réacteur", Rarity = "Legendaire", Crate = "Cyber", Model = "GantCyber",
		Paint = { Joint = { "ff4a12", "Neon" }, Plaque = { "26120c", "Metal" }, Neon = { "ffd65a", "Neon" } } },
	{ Id = "cyber_singularite", Kind = "Gants", Name = "Singularité", Rarity = "Mythique", Crate = "Cyber", Model = "GantCyber", Arc = true,
		Paint = { Joint = { "05050a" }, Plaque = { "101018", "Foil" }, Neon = { "8a4bff", "Neon" } } },
	-- CAISSE PREMIUM
	{ Id = "premium_amethyste", Kind = "Gants", Name = "Améthyste", Rarity = "Epique", Crate = "Premium", Model = "GantCristal",
		Paint = { Roche = { "2b2140", "Slate" }, Cristal = { "9a4bff", "Glass", 0.12 }, Lueur = { "e0a8ff", "Neon" }, Metal = { "c9c4e0", "Metal" } } },
	{ Id = "premium_emeraude", Kind = "Gants", Name = "Dragon d'émeraude", Rarity = "Epique", Crate = "Premium", Model = "GantDragon",
		Paint = { Peau = { "0c241b", "Leather" }, Ecailles = { "12a565", "Metal" }, Corne = { "e9d8a0" }, Lueur = { "baff3a", "Neon" } } },
	{ Id = "premium_ange", Kind = "Gants", Name = "Ange gardien", Rarity = "Legendaire", Crate = "Premium", Model = "GantAnge",
		Paint = { Blanc = { "f6f8ff" }, Or = { "ffc53a", "Metal" }, Plumes = { "ffffff" }, Lueur = { "ffe98a", "Neon" } } },
	{ Id = "premium_enfers", Kind = "Gants", Name = "Dragon des enfers", Rarity = "Legendaire", Crate = "Premium", Model = "GantDragon",
		Paint = { Peau = { "160404", "CrackedLava" }, Ecailles = { "a80f14", "Metal" }, Corne = { "1a1416" }, Lueur = { "ff8a1e", "Neon" } } },
	{ Id = "premium_dechu", Kind = "Gants", Name = "Ange déchu", Rarity = "Mythique", Crate = "Premium", Model = "GantAnge",
		Paint = { Blanc = { "101018", "Leather" }, Or = { "8a0f2a", "Metal" }, Plumes = { "15151f" }, Lueur = { "ff1f4a", "Neon" } } },
	{ Id = "premium_galaxie", Kind = "Gants", Name = "Cœur de galaxie", Rarity = "Mythique", Crate = "Premium", Model = "GantCristal", Arc = true,
		Paint = { Roche = { "35209a", "Foil" }, Cristal = { "5ad8ff", "Glass", 0.1 }, Lueur = { "ff5ad0", "Neon" }, Metal = { "ffd65a", "Metal" } } },
	-- RÉCOMPENSES DE NIVEAU : gants de boxe
	{ Id = "boxe_rouge", Kind = "Gants", Name = "Boxe rouge", Rarity = "Commun", Level = 2, Model = "GantBoxe",
		Paint = { Cuir = { "d01f2e", "Leather" }, Bord = { "f4f4f8" }, Manche = { "8f1220", "Leather" }, Logo = { "f4f4f8" } } },
	{ Id = "boxe_bleue", Kind = "Gants", Name = "Boxe bleue", Rarity = "Commun", Level = 5, Model = "GantBoxe",
		Paint = { Cuir = { "1f5fe0", "Leather" }, Bord = { "f4f4f8" }, Manche = { "123a90", "Leather" }, Logo = { "ffd65a" } } },
	{ Id = "boxe_noire", Kind = "Gants", Name = "Nuit de boxe", Rarity = "Rare", Level = 10, Model = "GantBoxe",
		Paint = { Cuir = { "15151b", "Leather" }, Bord = { "26bfff", "Neon" }, Manche = { "26262f", "Leather" }, Logo = { "26bfff", "Neon" } } },
	{ Id = "boxe_neon", Kind = "Gants", Name = "Boxe néon", Rarity = "Epique", Level = 20, Model = "GantBoxe",
		Paint = { Cuir = { "ff2fa0", "Leather" }, Bord = { "3affd0", "Neon" }, Manche = { "1a0f30", "Leather" }, Logo = { "3affd0", "Neon" } } },
	{ Id = "boxe_or", Kind = "Gants", Name = "Ceinture d'or", Rarity = "Legendaire", Level = 30, Model = "GantBoxe",
		Paint = { Cuir = { "ffc02e", "Foil" }, Bord = { "1a1408", "Leather" }, Manche = { "1a1408", "Leather" }, Logo = { "ff3030", "Neon" } } },
	{ Id = "boxe_legende", Kind = "Gants", Name = "Légende du ring", Rarity = "Mythique", Level = 50, Model = "GantBoxe", Arc = true,
		Paint = { Cuir = { "f4f6ff", "Foil" }, Bord = { "ffffff", "Neon" }, Manche = { "0c0c14", "Leather" }, Logo = { "ffffff", "Neon" } } },
	-- CAISSE SPECTACLE : finishers (joués sur l'adversaire au K.O.)
	{ Id = "fin_pouf", Kind = "Finisher", Name = "Pouf !", Rarity = "Commun", Crate = "Spectacle", Colors = { hex("ffffff"), hex("c9d4e6") } },
	{ Id = "fin_pieces", Kind = "Finisher", Name = "Pluie de pièces", Rarity = "Commun", Crate = "Spectacle", Colors = { hex("ffc93a"), hex("ffe69a") } },
	{ Id = "fin_artifice", Kind = "Finisher", Name = "Feu d'artifice", Rarity = "Rare", Crate = "Spectacle", Colors = { hex("ff5ad0"), hex("5ad8ff"), hex("ffe05a") } },
	{ Id = "fin_foudre", Kind = "Finisher", Name = "Foudre", Rarity = "Rare", Crate = "Spectacle", Colors = { hex("8fd8ff"), hex("ffffff") } },
	{ Id = "fin_glace", Kind = "Finisher", Name = "Glaçon", Rarity = "Epique", Crate = "Spectacle", Colors = { hex("9fe8ff"), hex("ffffff") } },
	{ Id = "fin_trounoir", Kind = "Finisher", Name = "Trou noir", Rarity = "Legendaire", Crate = "Spectacle", Colors = { hex("8a3dff"), hex("05030c") } },
	{ Id = "fin_meteore", Kind = "Finisher", Name = "Météore", Rarity = "Mythique", Crate = "Spectacle", Colors = { hex("ff7a1e"), hex("ffd65a") } },
	-- CAISSE SPECTACLE : effets de coup (étoiles d'impact et traînées des poings)
	{ Id = "eff_menthe", Kind = "Effet", Name = "Menthe", Rarity = "Commun", Crate = "Spectacle", Colors = { hex("5affc0"), hex("e0fff4") } },
	{ Id = "eff_bonbon", Kind = "Effet", Name = "Bonbon", Rarity = "Commun", Crate = "Spectacle", Colors = { hex("ff7ac8"), hex("ffe0f2") } },
	{ Id = "eff_flammes", Kind = "Effet", Name = "Flammes", Rarity = "Rare", Crate = "Spectacle", Colors = { hex("ff6a1e"), hex("ffd23a") } },
	{ Id = "eff_givre", Kind = "Effet", Name = "Givre", Rarity = "Rare", Crate = "Spectacle", Colors = { hex("6ad8ff"), hex("ffffff") } },
	{ Id = "eff_plasma", Kind = "Effet", Name = "Plasma", Rarity = "Epique", Crate = "Spectacle", Colors = { hex("9a3dff"), hex("ff5af0") } },
	{ Id = "eff_or", Kind = "Effet", Name = "Poussière d'or", Rarity = "Legendaire", Crate = "Spectacle", Colors = { hex("ffc02e"), hex("fff0b0") } },
	{ Id = "eff_arc", Kind = "Effet", Name = "Arc-en-ciel", Rarity = "Mythique", Crate = "Spectacle", Arc = true, Colors = { hex("ff3a6a"), hex("3affb0") } },
}

Cosmetics.LIST = ITEMS
Cosmetics.BY_ID = {} :: { [string]: Item }
for _, item in ITEMS do
	Cosmetics.BY_ID[item.Id] = item
end
Cosmetics.CRATE_BY_ID = {} :: { [string]: Crate }
for _, crate in Cosmetics.CRATES do
	Cosmetics.CRATE_BY_ID[crate.Id] = crate
end

-- Le contenu d'une caisse, du plus courant au plus rare.
function Cosmetics.contentOf(crateId: string): { Item }
	local list = {}
	for _, rarity in Cosmetics.RARITY_ORDER do
		for _, item in ITEMS do
			if item.Crate == crateId and item.Rarity == rarity then
				table.insert(list, item)
			end
		end
	end
	return list
end

return Cosmetics
