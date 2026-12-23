--!strict
-- Les boutons du téléphone, autour du bouton de saut de Roblox (en bas à droite).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(script.Parent.CameraController)
local CombatController = require(script.Parent.CombatController)
local EndScreen = require(script.Parent.EndScreen)
local MovementController = require(script.Parent.MovementController)
local Place = require(script.Parent.Place)
local Ui = require(script.Parent.Ui)

type Layout = {
	Name: string, -- l'action, comme dans Controls.luau
	Title: string,
	X: number, -- centre du bouton, depuis le coin en bas à droite
	Y: number,
	Size: number,
	Combat: boolean, -- caché au lobby, pour laisser la place à la barre de boutons
}

local LAYOUT: { Layout } = {
	{ Name = "Poing", Title = "POING", X = 198, Y = 140, Size = 100, Combat = true },
	{ Name = "Kick", Title = "KICK", X = 286, Y = 92, Size = 76, Combat = true },
	{ Name = "Accroupi", Title = "GLISSE", X = 196, Y = 42, Size = 76, Combat = true },
	{ Name = "Esquive", Title = "DASH", X = 274, Y = 190, Size = 76, Combat = false },
	{ Name = "Garde", Title = "GARDE", X = 164, Y = 230, Size = 76, Combat = true },
	{ Name = "Inspecter", Title = "GANTS", X = 72, Y = 232, Size = 64, Combat = false },
}
local ICONS = { Poing = "Poing", Kick = "PiedAvant", Accroupi = "Glisse", Esquive = "Dash", Garde = "Garde", Inspecter = "Gant" }

-- Centre du bouton de saut dans ce dessin, depuis le même coin. Sur tablette Roblox le met plus haut.
local JUMP_CENTER = Vector2.new(100, 92)

type Button = {
	Layout: Layout,
	Item: TextButton,
	Stroke: UIStroke,
	Icon: Frame,
	AirIcon: Frame?, -- à la place de l'autre quand on est en l'air
	Title: TextLabel,
	Wait: TextLabel,
}

local TouchButtons = {}
local enabled = false
local handlers: { [string]: (pressed: boolean, input: InputObject) -> () } = {}

function TouchButtons.connect(name: string, run: (pressed: boolean, input: InputObject) -> ())
	handlers[name] = run
end

function TouchButtons.setEnabled(value: boolean)
	enabled = value
end

