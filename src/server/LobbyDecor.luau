--!strict
-- Pose le décor du lobby fait dans Blender : zones de match, présentoirs, salon, ring, arcade...
-- Il est déjà rangé dans la map du fichier Rumblers.rbxl (Map.Decor), pour le voir dans Studio. Après un changement ici,
-- supprimer Map.Decor : il sera refait au lancement.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Models = require(ReplicatedStorage.Shared.Models)

local BLUE = "26bfff"
local ORANGE = "ff8a26"
local PINK = "ff35ad"
local GREEN = "5df08a"
local TITLE_FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy)

local LobbyDecor = {}
local decor: Model

local function color(hex: string): Color3
	return Color3.fromHex(hex)
end

local function part(name: string, size: Vector3, cframe: CFrame, hex: string, solid: boolean?): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Anchored = true
	item.Size = size
	item.CFrame = cframe
	item.Color = color(hex)
	item.Material = Enum.Material.SmoothPlastic
	item.CanCollide = solid == true
	item.CanQuery = solid == true
	item.CanTouch = false
	item.CastShadow = solid == true
	item.Parent = decor
	return item
end

-- Un bloc invisible : les modèles Blender ne bloquent rien, c'est lui qu'on touche.
local function solid(size: Vector3, cframe: CFrame)
	local item = part("Collision", size, cframe, "ffffff", true)
	item.Transparency = 1
	item.CastShadow = false
end

local function neon(name: string, from: Vector3, to: Vector3, width: number, hex: string): Part
	local middle = (from + to) / 2
	local item = part(name, Vector3.new(width, width, (to - from).Magnitude), CFrame.lookAt(middle, to), hex)
	item.Material = Enum.Material.Neon
	return item
end

local function place(name: string, cframe: CFrame, scale: number, paints: { [string]: Cosmetics.Paint }): Model
	local model = Models.build(name, paints)
	model:ScaleTo(scale)
	model:PivotTo(cframe)
	model.Parent = decor
	return model
end

-- Fait respirer les néons d'un modèle (animé par SceneEffects).
local function wave(model: Model, phase: number)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and item.Material == Enum.Material.Neon then
			item:SetAttribute("Phase", phase % 1)
			CollectionService:AddTag(item, "NeonAnime")
		end
	end
end

