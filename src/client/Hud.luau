--!strict
-- Interface de combat : vie, blocage, viseur, charge, coups à la suite et temps d'attente des coups spéciaux.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Announcer = require(script.Parent.Announcer)
local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local CombatController = require(script.Parent.CombatController)
local Effects = require(script.Parent.Effects)
local EndScreen = require(script.Parent.EndScreen)
local LocalFighter = require(script.Parent.LocalFighter)
local MatchHud = require(script.Parent.MatchHud)
local Place = require(script.Parent.Place)
local Spectator = require(script.Parent.Spectator)
local Ui = require(script.Parent.Ui)

local COMBO_TIME = 1.6 -- temps maximum entre deux coups réussis pour continuer la série

local Hud = {}

local function bar(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	color: Color3,
	glow: boolean
): (Frame, Frame)
	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = position
	back.Size = size
	if glow then
		Ui.neon(back, color, 5, true)
	else
		back.BackgroundColor3 = Ui.INK
		back.BackgroundTransparency = 0.2
		Ui.round(back, 3)
	end
	back.Parent = parent

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	Ui.round(fill, if glow then 4 else 3)
	fill.Parent = back
	return back, fill
end

type Ability = {
	Id: string,
	Action: string,
	Box: Frame,
	Stroke: UIStroke,
	Icon: Frame,
	Key: TextLabel,
	Wait: TextLabel,
}

-- Une case par coup spécial, en bas à droite (sur téléphone, c'est sur les boutons).
local function createAbility(
	parent: Instance,
	index: number,
	icon: string,
	id: string,
	action: string
): Ability
	local box = Instance.new("Frame")
	box.Position = UDim2.fromOffset((index - 1) * 82, 0)
	box.Size = UDim2.fromOffset(70, 70)
	local stroke = Ui.neon(box, Ui.BLUE, 6)
	box.Parent = parent
	local picture = Ui.icon(box, icon, UDim2.new(0.5, -21, 0, 5), 42, Ui.SKY)
	local wait = Ui.title(box, "", UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 36), 22)
	local key = Ui.title(box, "", UDim2.new(0, 0, 1, -22), UDim2.new(1, 0, 0, 20), 13)
	return { Id = id, Action = action, Box = box, Stroke = stroke, Icon = picture, Key = key, Wait = wait }
end

