--!strict
-- L'ouverture d'une caisse : une scène 3D rien que pour ce joueur, loin au-dessus de la map.
-- Les mouvements viennent de Blender (Shared/CrateAnimations), un par rareté : plus c'est rare, plus c'est long et fou.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local CrateAnimations = require(ReplicatedStorage.Shared.CrateAnimations)
local Models = require(ReplicatedStorage.Shared.Models)
local CameraController = require(script.Parent.CameraController)
local Preview = require(script.Parent.Preview)
local Shockwave = require(script.Parent.Shockwave)
local Skins = require(script.Parent.Skins)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local CENTER = CFrame.new(0, 3000, 0) -- le devant de la scène est vers -z
local WHITE = Color3.new(1, 1, 1)
local VOLUME = 0.5
local DEMO_DELAY = 1.1 -- pour un finisher ou un effet, le mannequin arrive peu après la révélation
-- Le point autour duquel le couvercle tourne. Sans charnière, il se soulève et tourne sur lui-même.
local HINGES: { [string]: Vector3 } = {
	CaisseLaiton = Vector3.new(0, 2, 1.4),
	CaisseTactique = Vector3.new(0, 1.75, 1.4),
	CaissePunk = Vector3.new(0, 2, 1.4),
	CaissePremium = Vector3.new(0, 1.9, 1.45),
}
type Show = { Flash: number, Bits: number, Beams: number, Rings: number, Shake: number, Sound: string }
local SHOWS: { [string]: Show } = {
	Commun = { Flash = 0.75, Bits = 14, Beams = 0, Rings = 1, Shake = 0, Sound = "Light" },
	Rare = { Flash = 0.6, Bits = 30, Beams = 0, Rings = 2, Shake = 0.15, Sound = "HeavySwing" },
	Epique = { Flash = 0.4, Bits = 60, Beams = 6, Rings = 2, Shake = 0.35, Sound = "Heavy" },
	Legendaire = { Flash = 0.25, Bits = 110, Beams = 10, Rings = 3, Shake = 0.6, Sound = "Victory" },
	Mythique = { Flash = 0.1, Bits = 200, Beams = 16, Rings = 5, Shake = 1, Sound = "Victory" },
}

export type Result = { Item: string, Refund: number }
type Key = { any } -- { temps, valeur, « Style Sens » }

local CrateOpening = {
	active = false,
}

-- La valeur d'une piste à cet instant.
local function sample(keys: { Key }?, time: number, default: number): number
	if not keys then
		return default
	end
	local before: Key? = nil
	for _, key in keys do
		if time < key[1] then
			if not before then
				return key[2]
			end
			local style, direction = string.match(key[3], "(%w+) (%w+)")
			local share = (time - before[1]) / (key[1] - before[1])
			local eased = TweenService:GetValue(share, (Enum.EasingStyle :: any)[style], (Enum.EasingDirection :: any)[direction])
			return before[2] + (key[2] - before[2]) * eased
		end
		before = key
	end
	return if before then before[2] else default
end

type Piece = { Part: BasePart, Offset: CFrame, Size: Vector3, Lid: boolean }

local function piecesOf(model: Model): { Piece }
	local list = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(list, {
				Part = part,
				Offset = model.WorldPivot:ToObjectSpace(part.CFrame),
				Size = part.Size,
				Lid = string.find(part.Name, "^Couvercle") ~= nil,
			})
		end
	end
	return list
end

local function emitter(parent: Instance, color: Color3, properties: { [string]: any }): ParticleEmitter
	local item = Instance.new("ParticleEmitter")
	item.Color = ColorSequence.new(WHITE, color)
	item.LightEmission = 0.8
	item.LightInfluence = 0
	item.SpreadAngle = Vector2.new(180, 180)
	item.Size = NumberSequence.new(0.35, 0)
	item.Enabled = false
	for name, value in properties do
		(item :: any)[name] = value
	end
	item.Parent = parent
	return item
end