local function write(surface: BasePart, text: string, hex: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Texte"
	label.Size = UDim2.fromScale(0.92, 0.84)
	label.Position = UDim2.fromScale(0.04, 0.08)
	label.BackgroundTransparency = 1
	label.FontFace = TITLE_FONT
	label.TextScaled = true
	label.TextColor3 = color(hex)
	label.Text = text
	label.Parent = gui
	gui.Parent = surface
end

-- Un panneau noir au bord de néon, tourné vers l'avant de `cframe`.
local function board(name: string, size: Vector2, cframe: CFrame, text: string, hex: string, textHex: string): Part
	local item = part(name, Vector3.new(size.X, size.Y, 0.4), cframe, "0b0e22")
	write(item, text, textHex)
	for side = -1, 1, 2 do
		local x, y = side * size.X / 2, side * size.Y / 2
		neon("Cadre", cframe * Vector3.new(x, -size.Y / 2, -0.1), cframe * Vector3.new(x, size.Y / 2, -0.1), 0.35, hex)
		neon("Cadre", cframe * Vector3.new(-size.X / 2, y, -0.1), cframe * Vector3.new(size.X / 2, y, -0.1), 0.35, hex)
	end
	return item
end

local function light(position: Vector3, hex: string, reach: number, brightness: number)
	local item = part("Ambiance", Vector3.one, CFrame.new(position), hex)
	item.Transparency = 1
	local lamp = Instance.new("PointLight")
	lamp.Color = color(hex)
	lamp.Range = reach
	lamp.Brightness = brightness
	lamp.Parent = item
end

local function dark(hex: string): { [string]: Cosmetics.Paint }
	return { Noir = { "2a3270" }, Pierre = { "4c59b4" }, Neon = { hex, "Neon" }, Metal = { "8d97b8", "Metal" } }
end

-- Une zone de match : la grande pyramide au mur et, pour chaque équipe, une plateforme sous une pyramide de lasers.
-- `origin` : au pied du mur, tourné vers la salle.
local function booth(origin: CFrame, title: string, key: string, size: number, bots: boolean, phase: number)
	local main = if bots then GREEN else BLUE
	wave(place("DecorPyramide", origin, 1, dark(main)), phase)
	for level = 0, 5 do
		local share = 1 - level / 7.6
		local depth = 7.2 * (1 - level / 8.5)
		solid(Vector3.new(32 * share, 3.5, depth), origin * CFrame.new(0, level * 3.5 + 1.75, -depth / 2))
	end
	board("Enseigne", Vector2.new(17, 5.6), origin * CFrame.new(0, 20.5, -7.6), title, main, "ffffff")
	light((origin * CFrame.new(0, 12, -16)).Position, main, 34, 1.4)

	local teams = if bots then { { 1, 0, GREEN } } else { { 1, -7.6, BLUE }, { 2, 7.6, ORANGE } }
	for _, team in teams :: { { any } } do
		local number: number, along: number, hex: string = team[1], team[2], team[3]
		local center = origin * CFrame.new(along, 0, -14.5)
		place("DecorPlateforme", center, 1, dark(hex))
		-- Le disque que MatchService surveille : on marche dessus.
		local pad = part(`Plateforme_{key}_{number}`, Vector3.new(1.1, 11.6, 11.6), center * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)), hex, true)
		pad.Shape = Enum.PartType.Cylinder
		pad.Transparency = 1
		pad.CastShadow = false
		pad:SetAttribute("Stand", key)
		pad:SetAttribute("Equipe", number)
		pad:SetAttribute("Taille", size)
		pad:SetAttribute("Bots", bots)
		CollectionService:AddTag(pad, "PlateformeDuel")

		-- MatchService le retrouve par son nom.
		board(
			`Compteur_{key}_{number}`,
			Vector2.new(9, 5),
			origin * CFrame.new(along, 11.6, -7.4),
			if bots then "SOLO" else `0/{size}`,
			hex,
			"ffffff"
		)

		-- Quatre obélisques, et les lasers qui se rejoignent au-dessus : une pyramide de lumière.
		local lasers = Instance.new("Model")
		lasers.Name = "Lasers"
		lasers:SetAttribute("Plateforme", pad.Name)
		local tips: { Vector3 } = {}
		for corner = 0, 3 do
			local angle = math.rad(corner * 90 + 45)
			local at = center * CFrame.new(math.cos(angle) * 7.1, 0, math.sin(angle) * 7.1)
			place("DecorObelisque", at, 1, dark(hex))
			solid(Vector3.new(1.2, 5.5, 1.2), at * CFrame.new(0, 2.75, 0))
			table.insert(tips, at * Vector3.new(0, 5.8, 0))
		end
		local apex = center * Vector3.new(0, 16, 0)
		for corner, tip in tips do
			neon("Arete", tip, apex, 0.22, hex).Parent = lasers
			neon("Base", tip, tips[corner % 4 + 1], 0.16, hex).Parent = lasers
		end
		local gem = part("Sommet", Vector3.one * 1.3, CFrame.new(apex) * CFrame.Angles(math.rad(45), 0, math.rad(35)), hex)
		gem.Material = Enum.Material.Neon
		gem.Parent = lasers
		CollectionService:AddTag(lasers, "PyramideLaser")
		lasers.Parent = decor
	end
end

-- Un présentoir avec sa caisse qui tourne. Le client ajoute la rotation et l'ouverture de la boutique.
local function crateStand(crate: Cosmetics.Crate, cframe: CFrame, phase: number)
	local hex = crate.Color:ToHex()
	wave(place("DecorSocle", cframe, 1, dark(hex)), phase)
	solid(Vector3.new(11.5, 1.8, 11.5), cframe * CFrame.new(0, 0.9, 0))
	local model = Models.crate(crate)
	model.Name = "CaisseExposee"
	model:ScaleTo(1.75)
	model:PivotTo(cframe * CFrame.new(0, 2.6, 0))
	model:SetAttribute("Phase", phase)
	CollectionService:AddTag(model, "Tourne")
	model.Parent = decor
	board("NomCaisse", Vector2.new(15, 3.4), cframe * CFrame.new(0, 13.5, 10.4), crate.Name, hex, "ffffff")
	light((cframe * CFrame.new(0, 8, -4)).Position, hex, 22, 1.6)
	local spot = part("Vente", Vector3.new(1, 1, 1), cframe * CFrame.new(0, 4, -6), hex)
	spot.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Voir"
	prompt.ObjectText = crate.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 11
	prompt:SetAttribute("Page", "Caisses")
	prompt.Parent = spot
end

