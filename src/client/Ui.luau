--!strict
-- Le style néon de toutes les interfaces : couleurs, polices, panneaux, boutons, icônes et menus.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ActionIcons = require(script.Parent.ActionIcons)
local IconShapes = require(script.Parent.IconShapes)
local NeonFx = require(script.Parent.NeonFx)
local Sounds = require(script.Parent.Sounds)

local Ui = {
	INK = Color3.fromRGB(9, 11, 32), -- fond des panneaux
	ROW = Color3.fromRGB(26, 33, 76),
	BLUE = Color3.fromRGB(38, 191, 255),
	SKY = Color3.fromRGB(111, 214, 255),
	PINK = Color3.fromRGB(255, 53, 173),
	ROSE = Color3.fromRGB(255, 120, 200),
	GREEN = Color3.fromRGB(93, 240, 138),
	GREY = Color3.fromRGB(110, 122, 165),
	TEXT = Color3.fromRGB(234, 246, 255),
	TITLE_FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy),
	NUMBER_FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.SemiBold), -- le 0 se lit mieux
	BODY_FONT = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold),
}

-- Icônes dessinées à la main, en plus de celles de IconShapes
local MORE_ICONS = {
	Joueur = "15 4 10 17,13 5 14 15,12 7 16 11,13 23 14 13,10 24 20 12,7 26 26 10,5 29 30 7,4 32 32 4",
	Piece = "13 3 14 3,9 6 22 4,6 10 7 20,27 10 7 20,9 30 22 4,13 34 14 3,17 11 6 18",
	Inventaire = "14 3 12 4,11 5 4 8,25 5 4 8,7 11 26 9,5 22 30 14,16 20 8 7",
	Boutique = "5 5 30 5,3 10 34 8,6 18 4 18,30 18 4 18,10 32 20 4,14 21 12 8",
	Quetes = "8 4 24 4,8 8 4 28,28 8 4 28,12 32 16 4,15 13 10 3,15 19 10 3,15 25 7 3",
	Caisse = "4 9 32 8,6 19 28 16,17 15 6 9",
	Gant = "9 5 5 12,15 3 5 13,21 4 5 12,27 7 5 10,9 16 23 10,4 17 6 8,12 26 17 4,11 31 19 6",
	Effet = "18 2 4 11,18 27 4 11,2 18 11 4,27 18 11 4,8 8 5 5,27 8 5 5,8 27 5 5,27 27 5 5,16 16 8 8",
	Cadenas = "12 4 16 4,10 7 5 12,25 7 5 12,6 18 28 18",
	Echange = "4 11 22 5,22 6 5 15,26 9 4 9,29 11 3 5,14 25 22 5,13 20 5 15,10 23 4 9,8 25 3 5",
	Volume = "4 14 7 12,11 12 3 16,14 9 3 22,17 6 3 28,24 15 2 10,28 11 2 18,32 7 2 26",
}

local PANEL_TRANSPARENCY = 0.14

-- Les tailles sont pensées pour un écran de cette taille ; tout grandit ou rétrécit avec le vrai écran.
local REFERENCE = Vector2.new(1100, 560)
local MIN_SCALE, MAX_SCALE = 0.6, 1.3

export type Page = { Id: string, Title: string, Icon: string }

export type MenuOptions = {
	Height: number,
	Footer: number?, -- place gardée en bas pour un bouton
	Pages: { Page }?, -- les sous-menus, dans la colonne de gauche
	Color: Color3?,
	Width: number?, -- sans la colonne de gauche
	OnToggle: ((open: boolean) -> ())?,
}

export type Menu = {
	panel: Frame,
	title: TextLabel,
	page: string, -- le sous-menu affiché
	isOpen: () -> boolean,
	setOpen: (open: boolean) -> (),
	toggle: () -> (),
	openPage: (id: string) -> (), -- change de sous-menu, et ouvre le menu s'il est fermé
	refresh: () -> (), -- redessine la page si le menu est ouvert
	row: (order: number, text: string, plain: boolean?) -> Frame,
	slot: (order: number, height: number) -> Frame, -- une ligne vide, pour ce qu'on veut
	cards: (order: number, height: number) -> Frame, -- une grille de deux colonnes pour Ui.card
}