local function circle(
	item: GuiObject,
	color: Color3,
	iconName: string,
	title: string,
	size: number
): (UIStroke, Frame, TextLabel)
	local stroke = Ui.neon(item, color, UDim.new(0.5, 0))
	item.BackgroundTransparency = 0.4
	local iconSize = math.round(size * 0.44)
	local icon = Ui.icon(
		item,
		iconName,
		UDim2.new(0.5, -iconSize // 2, 0.5, -iconSize // 2 - 7),
		iconSize,
		if color == Ui.PINK then Color3.fromRGB(255, 211, 238) else Ui.TEXT
	)
	local label = Ui.title(item, title, UDim2.new(0, 0, 0.5, iconSize // 2 - 7), UDim2.new(1, 0, 0, 20), 12)
	return stroke, icon, label
end

local function createButton(parent: Instance, layout: Layout): Button
	local item = Instance.new("TextButton")
	item.Name = layout.Name
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.new(1, -layout.X, 1, -layout.Y)
	item.Size = UDim2.fromOffset(layout.Size, layout.Size)
	item.Text = ""
	item.AutoButtonColor = false
	local color = if layout.Name == "Poing" then Ui.PINK else Ui.BLUE
	local stroke, icon, title = circle(item, color, ICONS[layout.Name], layout.Title, layout.Size)
	local airIcon = if layout.Name == "Kick" then Ui.icon(item, "PiedSol", icon.Position, icon.Size.X.Offset, Ui.TEXT) else nil
	local wait = Ui.title(item, "", UDim2.new(), UDim2.fromScale(1, 1), 24)
	item.Parent = parent

	item.InputBegan:Connect(function(input: InputObject)
		local run = handlers[layout.Name]
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			or input.UserInputState ~= Enum.UserInputState.Begin
			or not run
		then
			return
		end
		item.BackgroundTransparency = 0.1
		run(true, input)
		-- On suit le doigt : le relâchement compte même s'il a glissé à côté du bouton.
		local ended: RBXScriptConnection
		ended = UserInputService.TouchEnded:Connect(function(finished: InputObject)
			if finished == input then
				ended:Disconnect()
				item.BackgroundTransparency = 0.4
				run(false, input)
			end
		end)
	end)
	return {
		Layout = layout,
		Item = item,
		Stroke = stroke,
		Icon = icon,
		AirIcon = airIcon,
		Title = title,
		Wait = wait,
	}
end

local function waitTime(name: string): number
	if name == "Kick" then
		return CombatController.cooldown(
			if MovementController.isAirborne() then "GroundSlam" else "FrontKick"
		)
	end
	if name == "Garde" then
		return CombatController.cooldown("Block")
	end
	return if name == "Esquive" then CombatController.cooldown("Dodge") else 0
end

local function update(button: Button)
	local wait = waitTime(button.Layout.Name)
	local ready = wait <= 0
	local color = if not ready then Ui.GREY elseif button.Layout.Name == "Poing" then Ui.PINK else Ui.BLUE
	button.Stroke.Color = color
	local air = button.AirIcon ~= nil and MovementController.isAirborne()
	button.Icon.Visible = ready and not air
	if button.AirIcon then
		button.AirIcon.Visible = ready and air
	end
	button.Title.Visible = ready
	button.Wait.Text = if ready then "" else string.format("%.1f", wait)
	if button.Layout.Name == "Kick" then
		button.Title.Text = if MovementController.isAirborne() then "IMPACT" else "KICK"
	end
end

-- Le bouton de saut de Roblox reste, on lui donne juste notre style.
local jumpButton: GuiObject? = nil
local function styleJumpButton(item: Instance)
	if item.Name ~= "JumpButton" or not item:IsA("ImageButton") or item:FindFirstChild("Neon") then
		return
	end
	jumpButton = item
	item.ImageTransparency = 1
	local skin = Instance.new("Frame")
	skin.Name = "Neon"
	skin.Size = UDim2.fromScale(1, 1)
	circle(skin, Ui.BLUE, "Saut", "", 70)
	skin.Parent = item
end

function TouchButtons.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Ui.screen("RumblersTouch", 1)
	local area = Instance.new("Frame")
	area.AnchorPoint = Vector2.new(1, 1)
	area.Position = UDim2.fromScale(1, 1)
	area.Size = UDim2.fromOffset(340, 280)
	area.BackgroundTransparency = 1
	area.Parent = gui
	Ui.autoScale(area)
	local buttons: { Button } = {}
	for _, layout in LAYOUT do
		table.insert(buttons, createButton(area, layout))
	end

	for _, item in playerGui:GetDescendants() do
		styleJumpButton(item)
	end
	playerGui.DescendantAdded:Connect(styleJumpButton)

	RunService.RenderStepped:Connect(function()
		area.Visible = enabled and Ui.isTouch() and not EndScreen.visible and not CameraController.spectating
		if area.Visible then
			if jumpButton then
				local corner = jumpButton.AbsolutePosition
					+ jumpButton.AbsoluteSize / 2
					+ JUMP_CENTER * (area.AbsoluteSize.X / area.Size.X.Offset)
				local offset = (corner - gui.AbsolutePosition - gui.AbsoluteSize):Min(Vector2.zero)
				area.Position = UDim2.new(1, offset.X, 1, offset.Y)
			end
			local lobby = Place.inLobby()
			for _, button in buttons do
				button.Item.Visible = not (lobby and button.Layout.Combat)
				update(button)
			end
		end
	end)
	gui.Parent = playerGui
end

return TouchButtons