-- Une paire de gants géants en statue.
local function statue(id: string, cframe: CFrame, side: string, hex: string)
	local item = Cosmetics.BY_ID[id]
	wave(place("DecorSocle", cframe, 1.1, dark(hex)), 0)
	solid(Vector3.new(12.6, 2, 12.6), cframe * CFrame.new(0, 1, 0))
	local glove = Models.glove(item, side)
	glove.Name = "Statue"
	glove:ScaleTo(8.5)
	-- Le poing vers le ciel, le dos de la main vers le visiteur
	local turn = CFrame.Angles(0, math.rad(if side == "D" then -90 else 90), 0) * CFrame.Angles(0, 0, math.rad(180))
	glove:PivotTo(cframe * CFrame.new(0, 11.5, 0) * turn)
	glove.Parent = decor
	solid(Vector3.new(9, 14, 9), cframe * CFrame.new(0, 9, 0))
	light((cframe * CFrame.new(0, 10, -11)).Position, hex, 24, 0.5)
end

local function hall()
	statue("premium_enfers", CFrame.new(-23, 0, -30) * CFrame.Angles(0, math.rad(180 + 14), 0), "G", "ff7a1e")
	statue("premium_ange", CFrame.new(23, 0, -30) * CFrame.Angles(0, math.rad(180 - 14), 0), "D", "ffe08a")

	-- Le salon
	local sofa = { Tissu = { "2b2466", "Fabric" }, Coussin = { "3d349a", "Fabric" }, Vif = { PINK, "Fabric" }, Metal = { "ffc545", "Metal" }, Neon = { PINK, "Neon" } }
	for side = -1, 1, 2 do
		local cframe = CFrame.new(-28 + side * 8.2, 0, 38) * CFrame.Angles(0, math.rad(side * 90), 0)
		place("DecorCanape", cframe, 1, sofa :: any)
		solid(Vector3.new(13.4, 2.2, 4), cframe * CFrame.new(0, 1.1, 0))
		solid(Vector3.new(13.4, 4, 1), cframe * CFrame.new(0, 2, 1.9))
	end
	place("DecorTable", CFrame.new(-28, 0, 38), 1, { Noir = { "10111f" }, Neon = { BLUE, "Neon" }, Vif = { "ff3b52" } })
	solid(Vector3.new(4.6, 1.6, 4.6), CFrame.new(-28, 0.8, 38))

	-- Les bornes d'arcade
	for index, entry in { { "K.O.", "ff3b52" }, { "PUNCH", BLUE }, { "COMBO", "ffc93a" }, { "KICK", PINK } } do
		local cframe = CFrame.new(-39 + (index - 1) * 6.5, 0, 67)
		local hex = entry[2]
		wave(place("DecorBorne", cframe, 1, {
			Vif = { hex }, Noir = { "12121c" }, Neon = { hex, "Neon" }, Metal = { "9aa3bd", "Metal" }, Rouge = { "ff3b52" },
		}), index / 4)
		solid(Vector3.new(4.4, 9, 3.8), cframe * CFrame.new(0, 4.5, 0))
		-- L'écran, penché comme la vraie vitre
		local screen = part("Ecran", Vector3.new(3.7, 2.7, 0.1), cframe * CFrame.new(0, 5.85, -0.85) * CFrame.Angles(math.rad(12), 0, 0), "0c1030")
		write(screen, entry[1], hex)
		light((cframe * CFrame.new(0, 6, -3)).Position, hex, 9, 0.9)
	end

	-- Les coins du ring et les sacs de frappe
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			local at = CFrame.new(28 + sx * 9.2, 2.4, 37 + sz * 9.2)
			place("DecorPoteau", at, 1, { Vif = { if sx == sz then "e8203a" else "1f6bff", "Leather" }, Metal = { "c9d2e6", "Metal" } })
			solid(Vector3.new(1.4, 6.5, 1.4), at * CFrame.new(0, 3.25, 0))
		end
	end
	for index = -1, 1 do
		local at = CFrame.new(28 + index * 7, 3.35, 61)
		place("DecorSac", at, 1, { Cuir = { if index == 0 then "1b1b24" else "a3142a", "Leather" }, Noir = { "0e0e14", "Leather" }, Metal = { "c9d2e6", "Metal" }, Vif = { "ffffff" } })
		solid(Vector3.new(2.6, 6, 2.6), at * CFrame.new(0, 3.1, 0))
	end

	-- Près de la porte : des murs de son et des caisses empilées
	for side = -1, 1, 2 do
		local hex = if side < 0 then BLUE else PINK
		for index, spot in { Vector3.new(34, 0, -66), Vector3.new(39.6, 0, -66), Vector3.new(36.8, 9.1, -66) } do
			local cframe = CFrame.new(spot.X * side, spot.Y, spot.Z) * CFrame.Angles(0, math.rad(180), 0)
			wave(place("DecorEnceinte", cframe, 1, dark(hex)), index / 3)
			solid(Vector3.new(5, 9, 4), cframe * CFrame.new(0, 4.5, 0))
		end
		local crate = Cosmetics.CRATE_BY_ID[if side < 0 then "Tactique" else "Laiton"]
		local model = Models.crate(crate)
		model:ScaleTo(1.4)
		local cframe = CFrame.new(side * 48, 0, -64) * CFrame.Angles(0, math.rad(180 - side * 12), 0)
		model:PivotTo(cframe)
		model.Parent = decor
		solid(Vector3.new(6, 3.8, 4), cframe * CFrame.new(0, 1.9, 0))
	end
