--!strict
-- Effets des coups : éclat, onomatopée et étoiles au-dessus d'un ennemi étourdi.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Sounds = require(script.Parent.Sounds)
local Streaks = require(script.Parent.Streaks)
local Ui = require(script.Parent.Ui)

type Style = { Words: { string }, Color: Color3, Size: number }

local STYLES: { [string]: Style } = {
	Light = { Words = { "PAF!", "TAC!", "POW!" }, Color = Color3.fromRGB(255, 225, 70), Size = 3 },
	Heavy = { Words = { "BAM!", "BOOM!", "KAPOW!" }, Color = Color3.fromRGB(255, 120, 40), Size = 5 },
	Blocked = { Words = { "BLOC!" }, Color = Color3.fromRGB(110, 190, 255), Size = 2.5 },
	Countered = { Words = { "CONTRÉ!" }, Color = Color3.fromRGB(190, 110, 255), Size = 5 },
	Dodged = { Words = { "RATÉ!" }, Color = Color3.fromRGB(235, 235, 235), Size = 0 },
	WallStun = { Words = { "SPLAT!" }, Color = Color3.fromRGB(255, 80, 80), Size = 6 },
	Slam = { Words = { "BOUM!" }, Color = Color3.fromRGB(255, 140, 50), Size = 0 },
	KO = { Words = { "K.O.!" }, Color = Color3.fromRGB(255, 50, 50), Size = 7 },
}

local Effects = {}
Effects.onHitMarker = nil :: (() -> ())?

local function billboard(adornee: Instance, text: string, color: Color3, height: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5, 2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = adornee :: any

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Ui.TITLE_FONT
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Rotation = math.random(-14, 14)
	label.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 4
	stroke.Parent = label
	return gui
end

local function burst(position: Vector3, style: Style)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = style.Color
	ball.Transparency = if style.Size > 0 then 0.35 else 1
	ball.Size = Vector3.one * 0.5
	ball.Position = position
	ball.Parent = Workspace

	local gui = billboard(ball, style.Words[math.random(#style.Words)], style.Color, 2.5)
	gui.Parent = ball

	local info = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(ball, info, { Size = Vector3.one * math.max(style.Size, 0.5), Transparency = 1 })
		:Play()
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	Debris:AddItem(ball, 0.6)
end

local function stunStars(target: Model, duration: number)
	local head = target:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = billboard(head, "★ ★ ★", Color3.fromRGB(255, 225, 70), 2)
	gui.Size = UDim2.fromScale(4, 1.2)
	gui.Parent = head
	local label = gui:FindFirstChildOfClass("TextLabel") :: TextLabel
	label.Rotation = -12
	TweenService:Create(
		label,
		TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Rotation = 12 }
	):Play()
	Debris:AddItem(gui, duration)
end

-- `target` : celui qui voit les étoiles, si ce coup étourdit. `attacker` : son effet de coup donne les couleurs.
function Effects.impact(position: Vector3, kind: string, target: Model?, attacker: Model?)
	local style = STYLES[kind]
	if not style then
		return
	end
	burst(position, style)
	if style.Size > 0 then
		Streaks.star(position, style.Size, Streaks.colorsOf(attacker))
	end
	Sounds.playAt(kind, position)
	if target and kind == "WallStun" then
		stunStars(target, Config.Combat.WallStunDuration)
	elseif target and kind == "Countered" then
		stunStars(target, Config.Combat.CounterStun)
	end
end

function Effects.hitMarker()
	if Effects.onHitMarker then
		Effects.onHitMarker()
	end
end

return Effects