-- Le décor : un sol noir, des anneaux de néon et des colonnes qui prennent la couleur de la caisse, puis de la rareté.
local function buildStage(stage: Folder, color: Color3): { BasePart }
	local floor = Shockwave.newCylinder(1, 60, (CENTER * CFrame.new(0, -0.55, 0)).Position, Color3.fromRGB(12, 12, 28))
	floor.Material = Enum.Material.SmoothPlastic
	floor.Reflectance = 0.12
	floor.Parent = stage
	local dome = Shockwave.newPart(Vector3.one * 150, CENTER.Position, Color3.fromRGB(5, 5, 16))
	dome.Material = Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh") -- une sphère à l'envers : on ne voit plus la map ni le ciel
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = -Vector3.one
	mesh.Parent = dome
	dome.Parent = stage
	local lights = {}
	for ring = 1, 3 do
		local width = 7 + ring * 6
		local count = 16 + ring * 8
		for index = 1, count do
			local angle = index / count * 2 * math.pi
			local length = width * math.pi / count * 0.62
			local bar = Shockwave.newPart(Vector3.new(length, 0.08, 0.16), Vector3.zero, color)
			bar.CFrame = CENTER * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, width / 2)
			bar.Parent = stage
			table.insert(lights, bar)
		end
	end
	for index = 1, 10 do
		local angle = math.rad(index / 10 * 200 - 10)
		local pillar = Shockwave.newPart(Vector3.new(0.35, 22, 0.35), Vector3.zero, color)
		pillar.CFrame = CENTER * CFrame.new(math.cos(angle) * 21, 10, math.sin(angle) * 21)
		pillar.Parent = stage
		table.insert(lights, pillar)
	end
	return lights
end

-- Ce qu'on gagne : la paire de gants, ou une boule de lumière pour un finisher ou un effet.
local function buildPrize(stage: Folder, item: Cosmetics.Item): { Model }
	local models = {}
	if item.Kind == "Gants" then
		for side in { D = true, G = true } do
			local glove = Skins.glove(item, side)
			glove.Name = side
			table.insert(models, glove)
		end
	else
		local orb = Instance.new("Model")
		local colors = Skins.colors(item)
		local core = Shockwave.newPart(Vector3.one * 1.1, Vector3.zero, colors[1])
		core.Shape = Enum.PartType.Ball
		core.Parent = orb
		local shell = Shockwave.newPart(Vector3.one * 1.7, Vector3.zero, colors[2])
		shell.Shape = Enum.PartType.Ball
		shell.Material = Enum.Material.Glass
		shell.Transparency = 0.55
		shell.Parent = orb
		emitter(core, colors[1], { Enabled = true, Rate = 40, Speed = NumberRange.new(2, 4), Lifetime = NumberRange.new(0.4, 0.8) })
		orb.WorldPivot = CFrame.new()
		table.insert(models, orb)
	end
	for _, model in models do
		model.Parent = stage
	end
	return models
end

