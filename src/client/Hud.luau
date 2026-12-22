--!strict
-- Interface : vie, garde, viseur, charge et rappel des touches.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local CombatController = require(script.Parent.CombatController)
local Effects = require(script.Parent.Effects)
local LocalFighter = require(script.Parent.LocalFighter)

local KEYS_TEXT = "Clic : poing (maintenir = chargé)   Clic droit : garde   E : kick   F : frontkick\n"
	.. "Q (A en AZERTY) : esquive   Maj : sprint   C : accroupi / glissade   Espace près d'un mur : wall run"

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

local function text(parent: Instance, position: UDim2, size: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = textSize
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = label
	return label
end

function Hud.start()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)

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
	local cooldown = text(gui, UDim2.new(0.5, 0, 1, -76), UDim2.fromOffset(300, 22), 18)

	local keys = text(gui, UDim2.new(0.5, 0, 0, 90), UDim2.fromOffset(900, 44), 16)
	keys.Text = KEYS_TEXT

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

		local wait = CombatController.frontKickCooldown()
		cooldown.Text = if wait > 0 then string.format("Frontkick : %.1f s", wait) else "Frontkick prêt"

		local hit = os.clock() < markerUntil
		crosshair.Size = if hit then UDim2.fromOffset(14, 14) else UDim2.fromOffset(6, 6)
		crosshair.BackgroundColor3 = if hit then Color3.fromRGB(255, 70, 70) else Color3.new(1, 1, 1)

		keys.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	end)
end

return Hud