local closeCurrent: (() -> ())? = nil -- un seul menu ouvert à la fois
local scales: { [UIScale]: Vector2 } = {} -- taille maximum voulue, pour les grands panneaux

local function updateScale(scale: UIScale, limit: Vector2)
	local camera = Workspace.CurrentCamera
	if camera then
		local view = camera.ViewportSize
		local wanted = math.clamp(math.min(view.X / REFERENCE.X, view.Y / REFERENCE.Y), MIN_SCALE, MAX_SCALE)
		scale.Scale = math.min(wanted, view.X / limit.X, view.Y / limit.Y)
	end
end

-- Adapte la taille d'un élément à l'écran. `limit` : la place qu'il prend, pour toujours tenir en entier.
function Ui.autoScale(instance: GuiObject, limit: Vector2?)
	local scale = Instance.new("UIScale")
	scale.Parent = instance
	scales[scale] = limit or Vector2.one
	updateScale(scale, scales[scale])
end

RunService.RenderStepped:Connect(function()
	for scale, limit in scales do
		updateScale(scale, limit)
	end
end)

function Ui.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ClipToDeviceSafeArea = false -- voir Ui.cover
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
end

-- Un fond sur tout l'écran, même sous l'encoche d'un téléphone (le reste de l'interface l'évite).
function Ui.cover(item: GuiObject)
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.fromScale(0.5, 0.5)
	item.Size = UDim2.new(1, 200, 1, 80)
end

function Ui.isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