-- Joue l'ouverture, puis attend « Continuer ». Renvoie vrai si le joueur veut en ouvrir une autre.
function CrateOpening.play(crate: Cosmetics.Crate, result: Result, canRepeat: () -> boolean): boolean
	local camera = Workspace.CurrentCamera
	if CrateOpening.active or not camera then
		return false
	end
	CrateOpening.active = true
	local item = Cosmetics.BY_ID[result.Item]
	local rarity = Cosmetics.RARITIES[item.Rarity]
	local animation = (CrateAnimations :: any)[item.Rarity]
	local tracks: { [string]: { Key } } = animation.Pistes
	local show = SHOWS[item.Rarity]

	-- La scène
	local stage = Instance.new("Folder")
	stage.Name = "OuvertureCaisse"
	local lights = buildStage(stage, crate.Color)
	local model = Models.crate(crate)
	local pieces = piecesOf(model)
	local hinge = HINGES[crate.Model]
	model.Parent = stage
	local prizes = buildPrize(stage, item)
	local anchor = Shockwave.newPart(Vector3.one * 0.2, CENTER.Position + Vector3.new(0, 2, 0), WHITE)
	anchor.Transparency = 1
	anchor.Parent = stage
	local lamp = Instance.new("PointLight")
	lamp.Range = 40
	lamp.Color = crate.Color
	lamp.Parent = anchor
	local front = Shockwave.newPart(Vector3.one * 0.2, CENTER * Vector3.new(4, 9, -11), WHITE)
	front.Transparency = 1
	front.Parent = stage
	local key = Instance.new("PointLight")
	key.Range = 34
	key.Parent = front
	local charge = emitter(anchor, rarity.Color, {
		Speed = NumberRange.new(-9, -6),
		Lifetime = NumberRange.new(0.6, 0.9),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		Rate = show.Bits,
	})
	anchor.Size = Vector3.one * 9 -- les étincelles viennent de loin, aspirées par la caisse
	local bits = emitter(front, rarity.Color, {
		Speed = NumberRange.new(9, 22),
		Lifetime = NumberRange.new(0.8, 2),
		Acceleration = Vector3.new(0, -14, 0),
		Drag = 1.5,
		Size = NumberSequence.new(0.4, 0),
	})
	local source = Shockwave.newPart(Vector3.one, CENTER.Position + Vector3.new(0, 2.6, 0), WHITE)
	source.Transparency = 1
	source.Parent = stage
	bits.Parent = source
	stage.Parent = Workspace

	-- L'écran
	local gui = Ui.screen("RumblersOuverture", 9)
	local cover = Instance.new("TextButton")
	cover.Size = UDim2.fromScale(1, 1)
	cover.BackgroundTransparency = 1
	cover.Text = ""
	cover.AutoButtonColor = false
	cover.Modal = true
	cover.Selectable = false
	cover.Parent = gui
	local flash = Instance.new("Frame")
	Ui.cover(flash)
	flash.BackgroundColor3 = WHITE
	flash.BackgroundTransparency = 1
	flash.Parent = cover
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -26)
	card.Size = UDim2.fromOffset(700, 200)
	card.BackgroundTransparency = 1
	card.Visible = false
	card.Parent = cover
	Ui.autoScale(card, Vector2.new(720, 460))
	local rank = Ui.title(card, rarity.Name, UDim2.new(), UDim2.new(1, 0, 0, 34), 26)
	rank.TextColor3 = rarity.Color
	Ui.glowText(rank, Ui.INK, 3)
	local name = Ui.title(card, Ui.upper(item.Name), UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 58), 46)
	name.TextColor3 = WHITE
	local glow = Ui.glowText(name, rarity.Color, 4)
	local note = Ui.label(card, "", UDim2.fromOffset(0, 92), UDim2.new(1, 0, 0, 26), 19)
	note.TextXAlignment = Enum.TextXAlignment.Center
	note.Text = if result.Refund > 0
		then `Déjà dans ton inventaire : +{result.Refund} pièces`
		elseif item.Kind == "Gants" then "Nouveaux gants !"
		elseif item.Kind == "Finisher" then "Nouveau finisher !"
		else "Nouvel effet de coup !"

	-- Le reste de l'interface disparaît pendant la scène.
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	for _, other in playerGui:GetChildren() do
		if other:IsA("ScreenGui") and other.Enabled and (string.find(other.Name, "^Rumblers") or other.Name == "TouchGui") then
			other.Enabled = false
			table.insert(hidden, other)
		end
	end
	gui.Parent = playerGui
	CameraController.paused = true
	local cameraType, fieldOfView = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable

	local startedAt = os.clock()
	local revealed = false
	local landed = false
	local shake = 0
	local lastTurn = 0
	local answer: string? = nil
	local demoAt: number? = nil -- finisher ou effet : l'instant où le mannequin remplace la caisse

	local function reveal()
		revealed = true
		charge.Enabled = false
		flash.BackgroundColor3 = rarity.Color:Lerp(WHITE, 0.5)
		flash.BackgroundTransparency = if GuiService.ReducedMotionEnabled then 0.85 else show.Flash
		TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		bits:Emit(show.Bits)
		shake = show.Shake
		for index = 1, show.Rings do
			task.delay((index - 1) * 0.12, Shockwave.ring, CENTER.Position + Vector3.new(0, 0.1 * index, 0), 14 + index * 7, 0.7, rarity.Color)
		end
		for index = 1, show.Beams do
			local beam = Shockwave.newPart(Vector3.new(0.25, 0.25, 26), Vector3.zero, if index % 2 == 0 then WHITE else rarity.Color)
			beam.Transparency = 0.35
			local tilt = CFrame.Angles(0, index / show.Beams * 2 * math.pi, 0) * CFrame.Angles(math.rad(35 + index % 3 * 14), 0, 0)
			beam.CFrame = CENTER * CFrame.new(0, 2, 0) * tilt * CFrame.new(0, 0, -13)
			beam.Parent = stage
			TweenService:Create(beam, TweenInfo.new(1.6, Enum.EasingStyle.Quad), {
				Transparency = 1,
				CFrame = CENTER * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0.9, 0) * tilt * CFrame.new(0, 0, -15),
			}):Play()
		end
		for _, light in lights do
			light.Color = rarity.Color
		end
		lamp.Color = rarity.Color
		Sounds.play(show.Sound, VOLUME)
		card.Visible = true
		card.Position = UDim2.new(0.5, 0, 1, 160)
		TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.25), {
			Position = UDim2.new(0.5, 0, 1, -26),
		}):Play()
	end

	local function update(time: number)
		local height = sample(tracks.Hauteur, time, 0)
		local turn = sample(tracks.Tour, time, 0)
		local size = sample(tracks.Taille, time, 1)
		if demoAt then
			size *= math.max(1 - (time - demoAt) / 0.25, 0.01)
		end
		local squash = sample(tracks.Ecrase, time, 1)
		local open = sample(tracks.Ouvert, time, 0)
		local fly = sample(tracks.Vol, time, 0)
		local scale = Vector3.new(size / math.sqrt(squash), size * squash, size / math.sqrt(squash))
		local base = CENTER
			* CFrame.new(0, height, 0)
			* CFrame.Angles(0, math.rad(turn), 0)
			* CFrame.Angles(0, 0, math.rad(sample(tracks.Penche, time, 0)))
		local lid = CFrame.new(0, fly * 16, fly * 9) * CFrame.Angles(fly * 5, fly * 2, 0)
		if hinge then
			local pivot = CFrame.new(hinge * scale)
			lid *= pivot * CFrame.Angles(math.rad(open * 105), 0, 0) * pivot:Inverse()
		else
			lid *= CFrame.new(0, open * 2.4, open * 1.6) * CFrame.Angles(math.rad(open * 25), open * math.pi, 0)
		end
		for _, piece in pieces do
			local offset = CFrame.new(piece.Offset.Position * scale) * piece.Offset.Rotation
			piece.Part.Size = piece.Size * scale
			piece.Part.CFrame = base * (if piece.Lid then lid * offset else offset)
		end
		lamp.Brightness = 0.6 + (if demoAt then 0 else sample(tracks.Lumiere, time, 0) * 2)
		key.Brightness = if demoAt then 1.4 else 2.4 -- le mannequin est clair : moins de lumière
		charge.Enabled = not revealed and time > 0.6 and show.Beams > 0
		if math.abs(turn - lastTurn) > 90 then
			lastTurn = turn
			Sounds.play("Swing", VOLUME)
		end

		local prizeHeight = sample(tracks.Skin, time, 0)
		local prizeSize = sample(tracks.SkinTaille, time, 0)
		for index, prize in prizes do
			if prizeSize <= 0.02 or demoAt then
				prize:PivotTo(CENTER * CFrame.new(0, -30, 0))
				continue
			end
			local spin = math.sin(time * 1.1) * 0.5
			local place = CENTER * CFrame.new(0, prizeHeight + 0.9 + math.sin(time * 2) * 0.12, -0.6)
			if #prizes == 2 then
				local side = if prize.Name == "D" then 1 else -1
				-- Les deux poings levés, dos de la main vers la caméra
				place *= CFrame.Angles(0, spin, 0)
					* CFrame.new(-side * 1.25 * prizeSize, 0, 0)
					* CFrame.Angles(0, side * math.rad(68), side * math.rad(-8))
					* CFrame.Angles(math.rad(180), 0, 0)
			end
			prize:ScaleTo(prizeSize * (if #prizes == 2 then 1.35 else 1))
			prize:PivotTo(place)
			if item.Kind ~= "Gants" and item.Arc and index == 1 then
				(prize:GetChildren()[1] :: BasePart).Color = Skins.colors(item)[1]
			end
		end
	end

	local connection = RunService.RenderStepped:Connect(function(dt)
		local time = os.clock() - startedAt
		update(time)
		if not landed and time > 0.36 then
			landed = true
			shake = math.max(shake, 0.2)
			Sounds.play("Light", VOLUME)
		end
		if not revealed and time >= animation.Eclat then
			reveal()
		end
		if revealed and not demoAt and item.Kind ~= "Gants" and time >= animation.Eclat + DEMO_DELAY then
			demoAt = time
			Shockwave.ring(CENTER.Position + Vector3.new(0, 0.1, 0), 12, 0.5, rarity.Color, stage)
			local base = CENTER * CFrame.new(0, Preview.HEIGHT, 0) * CFrame.Angles(0, math.rad(50), 0)
			Preview.run(stage, base, item, camera.CFrame)
		end
		if item.Arc and revealed then
			glow.Color = Color3.fromHSV(time / 3 % 1, 0.8, 1)
		end
		-- La caméra s'approche pendant que la tension monte, puis recule pour montrer le lot.
		local share = math.clamp(time / animation.Eclat, 0, 1)
		local distance = if revealed then 16.5 else 17 - 4.5 * share * share
		shake *= math.exp(-3 * dt)
		local wobble = if GuiService.ReducedMotionEnabled
			then Vector3.zero
			else Vector3.new(math.noise(time * 18, 1), math.noise(time * 18, 9), 0) * shake
		local eye = CENTER * CFrame.Angles(0, math.sin(time * 0.35) * 0.18, 0) * CFrame.new(0, 5.2, -distance)
		local target = CENTER.Position + Vector3.new(0, if demoAt then 2 elseif revealed then 1.5 else 2, 0)
		local wanted = CFrame.lookAt(eye.Position + wobble, target + wobble)
		camera.CFrame = if time < 0.1 then wanted else camera.CFrame:Lerp(wanted, 1 - math.exp(-8 * dt))
		camera.FieldOfView = 50
	end)

	-- Cliquer pendant l'animation la passe, jusqu'à l'instant de la révélation.
	cover.Activated:Connect(function()
		if not revealed then
			startedAt = math.min(startedAt, os.clock() - animation.Eclat + 0.05)
		end
	end)
	task.wait(0.1)
	while not revealed and CrateOpening.active do
		task.wait()
	end
	task.wait(0.7)
	local again = canRepeat()
	local done = Ui.mainButton(card, "CONTINUER", UDim2.fromOffset(if again then 100 else 230, 134), UDim2.fromOffset(240, 56), 22, function()
		answer = "Done"
	end)
	if again then
		local more = Ui.button(card, "ENCORE UNE", UDim2.fromOffset(360, 134), UDim2.fromOffset(240, 56), rarity.Color, function()
			answer = "Again"
		end)
		more.FontFace = Ui.TITLE_FONT
		more.TextSize = 20
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = done
	end
	while not answer and CrateOpening.active do
		task.wait()
	end

	connection:Disconnect()
	GuiService.SelectedObject = nil
	gui:Destroy()
	stage:Destroy()
	for _, other in hidden do
		other.Enabled = true
	end
	camera.CameraType = cameraType
	camera.FieldOfView = fieldOfView
	CameraController.paused = false
	CrateOpening.active = false
	return answer == "Again"
end

-- Un match commence : on arrête la scène tout de suite.
function CrateOpening.stop()
	CrateOpening.active = false
end

return CrateOpening