end

local function boxRoom()
	for index, crate in Cosmetics.CRATES do
		local column, back = (index - 1) % 3, index <= 3
		local cframe = CFrame.new(86 + column * 26, 0, if back then -36 else 36) * CFrame.Angles(0, if back then math.rad(180) else 0, 0)
		if index == #Cosmetics.CRATES then
			cframe = CFrame.new(112, 0, 0) * CFrame.Angles(0, math.rad(90), 0) -- la premium, au milieu de la salle, face à l'entrée
		end
		crateStand(crate, cframe, index / 6)
	end
	-- La boutique du jour, au fond : le client pose les objets du jour sur ces six présentoirs.
	for index = 1, 6 do
		local cframe = CFrame.new(165, 1, -27.5 + (index - 1) * 11) * CFrame.Angles(0, math.rad(90), 0)
		wave(place("DecorSocle", cframe, 0.62, dark(PINK)), index / 6)
		solid(Vector3.new(7, 1.2, 7), cframe * CFrame.new(0, 0.6, 0))
		local spot = part(`Vitrine_{index}`, Vector3.one, cframe * CFrame.new(0, 5.2, 0), PINK)
		spot.Transparency = 1
		CollectionService:AddTag(spot, "Vitrine")
		spot:SetAttribute("Numero", index)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Voir"
		prompt.ObjectText = "BOUTIQUE DU JOUR"
		prompt.KeyboardKeyCode = Enum.KeyCode.F
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 9
		prompt:SetAttribute("Page", "Jour")
		prompt.Parent = spot
	end
	board("TitreBoutique", Vector2.new(34, 5), CFrame.new(173.6, 21, 0) * CFrame.Angles(0, math.rad(90), 0), "BOUTIQUE DU JOUR", PINK, "ffffff")
	for z = -20, 20, 20 do
		light(Vector3.new(158, 10, z), PINK, 26, 1.4)
	end
end

function LobbyDecor.start()
	local map = Workspace:WaitForChild("Map")
	if map:FindFirstChild("Decor") then
		return
	end
	decor = Instance.new("Model")
	decor.Name = "Decor"
	hall()
	boxRoom()
	-- Les six zones de match, en U : le CFrame regarde vers le milieu de la salle.
	local function wall(x: number, z: number, yaw: number): CFrame
		return CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	end
	-- Les grands panneaux au-dessus des portes et au fond des salles
	board("Panneau", Vector2.new(30, 8), CFrame.new(-44.6, 21.5, 0) * CFrame.Angles(0, math.rad(-90), 0), "MATCH", BLUE, "8fe0ff")
	board("Panneau", Vector2.new(30, 8), CFrame.new(44.6, 21.5, 0) * CFrame.Angles(0, math.rad(90), 0), "BOUTIQUE", PINK, "ff9ad8")
	board("Panneau", Vector2.new(24, 6), CFrame.new(-173.8, 25.5, 0) * CFrame.Angles(0, math.rad(-90), 0), "MATCH", BLUE, "8fe0ff")
	booth(wall(-92, -60, 180), "1V1", "1V1_A", 1, false, 0)
	booth(wall(-132, -60, 180), "1V1", "1V1_B", 1, false, 0.17)
	booth(wall(-175, -18, -90), "2V2", "2V2", 2, false, 0.34)
	booth(wall(-175, 18, -90), "3V3", "3V3", 3, false, 0.5)
	booth(wall(-132, 60, 0), "4V4", "4V4", 4, false, 0.67)
	booth(wall(-92, 60, 0), "BOTS", "BOTS", 4, true, 0.84)
	decor.Parent = map
end

return LobbyDecor