function Ui.isKeyboard(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

function Ui.round(instance: GuiObject, radius: number | UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if typeof(radius) == "UDim" then radius else UDim.new(0, radius :: number)
	corner.Parent = instance
end

local function border(instance: GuiObject, color: Color3, thickness: number, transparency: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Parent = instance
	return stroke
end

-- Fond bleu nuit et bord de couleur. `glow` ajoute la lumière du néon tout autour.
-- En majuscules, accents compris (string.upper les oublie).
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["ç"] = "Ç", ["ï"] = "Ï", ["ô"] = "Ô", ["œ"] = "Œ" }
function Ui.upper(text: string): string
	return (string.gsub(string.upper(text), utf8.charpattern, ACCENTS))
end

function Ui.neon(instance: GuiObject, color: Color3, radius: number | UDim, glow: boolean?): UIStroke
	instance.BackgroundColor3 = Ui.INK
	instance.BackgroundTransparency = PANEL_TRANSPARENCY
	instance.BorderSizePixel = 0
	Ui.round(instance, radius)
	if glow then
		for thickness, transparency in { [5] = 0.76, [10] = 0.9 } do
			local halo = Instance.new("Frame")
			halo.Name = "Halo"
			halo.Size = UDim2.fromScale(1, 1)
			halo.BackgroundTransparency = 1
			Ui.round(halo, radius)
			border(halo, color, thickness, transparency)
			halo.Parent = instance
		end
	end
	return border(instance, color, 2, 0)
end

function Ui.panel(parent: Instance, position: UDim2, size: UDim2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	Ui.neon(frame, color, 6, true)
	frame.Parent = parent
	return frame
end

-- Sur un téléphone tout rétrécit : les petits textes y grossissent, sans jamais dépasser leur case.
local SMALL_SCREEN = 450
local READABLE = 20
local small = false
local function readable(item: TextLabel | TextButton)
	if not small or item.TextSize >= READABLE or item.TextScaled or item.AutomaticSize ~= Enum.AutomaticSize.None then
		return
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = math.min(READABLE, item.TextSize + 6)
	limit.Parent = item
	item.TextScaled = true
end

-- L'écran n'a sa vraie taille qu'un peu après le lancement : ce qui est déjà créé grossit à ce moment-là.
RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y else 0
	if small or height < 100 or height > SMALL_SCREEN then
		return
	end
	small = true
	for _, item in Players.LocalPlayer:WaitForChild("PlayerGui"):GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and item:FindFirstAncestorOfClass("ScreenGui") then
			readable(item)
		end
	end
end)

function Ui.label(parent: Instance, text: string, position: UDim2, size: UDim2, textSize: number): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Position = position
	item.Size = size
	item.FontFace = Ui.BODY_FONT
	item.TextSize = textSize
	item.TextColor3 = Ui.TEXT
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextTruncate = Enum.TextTruncate.AtEnd
	item.Text = text
	readable(item)
	item.Parent = parent
	return item
end

-- Texte dans la police des titres, centré.
function Ui.title(parent: Instance, text: string, position: UDim2, size: UDim2, textSize: number): TextLabel
	local item = Ui.label(parent, text, position, size, textSize)
	item.FontFace = Ui.TITLE_FONT
	item.TextXAlignment = Enum.TextXAlignment.Center
	item.TextTruncate = Enum.TextTruncate.None
	return item
end

-- La lumière autour d'un texte. Renvoie le contour, pour pouvoir changer sa couleur.
function Ui.glowText(label: TextLabel, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = 0.25
	stroke.Parent = label
	return stroke
end

-- Une barre qui se remplit, `share` entre 0 et 1.
function Ui.bar(parent: Instance, position: UDim2, size: UDim2, share: number, color: Color3): Frame
	local back = Instance.new("Frame")
	back.Position = position
	back.Size = size
	back.BackgroundColor3 = Ui.ROW
	back.BorderSizePixel = 0
	Ui.round(back, UDim.new(0.5, 0))
	local fill = Instance.new("Frame")
	fill.Name = "Plein"
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	Ui.round(fill, UDim.new(0.5, 0))
	fill.Parent = back
	back.Parent = parent
	return fill
end

function Ui.icon(parent: Instance, name: string, position: UDim2, size: number, color: Color3): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Icone"
	icon.Position = position
	icon.Size = UDim2.fromOffset(size, size)
	icon.BackgroundTransparency = 1
	local grid = IconShapes.GRID
	local shape: string = (MORE_ICONS :: any)[name] or (ActionIcons :: any)[name] or (IconShapes :: any)[name]
	for x, y, width, height in string.gmatch(shape, "(%d+) (%d+) (%d+) (%d+)") do
		local part = Instance.new("Frame")
		part.BorderSizePixel = 0
		part.BackgroundColor3 = color
		part.Position = UDim2.fromScale(tonumber(x) :: number / grid, tonumber(y) :: number / grid)
		part.Size = UDim2.fromScale(tonumber(width) :: number / grid, tonumber(height) :: number / grid)
		part.Parent = icon
	end
	icon.Parent = parent
	return icon
end

function Ui.tint(icon: Frame, color: Color3)
	if icon:GetAttribute("Couleur") == color then
		return
	end
	icon:SetAttribute("Couleur", color)
	for _, part in icon:GetChildren() do
		(part :: Frame).BackgroundColor3 = color
	end
end

local quietUntil = 0

-- Pas deux petits bips collés, ni un bip de survol juste après un clic (la page se redessine sous la souris).
local function hoverSound()
	if os.clock() >= quietUntil then
		quietUntil = os.clock() + 0.05
		Sounds.play("MenuHover")
	end
end

local function clickSound()
	quietUntil = os.clock() + 0.2
	Sounds.play("MenuClick")
end

-- Au survol : le bord blanchit, le fond s'allume et un laser traverse le bouton.
local function onHover(item: TextButton, stroke: UIStroke, color: Color3)
	local function enter()
		hoverSound()
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 3
		item.BackgroundColor3 = Ui.INK:Lerp(color, 0.35)
		NeonFx.sweep(item, color, 0.35, 60)
	end
	local function leave()
		stroke.Color = color
		stroke.Thickness = 2
		item.BackgroundColor3 = Ui.INK
	end
	item.MouseEnter:Connect(enter)
	item.MouseLeave:Connect(leave)
	item.SelectionGained:Connect(enter)
	item.SelectionLost:Connect(leave)
end

function Ui.button(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	onClick: (() -> ())?
): TextButton
	local item = Instance.new("TextButton")
	item.Position = position
	item.Size = size
	item.FontFace = Ui.BODY_FONT
	item.TextSize = 17
	item.TextColor3 = Ui.TEXT
	item.Text = text
	readable(item)
	item.AutoButtonColor = false
	item.Selectable = onClick ~= nil
	local stroke = Ui.neon(item, color, 5)
	if onClick then
		item.Activated:Connect(function()
			clickSound()
			onClick()
		end)
		onHover(item, stroke, color)
	end
	item.Parent = parent
	return item
end

-- Le gros bouton rose, un seul par écran.
function Ui.mainButton(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	textSize: number,
	onClick: () -> ()
): (TextButton, TextLabel)
	local item = Ui.button(parent, "", position, size, Ui.PINK, onClick)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	Ui.round(fill, 5)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 77, 184), Color3.fromRGB(201, 18, 127))
	gradient.Rotation = 90
	gradient.Parent = fill
	NeonFx.runBorder(border(fill, Color3.fromRGB(255, 179, 224), 3, 0), Ui.PINK, Color3.fromRGB(255, 214, 90), 160)
	fill.Parent = item
	for thickness, transparency in { [7] = 0.65, [14] = 0.85 } do
		local halo = Instance.new("Frame")
		halo.Name = "Halo"
		halo.Size = UDim2.fromScale(1, 1)
		halo.BackgroundTransparency = 1
		Ui.round(halo, 5)
		local light = border(halo, Ui.PINK, thickness, transparency)
		if not NeonFx.isCalm() then
			-- La lumière du bouton respire.
			local info = TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			TweenService:Create(light, info, { Transparency = transparency - 0.3, Thickness = thickness + 4 }):Play()
		end
		halo.ZIndex = 0
		halo.Parent = item
	end
	local label = Ui.title(item, text, UDim2.new(), UDim2.fromScale(1, 1), textSize)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.ZIndex = 2
	return item, label
end

-- Une barre qu'on fait glisser. `onChange` reçoit une valeur entre 0 et 1.
-- Renvoie une fonction qui place le curseur.
function Ui.slider(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	onChange: (alpha: number) -> ()
): (alpha: number) -> ()
	local track = Instance.new("TextButton")
	track.Name = "Barre"
	track.Position = position
	track.Size = size
	track.BackgroundTransparency = 1
	track.Text = ""
	track.Selectable = false
	track.Parent = parent
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.Position = UDim2.fromScale(0, 0.5)
	line.Size = UDim2.new(1, 0, 0, 8)
	line.BackgroundColor3 = Ui.INK
	Ui.round(line, 4)
	line.Parent = track
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Ui.BLUE
	Ui.round(fill, 4)
	fill.Parent = line
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(20, 20)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	Ui.round(knob, 10)
	knob.Parent = line

	local function drag(input: InputObject)
		if track.AbsoluteSize.X > 0 then
			onChange(math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1))
		end
	end
	track.InputBegan:Connect(function(input: InputObject)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		clickSound()
		drag(input)
		local moved = UserInputService.InputChanged:Connect(function(change: InputObject)
			if
				change == input or (not touch and change.UserInputType == Enum.UserInputType.MouseMovement)
			then
				drag(change)
			end
		end)
		local ended: RBXScriptConnection
		ended = UserInputService.InputEnded:Connect(function(finished: InputObject)
			if finished == input or (not touch and finished.UserInputType == input.UserInputType) then
				moved:Disconnect()
				ended:Disconnect()
			end
		end)
	end)

	return function(alpha)
		fill.Size = UDim2.fromScale(alpha, 1)
		knob.Position = UDim2.fromScale(alpha, 0.5)
	end