function Hud.start()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	-- « Réinitialiser le personnage » permettrait d'éviter un K.O. pendant un duel.
	task.spawn(function()
		while not pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) do
			task.wait(0.5) -- Roblox n'est pas toujours prêt tout de suite
		end
	end)

	local gui = Ui.screen("RumblersHud", 0)

	local life = Instance.new("Frame")
	life.Name = "Vie"
	life.AnchorPoint = Vector2.new(0.5, 1)
	life.Position = UDim2.new(0.5, 0, 1, -22)
	life.Size = UDim2.fromOffset(340, 50)
	life.BackgroundTransparency = 1
	life.Parent = gui
	Ui.autoScale(life)
	local healthBack, health = bar(life, UDim2.fromScale(0.5, 1), UDim2.fromOffset(340, 30), Ui.BLUE, true)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(120, 210, 235), Color3.new(1, 1, 1))
	gradient.Parent = health
	local healthText = Ui.title(healthBack, "", UDim2.new(), UDim2.fromScale(1, 1), 18)
	healthText.ZIndex = 2
	Ui.glowText(healthText, Ui.INK, 2)
	local _, guard = bar(life, UDim2.new(0.5, 0, 1, -38), UDim2.fromOffset(260, 10), Ui.PINK, false)
	local chargeBack, charge = bar(gui, UDim2.new(0.5, 0, 0.5, 46), UDim2.fromOffset(110, 8), Ui.PINK, false)

	local abilities = Instance.new("Frame")
	abilities.AnchorPoint = Vector2.new(1, 1)
	abilities.Position = UDim2.new(1, -24, 1, -22)
	abilities.Size = UDim2.fromOffset(316, 70)
	abilities.BackgroundTransparency = 1
	abilities.Parent = gui
	Ui.autoScale(abilities)
	local boxes = {
		createAbility(abilities, 1, "Garde", "Block", "Garde"),
		createAbility(abilities, 2, "PiedAvant", "FrontKick", "Kick"),
		createAbility(abilities, 3, "PiedSol", "GroundSlam", "Kick"),
		createAbility(abilities, 4, "Dash", "Dodge", "Esquive"),
	}

	-- Les coups réussis à la suite, à droite du viseur
	local combo = Instance.new("Frame")
	combo.Position = UDim2.fromScale(0.62, 0.3)
	combo.Size = UDim2.fromOffset(120, 72)
	combo.BackgroundTransparency = 1
	combo.Parent = gui
	Ui.autoScale(combo)
	local comboCount = Ui.title(combo, "", UDim2.new(), UDim2.new(1, 0, 0, 48), 42)
	Ui.glowText(comboCount, Ui.PINK, 3)
	local comboWord = Ui.title(combo, "COMBO", UDim2.fromOffset(0, 48), UDim2.new(1, 0, 0, 20), 15)
	comboWord.TextColor3 = Ui.ROSE

	MatchHud.start(gui)
	Announcer.start(gui)
	Spectator.start(gui)

	local crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.BorderSizePixel = 0
	Ui.round(crosshair, UDim.new(1, 0))
	crosshair.Parent = gui

	local markerUntil = 0
	local hits, comboUntil = 0, 0
	Effects.onHitMarker = function()
		local now = os.clock()
		markerUntil = now + 0.12
		hits = if now < comboUntil then hits + 1 else 1
		comboUntil = now + COMBO_TIME
		comboCount.Text = `x{hits}`
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	RunService.RenderStepped:Connect(function()
		gui.Enabled = not EndScreen.visible and not CameraController.paused
		local fighting = not Place.inLobby()
		life.Visible = fighting
		local current = LocalFighter.current
		local alive = current ~= nil and not LocalFighter.isKnockedOut()
		local points = if current and alive then current.Humanoid.Health else 0
		local share = if current then points / current.Humanoid.MaxHealth else 0
		-- En spectateur, c'est la vie de l'allié qu'on regarde.
		local watched = Spectator.humanoid()
		if watched then
			points = if Spectator.watching() then watched.Health else 0
			share = points / watched.MaxHealth
		end
		health.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		health.BackgroundColor3 = if share < 0.3 then Ui.PINK else Ui.BLUE
		healthText.Text = tostring(math.ceil(points))
		guard.Size = UDim2.fromScale(CombatController.blockAlpha(), 1)
		guard.BackgroundColor3 = if CombatController.cooldown("Block") > 0 then Ui.GREY else Ui.PINK

		local alpha = CombatController.chargeAlpha()
		chargeBack.Visible = alpha > 0
		charge.Size = UDim2.fromScale(alpha, 1)
		combo.Visible = hits > 1 and os.clock() < comboUntil

		crosshair.Visible = not watched
		guard.Visible = not watched
		abilities.Visible = fighting and not Ui.isTouch() and not watched
		if abilities.Visible then
			local keyboard = Ui.isKeyboard()
			for _, ability in boxes do
				local wait = CombatController.cooldown(ability.Id)
				ability.Icon.Visible = wait <= 0
				ability.Wait.Text = if wait > 0 then string.format("%.1f", wait) else ""
				ability.Stroke.Color = if wait > 0 then Ui.GREY else Ui.BLUE
				local key = if keyboard then ClientSettings.keyName(ability.Action) else ""
				ability.Key.Text = if ability.Id == "GroundSlam" and keyboard then `{key} EN L'AIR` else key
				ability.Key.TextSize = if ability.Id == "GroundSlam" then 11 else 13
			end
		end

		local hit = os.clock() < markerUntil
		crosshair.Size = if hit then UDim2.fromOffset(14, 14) else UDim2.fromOffset(6, 6)
		crosshair.BackgroundColor3 = if hit then Ui.PINK else Color3.new(1, 1, 1)
	end)
end

return Hud
