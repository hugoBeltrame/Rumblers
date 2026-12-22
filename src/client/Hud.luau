--!strict
-- Interface : vie, garde, viseur, charge et rappel des touches.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local ClientSettings = require(script.Parent.ClientSettings)
local CombatController = require(script.Parent.CombatController)
local Effects = require(script.Parent.Effects)
local LocalFighter = require(script.Parent.LocalFighter)
local Announcer = require(script.Parent.Announcer)
local MatchHud = require(script.Parent.MatchHud)

local function keysText(): string
	local key = ClientSettings.keyName
	return `{key("Poing")} : poing (maintenir = chargé)   {key("Garde")} : garde   {key("Kick")} : frontkick   `
		.. `Saut + {key("Kick")} : impact au sol\n{key("Esquive")} : esquive   {key("Sprint")} : sprint   `
		.. `{key("Accroupi")} : accroupi / glissade   Espace près d'un mur : wall run\n`
		.. `Espace en l'air : double saut   Espace près d'une barre ou d'une tyrolienne : s'accrocher   {key(
			"Groupe"
		)} : groupe   P : réglages`
end

local function cooldownText(title: string, id: string): string
	local wait = CombatController.cooldown(id)
	return if wait > 0 then string.format("%s : %.1f s", title, wait) else `{title} prêt`
end

local Hud = {}

local function bar(parent: Instance, position: UDim2, size: UDim2, color: Color3): (Frame, Frame)
	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = position
	back.Size = size
	back.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	back.BorderSizePixel = 0
	back.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = back

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	for _, frame in { back, fill } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = frame
	end
	return back, fill
end

function Hud.start()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	-- « Réinitialiser le personnage » permettrait d'éviter un K.O. pendant un duel.
	task.spawn(function()
		while not pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) do
			task.wait(0.5) -- Roblox n'est pas toujours prêt tout de suite
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "RumblersHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local _, health =
		bar(gui, UDim2.new(0.5, 0, 1, -30), UDim2.fromOffset(320, 20), Color3.fromRGB(90, 220, 110))
	local _, guard =
		bar(gui, UDim2.new(0.5, 0, 1, -58), UDim2.fromOffset(240, 10), Color3.fromRGB(90, 180, 255))
	local chargeBack, charge =
		bar(gui, UDim2.new(0.5, 0, 0.5, 46), UDim2.fromOffset(110, 8), Color3.fromRGB(255, 150, 40))
	local cooldown = MatchHud.text(gui, UDim2.new(0.5, 0, 1, -76), UDim2.fromOffset(300, 22), 18)

	local keys = MatchHud.text(gui, UDim2.new(0.5, 0, 0, 110), UDim2.fromOffset(900, 64), 16)
	local function showKeys()
		keys.Text = keysText()
	end
	ClientSettings.onChanged(showKeys)
	showKeys()
	MatchHud.start(gui)
	Announcer.start(gui)

	local crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.BorderSizePixel = 0
	crosshair.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = crosshair

	local markerUntil = 0
	Effects.onHitMarker = function()
		markerUntil = os.clock() + 0.12
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	RunService.RenderStepped:Connect(function()
		local current = LocalFighter.current
		local life = if current and not LocalFighter.isKnockedOut()
			then current.Humanoid.Health / current.Humanoid.MaxHealth
			else 0
		health.Size = UDim2.fromScale(math.clamp(life, 0, 1), 1)
		guard.Size = UDim2.fromScale((LocalFighter.get("Guard") or 0) / Config.Combat.MaxGuard, 1)

		local alpha = CombatController.chargeAlpha()
		chargeBack.Visible = alpha > 0
		charge.Size = UDim2.fromScale(alpha, 1)

		cooldown.Text = cooldownText("Frontkick", "FrontKick")
			.. "   "
			.. cooldownText("Impact", "GroundSlam")

		local hit = os.clock() < markerUntil
		crosshair.Size = if hit then UDim2.fromOffset(14, 14) else UDim2.fromOffset(6, 6)
		crosshair.BackgroundColor3 = if hit then Color3.fromRGB(255, 70, 70) else Color3.new(1, 1, 1)

		keys.Visible = not MatchHud.inMatch
			and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end)
end

return Hud