end

-- Une grande carte à choisir : gros titre, petite phrase et icône. `count` répète l'icône, en plus petit.
function Ui.card(
	parent: Instance,
	order: number,
	title: string,
	text: string,
	icon: string,
	color: Color3,
	onClick: () -> (),
	count: number?
): TextButton
	local item = Ui.button(parent, "", UDim2.new(), UDim2.new(), color, onClick)
	item.LayoutOrder = order
	local heading = Ui.title(item, title, UDim2.fromOffset(18, 16), UDim2.new(1, -90, 0, 44), if #title > 4 then 25 else 40)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextColor3 = Color3.new(1, 1, 1)
	Ui.glowText(heading, color, 3)
	local note = Ui.label(item, text, UDim2.new(0, 18, 1, -40), UDim2.new(1, -36, 0, 26), 17)
	note.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.55)
	if count then
		for index = 1, count do
			Ui.icon(item, icon, UDim2.new(1, -16 - index * 34, 0, 20), 34, color)
		end
	else
		Ui.icon(item, icon, UDim2.new(1, -66, 0, 14), 48, color)
	end
	-- Deux coins épais, comme un viseur
	for _, corner in { { 0, 0 }, { 1, 1 } } do
		for _, size in { UDim2.fromOffset(26, 4), UDim2.fromOffset(4, 26) } do
			local edge = Instance.new("Frame")
			edge.AnchorPoint = Vector2.new(corner[1], corner[2])
			edge.Position = UDim2.fromScale(corner[1], corner[2])
			edge.Size = size
			edge.BackgroundColor3 = color
			edge.BorderSizePixel = 0
			edge.Parent = item
		end
	end
	return item
