--!strict
-- Le style néon de toutes les interfaces : couleurs, polices, panneaux, boutons, icônes et menus.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local IconShapes = require(script.Parent.IconShapes)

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

local PANEL_TRANSPARENCY = 0.14

-- Les tailles sont pensées pour un écran de cette taille ; tout grandit ou rétrécit avec le vrai écran.
local REFERENCE = Vector2.new(1100, 560)
local MIN_SCALE, MAX_SCALE = 0.6, 1.3

export type Menu = {
	panel: TextButton,
	title: TextLabel,
	isOpen: () -> boolean,
	setOpen: (open: boolean) -> (),
	toggle: () -> (),
	clear: () -> (),
	row: (order: number, text: string, plain: boolean?) -> Frame,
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
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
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

function Ui.icon(parent: Instance, name: string, position: UDim2, size: number, color: Color3): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Icone"
	icon.Position = position
	icon.Size = UDim2.fromOffset(size, size)
	icon.BackgroundTransparency = 1
	local grid = IconShapes.GRID
	for x, y, width, height in string.gmatch((IconShapes :: any)[name], "(%d+) (%d+) (%d+) (%d+)") do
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

local function onHover(item: TextButton, stroke: UIStroke, color: Color3)
	item.MouseEnter:Connect(function()
		stroke.Color = Color3.new(1, 1, 1)
	end)
	item.MouseLeave:Connect(function()
		stroke.Color = color
	end)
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
	item.AutoButtonColor = onClick ~= nil
	item.Selectable = onClick ~= nil
	local stroke = Ui.neon(item, color, 5)
	if onClick then
		item.Activated:Connect(function()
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
	border(fill, Color3.fromRGB(255, 179, 224), 2, 0)
	fill.Parent = item
	for thickness, transparency in { [7] = 0.65, [14] = 0.85 } do
		local halo = Instance.new("Frame")
		halo.Name = "Halo"
		halo.Size = UDim2.fromScale(1, 1)
		halo.BackgroundTransparency = 1
		Ui.round(halo, 5)
		border(halo, Ui.PINK, thickness, transparency)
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

-- Un panneau au centre de l'écran avec une liste qui défile. `onToggle` est appelé à l'ouverture et à la fermeture.
-- `footer` : place gardée en bas pour un bouton.
function Ui.menu(gui: ScreenGui, height: number, footer: number, onToggle: (open: boolean) -> ()): Menu
	-- Fond : libère la souris (Modal) et ferme le menu quand on clique à côté
	local backdrop = Instance.new("TextButton")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(4, 5, 18)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Modal = true
	backdrop.Visible = false
	backdrop.Parent = gui

	local width = 580
	local panel = Instance.new("TextButton") -- un bouton, pour que cliquer dessus ne ferme pas le menu
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(width, height)
	panel.Text = ""
	panel.AutoButtonColor = false
	panel.Selectable = false
	Ui.neon(panel, Ui.BLUE, 6, true)
	panel.Parent = backdrop
	Ui.autoScale(panel, Vector2.new(width + 40, height + 40))

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(24, 72)
	list.Size = UDim2.new(1, -40, 1, -90 - footer)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = Ui.BLUE
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local open = false
	local menu = {} :: Menu
	menu.panel = panel
	menu.title = Ui.title(panel, "", UDim2.fromOffset(26, 16), UDim2.new(1, -100, 0, 42), 30)
	menu.title.TextXAlignment = Enum.TextXAlignment.Left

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
		closeCurrent = if open then close else nil
		backdrop.Visible = open
		onToggle(open)
		local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		GuiService.SelectedObject = if open and usesGamepad
			then list:FindFirstChildWhichIsA("TextButton", true)
			else nil
	end

	function menu.toggle()
		menu.setOpen(not open)
	end

	function menu.clear()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end

	function menu.row(order, text, plain)
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(1, -12, 0, 46)
		frame.BackgroundColor3 = Ui.ROW
		frame.BackgroundTransparency = if plain then 1 else 0.35
		frame.LayoutOrder = order
		Ui.round(frame, 4)
		local label = Ui.label(
			frame,
			text,
			UDim2.fromOffset(14, 0),
			UDim2.new(1, if plain then -14 else -170, 1, 0),
			18
		)
		label.TextColor3 = if plain then Ui.SKY else Ui.TEXT
		frame.Parent = list
		return frame
	end

	local cross = Ui.button(panel, "", UDim2.new(1, -62, 0, 18), UDim2.fromOffset(38, 38), Ui.PINK, close)
	Ui.icon(cross, "Fermer", UDim2.fromOffset(8, 8), 22, Ui.ROSE)
	backdrop.Activated:Connect(close)
	return menu
end

return Ui
