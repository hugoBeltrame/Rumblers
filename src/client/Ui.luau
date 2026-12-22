--!strict
-- Petites pièces d'interface partagées par les menus.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Ui = {
	PANEL = Color3.fromRGB(238, 240, 245),
	INK = Color3.fromRGB(45, 50, 65),
	BLUE = Color3.fromRGB(80, 160, 255),
	GREEN = Color3.fromRGB(75, 195, 110),
	RED = Color3.fromRGB(235, 85, 85),
	GREY = Color3.fromRGB(165, 170, 182),
}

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

function Ui.screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = order
	return gui
end

function Ui.round(instance: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

function Ui.label(parent: Instance, text: string, position: UDim2, size: UDim2, textSize: number): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Position = position
	item.Size = size
	item.Font = Enum.Font.FredokaOne
	item.TextSize = textSize
	item.TextColor3 = Ui.INK
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextTruncate = Enum.TextTruncate.AtEnd
	item.Text = text
	item.Parent = parent
	return item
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
	item.BackgroundColor3 = color
	item.Font = Enum.Font.FredokaOne
	item.TextSize = 18
	item.TextColor3 = Color3.new(1, 1, 1)
	item.Text = text
	item.AutoButtonColor = onClick ~= nil
	item.Selectable = onClick ~= nil
	Ui.round(item, 8)
	if onClick then
		item.Activated:Connect(function()
			onClick()
		end)
	end
	item.Parent = parent
	return item
end

-- Un panneau au centre de l'écran avec une liste qui défile. `onToggle` est appelé à l'ouverture et à la fermeture.
function Ui.menu(gui: ScreenGui, height: number, onToggle: (open: boolean) -> ()): Menu
	-- Fond : libère la souris (Modal) et ferme le menu quand on clique à côté
	local backdrop = Instance.new("TextButton")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.6
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Modal = true
	backdrop.Visible = false
	backdrop.Parent = gui

	local panel = Instance.new("TextButton") -- un bouton, pour que cliquer dessus ne ferme pas le menu
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(460, height)
	panel.BackgroundColor3 = Ui.PANEL
	panel.Text = ""
	panel.AutoButtonColor = false
	panel.Selectable = false
	panel.Parent = backdrop
	Ui.round(panel, 14)
	local scale = Instance.new("UIScale")
	scale.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(20, 58)
	list.Size = UDim2.new(1, -40, 1, -128)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Ui.GREY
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
	menu.title = Ui.label(panel, "", UDim2.fromOffset(24, 14), UDim2.new(1, -90, 0, 34), 28)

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
		frame.Size = UDim2.new(1, -10, 0, 46)
		frame.BackgroundColor3 = Color3.new(1, 1, 1)
		frame.BackgroundTransparency = if plain then 1 else 0
		frame.LayoutOrder = order
		Ui.round(frame, 8)
		Ui.label(frame, text, UDim2.fromOffset(14, 0), UDim2.new(1, if plain then -14 else -160, 1, 0), 18)
		frame.Parent = list
		return frame
	end

	Ui.button(panel, "X", UDim2.new(1, -56, 0, 14), UDim2.fromOffset(36, 36), Ui.GREY, close)
	backdrop.Activated:Connect(close)
	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		if open and camera then
			scale.Scale = math.min(1, camera.ViewportSize.Y / (height + 60))
		end
	end)
	return menu
end

return Ui