end

-- Un interrupteur oui / non.
function Ui.switch(parent: Instance, position: UDim2, on: boolean, onClick: () -> ()): TextButton
	local color = if on then Ui.GREEN else Ui.GREY
	local item = Ui.button(parent, "", position, UDim2.fromOffset(76, 34), color, onClick)
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new(if on then 1 else 0, if on then -19 else 19, 0.5, 0)
	knob.Size = UDim2.fromOffset(24, 24)
	knob.BackgroundColor3 = color
	Ui.round(knob, 4)
	knob.Parent = item
	local label = Ui.title(item, if on then "OUI" else "NON", UDim2.fromOffset(if on then 6 else 34, 0), UDim2.new(0, 36, 1, 0), 13)
	label.TextColor3 = color
	return item
end

local HEADER = 78
local SIDEBAR = 190
local TAB_HEIGHT = 54

-- Un menu au centre de l'écran, avec les lasers derrière. `draw` remplit la page ouverte (menu.page).
function Ui.menu(gui: ScreenGui, options: MenuOptions, draw: () -> ()): Menu
	local color = options.Color or Ui.BLUE
	local pages = options.Pages or {}
	local footer = options.Footer or 0
	local left = if #pages > 0 then SIDEBAR else 0
	local width, height = (options.Width or 580) + left, options.Height

	-- Fond : libère la souris (Modal) et ferme le menu quand on clique à côté
	local backdrop = Instance.new("TextButton")
	Ui.cover(backdrop)
	backdrop.BackgroundColor3 = Color3.fromRGB(4, 5, 18)
	backdrop.BackgroundTransparency = 0.3
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Visible = false
	backdrop.Parent = gui
	local show = NeonFx.backdrop(backdrop, color, if color == Ui.PINK then Ui.BLUE else Ui.PINK)

	-- Le panneau s'ouvre en hauteur. Son contenu garde sa taille, il est seulement découvert.
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(width, height)
	panel.ZIndex = 2
	NeonFx.runBorder(Ui.neon(panel, color, 6, true), color, if color == Ui.PINK then Ui.BLUE else Ui.PINK)
	panel.BackgroundTransparency = 0.06
	panel.Parent = backdrop
	Ui.autoScale(panel, Vector2.new(width + 40, height + 16))
	local window = Instance.new("TextButton") -- un bouton, pour que cliquer dessus ne ferme pas le menu
	window.Size = UDim2.fromScale(1, 1)
	window.BackgroundTransparency = 1
	window.Text = ""
	window.AutoButtonColor = false
	window.Selectable = false
	window.ClipsDescendants = true
	window.Parent = panel
	local content = Instance.new("Frame")
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(width, height)
	content.BackgroundTransparency = 1
	content.Parent = window

	-- Sous le titre, un trait de laser
	local ruler = Instance.new("Frame")
	ruler.Position = UDim2.fromOffset(24, HEADER - 14)
	ruler.Size = UDim2.new(1, -48, 0, 2)
	ruler.BackgroundColor3 = Color3.new(1, 1, 1)
	ruler.BorderSizePixel = 0
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(color, Ui.PINK)
	shade.Transparency = NumberSequence.new(0, 0.8)
	shade.Parent = ruler
	ruler.Parent = content

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(24 + left, HEADER)
	list.Size = UDim2.new(1, -40 - left, 1, -HEADER - 18 - footer)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = color
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = content
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local inset = Instance.new("UIPadding") -- sinon le bord lumineux des cartes est coupé
	inset.PaddingTop, inset.PaddingLeft = UDim.new(0, 4), UDim.new(0, 4)
	inset.PaddingBottom = UDim.new(0, 4)
	inset.Parent = list

	local open = false
	local changes = 0 -- pour savoir si le menu a été rouvert pendant qu'il se fermait
	local arriving, arrived = false, 0 -- les lignes entrent en glissant seulement quand la page change
	local menu = {} :: Menu
	menu.panel = content
	menu.page = if pages[1] then pages[1].Id else ""
	menu.title = Ui.title(content, "", UDim2.fromOffset(26, 14), UDim2.new(1, -100, 0, 42), 32)
	menu.title.TextXAlignment = Enum.TextXAlignment.Left
	menu.title.TextColor3 = Color3.new(1, 1, 1)
	Ui.glowText(menu.title, color, 3)

	-- La colonne des sous-menus, avec une lumière qui glisse jusqu'à la page choisie
	local tabs: { [string]: { Label: TextLabel, Icon: Frame, Y: number } } = {}
	local cursor = Instance.new("Frame")
	cursor.Name = "Curseur"
	cursor.Position = UDim2.fromOffset(20, HEADER + 4)
	cursor.Size = UDim2.fromOffset(SIDEBAR - 20, TAB_HEIGHT - 8)
	cursor.BackgroundColor3 = Ui.PINK
	cursor.BorderSizePixel = 0
	cursor.Visible = #pages > 0
	local cursorShade = Instance.new("UIGradient")
	cursorShade.Transparency = NumberSequence.new(0.35, 0.95)
	cursorShade.Parent = cursor
	local cursorEdge = Instance.new("Frame")
	cursorEdge.Size = UDim2.new(0, 4, 1, 0)
	cursorEdge.BackgroundColor3 = Color3.new(1, 1, 1)
	cursorEdge.BorderSizePixel = 0
	border(cursorEdge, Ui.PINK, 3, 0.3)
	cursorEdge.Parent = cursor
	cursor.Parent = content
	for index, page in pages do
		local y = HEADER + 4 + (index - 1) * TAB_HEIGHT
		local tab = Instance.new("TextButton")
		tab.Name = page.Id
		tab.Position = UDim2.fromOffset(20, y)
		tab.Size = UDim2.fromOffset(SIDEBAR - 20, TAB_HEIGHT - 8)
		tab.BackgroundColor3 = Ui.ROW
		tab.BackgroundTransparency = 0.7
		tab.BorderSizePixel = 0
		tab.Text = ""
		tab.AutoButtonColor = false
		tab.ZIndex = 2
		tab.Parent = content
		local icon = Ui.icon(tab, page.Icon, UDim2.fromOffset(16, 11), 24, Ui.SKY)
		local label = Ui.title(tab, page.Title, UDim2.fromOffset(50, 0), UDim2.new(1, -52, 1, 0), 16)
		label.TextXAlignment = Enum.TextXAlignment.Left
		tabs[page.Id] = { Label = label, Icon = icon, Y = y }
		tab.MouseEnter:Connect(function()
			hoverSound()
			tab.BackgroundTransparency = 0.4
			NeonFx.sweep(tab, Ui.PINK, 0.3, 50)
		end)
		tab.MouseLeave:Connect(function()
			tab.BackgroundTransparency = 0.7
		end)
		tab.Activated:Connect(function()
			clickSound()
			menu.openPage(page.Id)
		end)
	end

	local function showTab(instant: boolean)
		for id, tab in tabs do
			local chosen = id == menu.page
			tab.Label.TextColor3 = if chosen then Color3.new(1, 1, 1) else Ui.SKY
			Ui.tint(tab.Icon, if chosen then Color3.new(1, 1, 1) else Ui.SKY)
		end
		local tab = tabs[menu.page]
		if tab then
			local place = UDim2.fromOffset(20, tab.Y)
			local info = TweenInfo.new(if instant then 0 else 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			TweenService:Create(cursor, info, { Position = place }):Play()
		end
	end

	local function redraw()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		draw()
	end

	local function arrive()
		arriving, arrived = not NeonFx.isCalm(), 0
		list.CanvasPosition = Vector2.zero
		redraw()
		arriving = false
		NeonFx.sweep(list, color, 0.4, 160)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = list:FindFirstChildWhichIsA("TextButton", true)
		end
	end

	-- La place d'une ligne dans la liste. Ce qu'on met dedans arrive en glissant depuis la droite.
	local function slot(order: number, size: number): Frame
		local holder = Instance.new("Frame")
		holder.Size = UDim2.new(1, -12, 0, size)
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = order
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BorderSizePixel = 0
		frame.Parent = holder
		if arriving then
			arrived += 1
			frame.Position = UDim2.fromScale(1.05, 0)
			local info = TweenInfo.new(
				0.32,
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out,
				0,
				false,
				math.min(arrived, 10) * 0.035
			)
			TweenService:Create(frame, info, { Position = UDim2.new() }):Play()
		end
		holder.Parent = list
		return frame
	end

	menu.slot = slot
	local function close()
		menu.setOpen(false)
	end

	function menu.isOpen()
		return open
	end

	function menu.setOpen(value)
		if value == open then
			return
		end
		if value and closeCurrent then
			closeCurrent()
		end
		open = value
		changes += 1
		quietUntil = os.clock() + 0.2
		Sounds.play(if open then "MenuOpen" else "MenuClose")
		closeCurrent = if open then close else nil
		backdrop.Modal = open -- la souris est rendue au jeu tout de suite
		show.setOpen(open)
		if options.OnToggle then
			options.OnToggle(open)
		end
		if open then
			backdrop.Visible = true
			showTab(true)
			panel.Size = UDim2.fromOffset(width, if NeonFx.isCalm() then height else 6)
			local info = TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			TweenService:Create(panel, info, { Size = UDim2.fromOffset(width, height) }):Play()
			arrive()
		else
			GuiService.SelectedObject = nil
			local change = changes
			local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local tween = TweenService:Create(panel, info, { Size = UDim2.fromOffset(width, 4) })
			tween:Play()
			task.delay(0.12, function()
				if change == changes then
					backdrop.Visible = false
				end
			end)
		end
	end

	function menu.toggle()
		menu.setOpen(not open)
	end

	function menu.openPage(id)
		local changed = menu.page ~= id
		menu.page = id
		if not open then
			menu.setOpen(true)
		elseif changed then
			showTab(false)
			arrive()
		end
	end

	function menu.refresh()
		if open then
			local position = list.CanvasPosition
			redraw()
			list.CanvasPosition = position
		end
	end

	function menu.row(order, text, plain)
		local frame = slot(order, 46)
		frame.BackgroundColor3 = Ui.ROW
		frame.BackgroundTransparency = if plain then 1 else 0.35
		Ui.round(frame, 4)
		local label = Ui.label(
			frame,
			text,
			UDim2.fromOffset(14, 0),
			UDim2.new(1, if plain then -14 else -170, 1, 0),
			18
		)
		label.TextColor3 = if plain then Ui.SKY else Ui.TEXT
		if not plain then
			local edge = Instance.new("Frame")
			edge.Size = UDim2.new(0, 3, 1, 0)
			edge.BackgroundColor3 = color
			edge.BorderSizePixel = 0
			edge.Parent = frame
		end
		return frame
	end

	function menu.cards(order, size)
		local frame = slot(order, size)
		frame.BackgroundTransparency = 1
		local grid = Instance.new("UIGridLayout")
		grid.CellPadding = UDim2.fromOffset(14, 14)
		grid.CellSize = UDim2.new(0.5, -7, 0, 128)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = frame
		return frame
	end

	local cross = Ui.button(content, "", UDim2.new(1, -62, 0, 14), UDim2.fromOffset(38, 38), Ui.PINK, close)
	Ui.icon(cross, "Fermer", UDim2.fromOffset(8, 8), 22, Ui.ROSE)
	backdrop.Activated:Connect(close)
	return menu
end

return Ui
