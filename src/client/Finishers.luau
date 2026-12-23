--!strict
-- Les finishers : l'effet joué sur l'adversaire quand on le met K.O. Seulement visuel.
-- Un finisher = une fonction ici + une ligne dans Shared/Cosmetics.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Models = require(ReplicatedStorage.Shared.Models)
local Shockwave = require(script.Parent.Shockwave)
local Skins = require(script.Parent.Skins)
local Sounds = require(script.Parent.Sounds)
local Streaks = require(script.Parent.Streaks)

local FEET = Vector3.new(0, 2.7, 0) -- du milieu du corps jusqu'au sol

local function tween(part: BasePart, duration: number, style: Enum.EasingStyle, goal: { [string]: any })
	TweenService:Create(part, TweenInfo.new(duration, style, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(part, duration + 0.05)
end

local function ball(world: Instance, position: Vector3, size: number, color: Color3): Part
	local part = Shockwave.newPart(Vector3.one * size, position, color)
	part.Shape = Enum.PartType.Ball
	part.Parent = world
	return part
end

local function around(radius: number): Vector3
	local angle = math.random() * 2 * math.pi
	return Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

-- Des étincelles qui partent dans tous les sens.
local function sparks(world: Instance, position: Vector3, count: number, reach: number, colors: { Color3 })
	for index = 1, count do
		local direction = Random.new():NextUnitVector()
		local color = colors[index % #colors + 1]
		Streaks.leaf(position + direction, direction, reach * 0.3, 0.22, reach, 0.45, color, world)
	end
end

-- Dans une vitrine de menu, les finishers sont muets.
local function noise(world: Instance, name: string, position: Vector3)
	if world == Workspace then
		Sounds.playAt(name, position)
	end
end

local PLAY: { [string]: (position: Vector3, colors: { Color3 }, world: Instance) -> () } = {}

function PLAY.fin_pouf(position, colors, world)
	for index = 1, 14 do
		local puff = ball(world, position + around(1) + Vector3.new(0, math.random() * 3 - 1.5, 0), 1, colors[index % 2 + 1])
		puff.Material = Enum.Material.SmoothPlastic
		tween(puff, 0.7 + math.random() * 0.4, Enum.EasingStyle.Quint, {
			Size = Vector3.one * (2.5 + math.random() * 2.5),
			Position = puff.Position + around(3.5) + Vector3.new(0, math.random() * 3, 0),
			Transparency = 1,
		})
	end
end

function PLAY.fin_pieces(position, colors, world)
	for index = 1, 26 do
		task.delay(index * 0.045, function()
			local top = position + around(math.random() * 4) + Vector3.new(0, 14, 0)
			local coin = Shockwave.newCylinder(0.18, 1.1, top, colors[index % 2 + 1])
			coin.Material = Enum.Material.Metal
			coin.CFrame *= CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			coin.Parent = world
			local ground = Vector3.new(top.X, position.Y - FEET.Y + 0.2, top.Z)
			local info = TweenInfo.new(0.75, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
			TweenService:Create(coin, info, {
				CFrame = CFrame.new(ground) * CFrame.Angles(0, math.random() * 6, math.rad(90)),
			}):Play()
			TweenService:Create(coin, TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.8), {
				Transparency = 1,
			}):Play()
			Debris:AddItem(coin, 2.4)
		end)
	end
end

function PLAY.fin_artifice(position, colors, world)
	for index = 1, 6 do
		task.delay((index - 1) * 0.22, function()
			local color = colors[index % #colors + 1]
			local from = position + around(3) - FEET
			local to = from + around(3) + Vector3.new(0, 13 + math.random() * 6, 0)
			local rocket = ball(world, from, 0.6, color)
			tween(rocket, 0.35, Enum.EasingStyle.Quad, { Position = to })
			task.wait(0.35)
			sparks(world, to, 16, 6, { color, Color3.new(1, 1, 1) })
			noise(world, "Light", to)
		end)
	end
end

function PLAY.fin_foudre(position, colors, world)
	for strike = 0, 2 do
		task.delay(strike * 0.16, function()
			local ground = position - FEET + around(strike * 1.6)
			local from = ground + Vector3.new(0, 45, 0)
			for step = 1, 9 do
				local height = 45 * (1 - step / 9)
				local to = ground + Vector3.new(0, height, 0) + (if step == 9 then Vector3.zero else around(2.4))
				local bolt = Shockwave.newPart(Vector3.new(0.6, 0.6, (to - from).Magnitude + 0.4), from, colors[step % 2 + 1])
				bolt.CFrame = CFrame.lookAt((from + to) / 2, to)
				bolt.Parent = world
				tween(bolt, 0.4, Enum.EasingStyle.Quad, { Size = Vector3.new(0.05, 0.05, bolt.Size.Z), Transparency = 0.5 })
				from = to
			end
			Shockwave.ring(ground, 16, 0.4, colors[1], world)
			sparks(world, ground + Vector3.yAxis, 8, 5, colors)
			noise(world, "Heavy", ground)
		end)
	end
end

function PLAY.fin_glace(position, colors, world)
	local ground = position - FEET
	local blocks: { Part } = {}
	for index = 1, 9 do
		local away = if index == 1 then Vector3.zero else around(1.4 + math.random())
		local height = if index == 1 then 7 else 3 + math.random() * 3
		local block = Shockwave.newPart(Vector3.new(1.6, 0.2, 1.6), ground + away, colors[index % 2 + 1])
		block.Material = Enum.Material.Ice
		block.Transparency = 0.35
		local lean = CFrame.Angles(math.rad(away.Z * 9), math.random() * 6, math.rad(-away.X * 9))
		block.CFrame = CFrame.new(ground + away) * lean
		block.Parent = world
		TweenService:Create(block, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.new(1.9, height, 1.9),
			CFrame = block.CFrame * CFrame.new(0, height / 2, 0),
		}):Play()
		Debris:AddItem(block, 3)
		table.insert(blocks, block)
	end
	task.delay(1.3, function()
		for _, block in blocks do
			block:Destroy()
		end
		sparks(world, position, 26, 7, colors)
		noise(world, "Blocked", position)
	end)
end

function PLAY.fin_trounoir(position, colors, world)
	local center = position + Vector3.new(0, 2, 0)
	local hole = ball(world, center, 0.5, colors[2])
	hole.Material = Enum.Material.SmoothPlastic
	local halo = Shockwave.newCylinder(0.15, 1, center, colors[1])
	halo.Transparency = 0.3
	halo.Parent = world
	local grow = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(hole, grow, { Size = Vector3.one * 4.5 }):Play()
	TweenService:Create(halo, grow, { Size = Vector3.new(0.15, 9, 9) }):Play()
	-- Tout ce qui est autour tombe dedans.
	for index = 1, 34 do
		task.delay(index * 0.04, function()
			local from = center + Random.new():NextUnitVector() * 9
			Streaks.leaf(from, center - from, 1.6, 0.2, 8, 0.35, if index % 3 == 0 then Color3.new(1, 1, 1) else colors[1], world)
		end)
	end
	task.delay(1.6, function()
		tween(hole, 0.2, Enum.EasingStyle.Quad, { Size = Vector3.one * 0.1 })
		tween(halo, 0.2, Enum.EasingStyle.Quad, { Size = Vector3.new(0.15, 0.2, 0.2) })
		task.wait(0.2)
		Shockwave.ring(position - FEET, 34, 0.6, colors[1], world)
		sparks(world, center, 22, 10, { colors[1], Color3.new(1, 1, 1) })
		noise(world, "Slam", center)
	end)
end

function PLAY.fin_meteore(position, colors, world)
	local ground = position - FEET
	local from = ground + Vector3.new(26, 60, 18)
	local rock = ball(world, from, 6, Color3.fromRGB(70, 34, 24))
	rock.Material = Enum.Material.CrackedLava
	local flame = ball(world, from, 7.5, colors[1])
	flame.Transparency = 0.45
	local fall = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(rock, fall, { Position = ground }):Play()
	TweenService:Create(flame, fall, { Position = ground }):Play()
	Debris:AddItem(flame, 0.55)
	task.spawn(function()
		for _ = 1, 11 do
			Streaks.leaf(rock.Position + around(2), from - ground, 5, 0.7, 5, 0.3, colors[math.random(2)], world)
			task.wait(0.05)
		end
	end)
	task.delay(0.55, function()
		for index = 1, 3 do
			Shockwave.ring(ground + Vector3.new(0, index * 0.15, 0), 18 + index * 12, 0.5 + index * 0.2, colors[index % 2 + 1], world)
		end
		sparks(world, ground + Vector3.yAxis, 30, 12, colors)
		noise(world, "Slam", ground)
		TweenService:Create(rock, TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.4), {
			Transparency = 1,
		}):Play()
		Debris:AddItem(rock, 2.1)
	end)
end

-- Fait vivre un modèle Blender : `run` reçoit le temps écoulé, de 0 à `duration`.
local function animate(world: Instance, id: string, duration: number, run: (model: Model, time: number) -> ())
	local model = Models.object(Cosmetics.BY_ID[id])
	for _, part in model:GetChildren() do
		(part :: BasePart).CastShadow = false
	end
	run(model, 0)
	model.Parent = world
	local startedAt = os.clock()
	while model.Parent and os.clock() - startedAt < duration do
		run(model, os.clock() - startedAt)
		task.wait()
	end
	model:Destroy()
end

local function fade(model: Model, share: number)
	for _, part in model:GetChildren() do
		(part :: BasePart).Transparency = math.clamp(share, 0, 1)
	end
end

-- Le canon à confettis surgit du sol, recule d'un coup et tire une pluie de papiers.
function PLAY.fin_confettis(position, colors, world)
	local ground = position - FEET
	local shot = 0.4
	task.delay(shot, function()
		noise(world, "Light", position)
		sparks(world, position + Vector3.new(0, 2, 0), 12, 6, colors)
		for index = 1, 46 do
			local paper = Shockwave.newPart(Vector3.new(0.5, 0.06, 0.32), position, colors[index % #colors + 1])
			paper.Material = Enum.Material.SmoothPlastic
			paper.Parent = world
			local top = position + around(math.random() * 6) + Vector3.new(0, 4 + math.random() * 7, 0)
			local turn = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			TweenService:Create(paper, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(top) * turn,
			}):Play()
			local fall = TweenInfo.new(1.6 + math.random() * 0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.In, 0, false, 0.45)
			TweenService:Create(paper, fall, {
				CFrame = CFrame.new(top.X, ground.Y + 0.1, top.Z) * CFrame.Angles(0, math.random() * 6, 0) * turn:Inverse(),
				Transparency = 0.3,
			}):Play()
			Debris:AddItem(paper, 2.9)
		end
	end)
	animate(world, "fin_confettis", 1.6, function(model, time)
		local rise = math.min(time / shot, 1)
		local kick = if time > shot then math.exp(-(time - shot) * 9) else 0
		model:ScaleTo(math.max(0.05, 2 * (1 - (1 - rise) ^ 3) * (1 + kick * 0.35)))
		model:PivotTo(CFrame.new(ground + Vector3.new(0, 2 - kick * 1.2, 0)) * CFrame.Angles(0, rise * math.pi * 2, math.rad(18)))
		fade(model, (time - 1.2) / 0.4)
	end)
end

-- Trois coups de griffes géants, face à celui qui regarde.
function PLAY.fin_griffes(position, colors, world)
	for slash = 0, 2 do
		task.delay(slash * 0.24, function()
			local camera = if world:IsA("ViewportFrame") then world.CurrentCamera else Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else position + Vector3.zAxis * 10
			local toward = (eye - position) * Vector3.new(1, 0, 1)
			local face = CFrame.lookAlong(position, if toward.Magnitude > 0.1 then toward else Vector3.zAxis)
			local tilt = CFrame.Angles(0, 0, math.rad(({ 20, -55, 90 })[slash + 1]))
			noise(world, if slash == 2 then "Heavy" else "Light", position)
			sparks(world, position, 9, 6, colors)
			if slash == 2 then
				Shockwave.ring(position - FEET, 18, 0.45, colors[1], world)
			end
			animate(world, "fin_griffes", 0.55, function(model, time)
				local open = math.min(time / 0.09, 1)
				model:ScaleTo(0.6 + open * (1.9 + slash * 0.35))
				-- Glisse dans le sens de la coupure
				model:PivotTo(face * CFrame.new(0, 0.4, -1.4) * tilt * CFrame.new(0, 2.2 * (1 - open) - time, 0))
				fade(model, (time - 0.22) / 0.33)
			end)
		end)
	end
end

-- Une couronne géante tombe du ciel, écrase tout, puis tourne au milieu d'une pluie d'or.
function PLAY.fin_couronne(position, colors, world)
	local ground = position - FEET
	local drop = 0.45
	for index = 1, 5 do
		task.delay(index * 0.07, function()
			Streaks.leaf(ground + around(2) + Vector3.new(0, 14, 0), -Vector3.yAxis, 6, 0.3, 9, 0.35, colors[index % 2 + 1], world)
		end)
	end
	task.delay(drop, function()
		noise(world, "Slam", ground)
		for index = 1, 3 do
			Shockwave.ring(ground + Vector3.new(0, index * 0.15, 0), 12 + index * 9, 0.45 + index * 0.15, colors[index % 2 + 1], world)
		end
		sparks(world, ground + Vector3.new(0, 3, 0), 22, 9, colors)
		PLAY.fin_pieces(position, colors, world)
	end)
	animate(world, "fin_couronne", 2.7, function(model, time)
		local fall = math.min(time / drop, 1)
		local after = math.max(0, time - drop)
		local bounce = math.abs(math.sin(after * 9)) * math.exp(-after * 5) * 1.6
		model:ScaleTo(2.6 * (1 - 0.12 * math.exp(-after * 9) * (if after > 0 then 1 else 0)))
		model:PivotTo(CFrame.new(ground + Vector3.new(0, 2 + 26 * (1 - fall * fall) + bounce + after * 0.5, 0)) * CFrame.Angles(0, time * 2.4, 0))
		fade(model, (time - 2.3) / 0.4)
	end)
end

local Finishers = {}

-- `world` : une vitrine, au lieu de la map.
function Finishers.play(id: unknown, position: Vector3, world: Instance?)
	local item = if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
	local play = item and PLAY[item.Id]
	if item and play then
		task.spawn(play, position, Skins.colors(item), world or Workspace)
	end
end

return Finishers
