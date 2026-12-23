--!strict
-- Le nom affiché et la petite phrase de chaque map (les maps elles-mêmes viennent de tools/build_maps.py).

export type Info = { Title: string, Text: string }

-- stylua: ignore
local Maps: { [string]: Info } = {
	Cube = { Title = "CUBE", Text = "Petite et nerveuse" },
	Diagonale = { Title = "DIAGONALE", Text = "Des murets et des tyroliennes" },
	Canyon = { Title = "CANYON", Text = "Longue, pour courir aux murs" },
	Tours = { Title = "TOURS", Text = "Grande, quatre tours reliées" },
	Colisee = { Title = "COLISÉE", Text = "Un cercle de piliers" },
	Pont = { Title = "PONT", Text = "Dessus ou dessous" },
	Pyramide = { Title = "PYRAMIDE", Text = "Prends le sommet" },
	Labyrinthe = { Title = "LABYRINTHE", Text = "Couloirs et surprises" },
}

return Maps
