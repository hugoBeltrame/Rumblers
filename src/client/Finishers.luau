--!strict
-- Les finishers : le spectacle joué sur l'adversaire quand on le met K.O. Seulement visuel.
-- Un finisher = une fonction ici + une ligne dans Shared/Cosmetics.
-- Pour rester grandiose sans gêner le combat : ce qui est gros se passe au-dessus des têtes (HIGH) ou au ras du sol,
-- et rien ne dure plus de 3,5 secondes. Le finisher emporte le corps : il ne reste rien au sol.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Models = require(ReplicatedStorage.Shared.Models)
local Shockwave = require(script.Parent.Shockwave)
local Skins = require(script.Parent.Skins)
local Sounds = require(script.Parent.Sounds)
local Streaks = require(script.Parent.Streaks)

local FEET = Vector3.new(0, 2.7, 0) -- du milieu du corps jusqu'au sol
local HIGH = 12 -- la hauteur des gros modèles, au-dessus des combattants
local SMALL = 0.5 -- dans une carte de menu ou sur la scène des caisses, tout est plus petit et plus bas
local GRAVITY = 55
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(16, 14, 26)

-- Tout ce qu'une mise en scène reçoit. `Size` : 1 dans la map, SMALL ailleurs.
type Scene = { World: Instance, Position: Vector3, Ground: Vector3, Colors: { Color3 }, Size: number, Victim: (() -> Model?)? }
type Body = { Model: Model, Home: Vector3 }

local random = Random.new()

----------------------------------------------------------------------------------------------------
-- Les outils

local function tween(part: Instance, duration: number, style: Enum.EasingStyle, goal: { [string]: any }, direction: Enum.EasingDirection?)
	TweenService:Create(part, TweenInfo.new(duration, style, direction or Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(part, duration + 0.05)
end

-- Un mouvement qui commence plus tard. Lancé tout de suite avec un délai, il annulerait celui en cours sur la même propriété.
local function later(delay: number, part: Instance, duration: number, style: Enum.EasingStyle, goal: { [string]: any })
	Debris:AddItem(part, delay + duration + 0.05)
	task.delay(delay, function()
		TweenService:Create(part, TweenInfo.new(duration, style, Enum.EasingDirection.In), goal):Play()
	end)
end

-- Appelle `run` à chaque image avec le temps écoulé et la part faite (0 à 1), puis rend la main.
local function during(duration: number, run: (time: number, share: number) -> ())
	local startedAt = os.clock()
	while true do
		local time = os.clock() - startedAt
		if time >= duration then
			break
		end
		run(time, time / duration)
		task.wait()
	end
	run(duration, 1)
end

local function smooth(share: number): number
	local x = math.clamp(share, 0, 1)
	return x * x * (3 - 2 * x)
end

local function ball(scene: Scene, position: Vector3, size: number, color: Color3): Part
	local part = Shockwave.newPart(Vector3.one * size, position, color)
	part.Shape = Enum.PartType.Ball
	part.Parent = scene.World
	return part
end

local function flat(angle: number, radius: number): Vector3
	return Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

local function around(radius: number): Vector3
	return flat(math.random() * 2 * math.pi, radius)
end

local function up(height: number): Vector3
	return Vector3.new(0, height, 0)
end

-- Des étincelles qui partent dans tous les sens.
local function sparks(scene: Scene, position: Vector3, count: number, reach: number, colors: { Color3 }?)
	local list = colors or scene.Colors
	for index = 1, count do
		local direction = random:NextUnitVector()
		local far = reach * (0.6 + math.random() * 0.6)
		Streaks.leaf(position + direction, direction, far * 0.3, 0.24, far, 0.35 + math.random() * 0.25, list[index % #list + 1], scene.World)
	end
end

local function rings(scene: Scene, count: number, first: number, step: number, colors: { Color3 }?)
	local list = colors or scene.Colors
	for index = 1, count do
		local width = (first + (index - 1) * step) * scene.Size
		Shockwave.ring(scene.Ground + up(index * 0.1), width, 0.45 + index * 0.16, list[index % #list + 1], scene.World)
	end
end

-- Dans une vitrine de menu, les finishers sont muets.
local function noise(scene: Scene, name: string, position: Vector3?)
	if scene.World == Workspace then
		Sounds.playAt(name, position or scene.Position)
	end
end

-- Une lueur douce sur le décor, qui s'éteint. Les vitrines n'ont pas de lumières.
local function glow(scene: Scene, position: Vector3, color: Color3, duration: number)
	if scene.World:IsA("ViewportFrame") then
		return
	end
	local holder = Shockwave.newPart(Vector3.one * 0.1, position, color)
	holder.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 22 * scene.Size
	light.Brightness = 1.4
	light.Parent = holder
	holder.Parent = scene.World
	TweenService:Create(light, TweenInfo.new(duration), { Brightness = 0 }):Play()
	Debris:AddItem(holder, duration)
end

-- Des morceaux lancés en l'air, qui retombent sur le sol et rétrécissent. Une seule boucle pour tous.
type Flying = { Part: BasePart, Velocity: Vector3, Spin: Vector3, Floor: number, Born: number, Life: number, Size: Vector3 }
local flying: { Flying } = {}
local flight: RBXScriptConnection? = nil

local function fly(dt: number)
	local now = os.clock()
	for index = #flying, 1, -1 do
		local item = flying[index]
		local left = item.Life - (now - item.Born)
		if left <= 0 or not item.Part.Parent then
			item.Part:Destroy()
			flying[index] = flying[#flying]
			flying[#flying] = nil
			continue
		end
		item.Velocity -= up(GRAVITY * dt)
		local place = item.Part.CFrame + item.Velocity * dt
		if place.Y < item.Floor then
			place += up(item.Floor - place.Y)
			item.Velocity *= Vector3.new(0.5, -0.3, 0.5)
			item.Spin *= 0.4
		end
		item.Part.CFrame = place * CFrame.Angles(item.Spin.X * dt, item.Spin.Y * dt, item.Spin.Z * dt)
		if left < 0.35 then
			item.Part.Size = item.Size * math.max(0.05, left / 0.35)
		end
	end
	if #flying == 0 and flight then
		flight:Disconnect()
		flight = nil
	end
end

local function throw(scene: Scene, part: BasePart, velocity: Vector3, life: number)
	part.Parent = scene.World
	table.insert(flying, {
		Part = part,
		Velocity = velocity,
		Spin = random:NextUnitVector() * 9,
		Floor = scene.Ground.Y + 0.15,
		Born = os.clock(),
		Life = life,
		Size = part.Size,
	})
	if not flight then
		flight = RunService.Heartbeat:Connect(fly)
	end
end

-- Une gerbe de blocs. `speed` : vers le haut, `spread` : vers les côtés.
local function chunks(scene: Scene, from: Vector3, count: number, size: number, speed: number, spread: number, color: Color3, material: Enum.Material?)
	for _ = 1, count do
		local part = Shockwave.newPart(Vector3.one * size * (0.5 + math.random()), from + around(math.random()), color)
		part.Material = material or Enum.Material.SmoothPlastic
		local side = around(spread * (0.4 + math.random() * 0.8))
		throw(scene, part, (side + up(speed * (0.6 + math.random() * 0.6))) * math.sqrt(scene.Size), 0.9 + math.random() * 0.8)
	end
end

-- Des fissures lumineuses qui courent sur le sol.
local function cracks(scene: Scene, count: number, reach: number, color: Color3, life: number)
	for index = 1, count do
		local angle = (index + math.random() * 0.6) / count * 2 * math.pi
		local from = scene.Ground + up(0.06)
		for step = 1, 3 do
			angle += (math.random() - 0.5) * 0.9
			local length = reach * scene.Size / 3 * (0.7 + math.random() * 0.6)
			local to = from + flat(angle, length)
			local part = Shockwave.newPart(Vector3.new((0.75 - step * 0.18) * scene.Size, 0.08, length + 0.2), from, color)
			part.CFrame = CFrame.lookAt((from + to) / 2, to)
			part.Parent = scene.World
			TweenService:Create(part, TweenInfo.new(life * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.5), {
				Size = Vector3.new(0.05, 0.05, length),
				Transparency = 0.6,
			}):Play()
			Debris:AddItem(part, life)
			from = to
		end
	end
end

-- Un cercle magique posé au sol : deux anneaux de traits qui tournent en sens inverse.
local function circle(scene: Scene, radius: number, color: Color3, duration: number)
	local parts: { { Part: Part, Angle: number, Radius: number, Turn: number } } = {}
	for ring = 1, 2 do
		local far = radius * scene.Size * (if ring == 1 then 1 else 0.68)
		local count = if ring == 1 then 18 else 10
		for index = 1, count do
			local long = far * 2 * math.pi / count * (if ring == 1 then 0.72 else 0.5)
			local part = Shockwave.newPart(Vector3.new(0.28 * scene.Size, 0.08, long), scene.Ground, color)
			part.Parent = scene.World
			table.insert(parts, { Part = part, Angle = index / count * 2 * math.pi, Radius = far, Turn = if ring == 1 then 1.3 else -2 })
		end
	end
	task.spawn(function()
		during(duration, function(time, share)
			local open = smooth(time / 0.35) * (1 - smooth((share - 0.8) / 0.2))
			for _, item in parts do
				local angle = item.Angle + time * item.Turn
				item.Part.CFrame = CFrame.new(scene.Ground + up(0.08) + flat(angle, item.Radius * (0.4 + 0.6 * open))) * CFrame.Angles(0, -angle, 0)
				item.Part.Transparency = 1 - 0.85 * open
			end
		end)
		for _, item in parts do
			item.Part:Destroy()
		end
	end)
end

-- Une colonne de lumière fine. `width` finale presque nulle : elle ne cache rien.
local function pillar(scene: Scene, width: number, color: Color3, duration: number)
	local height = 60 * scene.Size
	local part = Shockwave.newCylinder(height, width * scene.Size, scene.Ground + up(height / 2), color)
	part.Transparency = 0.45
	part.Parent = scene.World
	tween(part, duration, Enum.EasingStyle.Quad, { Size = Vector3.new(height, 0.1, 0.1), Transparency = 1 })
end

-- Un éclair en zigzag
local function bolt(scene: Scene, from: Vector3, to: Vector3, width: number, life: number)
	local steps = 8
	local last = from
	for step = 1, steps do
		local at = from:Lerp(to, step / steps) + (if step == steps then Vector3.zero else random:NextUnitVector() * 1.8 * scene.Size)
		local part = Shockwave.newPart(Vector3.new(width, width, (at - last).Magnitude + width * 0.6), last, scene.Colors[step % 2 + 1])
		part.CFrame = CFrame.lookAt((last + at) / 2, at)
		part.Parent = scene.World
		tween(part, life, Enum.EasingStyle.Quad, { Size = Vector3.new(0.05, 0.05, part.Size.Z), Transparency = 0.6 })
		if step % 3 == 0 then -- une petite branche
			local side = at + random:NextUnitVector() * 4 * scene.Size
			local branch = Shockwave.newPart(Vector3.new(width * 0.4, width * 0.4, (side - at).Magnitude), at, scene.Colors[2])
			branch.CFrame = CFrame.lookAt((at + side) / 2, side)
			branch.Parent = scene.World
			tween(branch, life * 0.7, Enum.EasingStyle.Quad, { Size = Vector3.new(0.05, 0.05, branch.Size.Z), Transparency = 0.6 })
		end
		last = at
	end
end

-- Fait vivre le modèle Blender d'un finisher : `run` reçoit le temps écoulé, de 0 à `duration`.
local function animate(scene: Scene, id: string, duration: number, run: (model: Model, time: number) -> ())
	local model = Models.object(Cosmetics.BY_ID[id])
	for _, part in model:GetChildren() do
		(part :: BasePart).CastShadow = false
	end
	run(model, 0)
	model.Parent = scene.World
	during(duration, function(time)
		run(model, time)
	end)
	model:Destroy()
end

local function fade(model: Model, share: number)
	for _, part in model:GetChildren() do
		(part :: BasePart).Transparency = math.clamp(share, 0, 1)
	end
end

----------------------------------------------------------------------------------------------------
-- Le corps du vaincu

-- Prend le corps : à partir de maintenant, c'est le finisher qui le bouge. Sans corps, une pièce invisible le remplace.
local function grab(scene: Scene): Body
	local model = scene.Victim and scene.Victim()
	if not model then
		model = Instance.new("Model")
		local part = Shockwave.newPart(Vector3.one, scene.Position, WHITE)
		part.Transparency = 1
		part.Parent = model
	end
	local body = model :: Model
	body.PrimaryPart = nil
	local home = body:GetBoundingBox().Position
	body.WorldPivot = CFrame.new(home)
	body.Parent = scene.World
	Debris:AddItem(body, 5)
	return { Model = body, Home = home }
end

local function place(body: Body, position: Vector3, turn: CFrame?, size: number?)
	if size then
		body.Model:ScaleTo(math.max(0.04, size))
	end
	body.Model:PivotTo(CFrame.new(position) * (turn or CFrame.identity))
end

local function visible(body: Body): { BasePart }
	local list = {}
	for _, part in body.Model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 then
			table.insert(list, part)
		end
	end
	return list
end

-- Change le corps en statue d'une seule matière.
local function statue(body: Body, color: Color3, material: Enum.Material, transparency: number?)
	for _, item in body.Model:GetDescendants() do
		if item:IsA("SurfaceAppearance") or item:IsA("Decal") or item:IsA("Clothing") or item:IsA("ShirtGraphic") or item:IsA("BodyColors") then
			item:Destroy()
		elseif item:IsA("SpecialMesh") then
			item.TextureId = ""
		end
	end
	for _, part in visible(body) do
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		part.Color = color
		part.Material = material
		part.Transparency = transparency or 0
	end
end

-- Le corps éclate en blocs, et disparaît.
local function shatter(scene: Scene, body: Body, each: number, speed: number, color: Color3?, material: Enum.Material?)
	for _, part in visible(body) do
		local size = math.clamp(part.Size.Magnitude / 3.4, 0.25, 0.9)
		for _ = 1, each do
			local piece = Shockwave.newPart(Vector3.one * size * (0.6 + math.random() * 0.6), part.Position, color or part.Color)
			piece.Material = material or Enum.Material.SmoothPlastic
			local out = (part.Position - body.Model:GetPivot().Position) * 5 + random:NextUnitVector() * speed * 0.5
			throw(scene, piece, (out + up(speed * (0.5 + math.random() * 0.6))) * math.sqrt(scene.Size), 1 + math.random() * 0.7)
		end
	end
	body.Model:Destroy()
end

local PLAY: { [string]: (scene: Scene) -> () } = {}

----------------------------------------------------------------------------------------------------
-- Caisse Spectacle

-- Il gonfle comme un ballon, puis éclate en champignon de fumée.
function PLAY.fin_pouf(scene)
	local body = grab(scene)
	circle(scene, 6, scene.Colors[1], 1.1)
	during(0.75, function(time, share)
		local wobble = math.sin(time * 34) * 0.05 * share
		place(body, body.Home + up(share * 2.6 * scene.Size), CFrame.Angles(0, time * 3, math.sin(time * 18) * 0.12), 1 + share * share * 0.8 + wobble)
	end)
	body.Model:Destroy()
	noise(scene, "Slam")
	rings(scene, 3, 16, 11)
	local center = body.Home + up(2 * scene.Size)
	sparks(scene, center, 18, 8 * scene.Size)
	for index = 1, 34 do
		-- Un tiers file au ras du sol, le reste monte et s'étale en chapeau de champignon.
		local low = index % 3 == 0
		local puff = ball(scene, center + around(0.8), 1.2 * scene.Size, scene.Colors[index % #scene.Colors + 1])
		puff.Material = Enum.Material.SmoothPlastic
		local goal = if low
			then scene.Ground + around(7 + math.random() * 3) * scene.Size + up(0.5)
			else scene.Ground + (up(11 + math.random() * 4) + around(math.random() * 5)) * scene.Size
		tween(puff, 1 + math.random() * 0.8, Enum.EasingStyle.Quint, {
			Size = Vector3.one * (if low then 1.8 else 4.4 + math.random() * 3) * scene.Size,
			Position = goal,
			Transparency = 1,
		})
	end
end

local function coin(scene: Scene, from: Vector3, velocity: Vector3, index: number)
	local part = Shockwave.newCylinder(0.2, 1.1 * math.sqrt(scene.Size), from, scene.Colors[index % #scene.Colors + 1])
	part.Material = Enum.Material.Metal
	part.CFrame *= CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	throw(scene, part, velocity * math.sqrt(scene.Size), 1.5 + math.random() * 0.6)
end

-- Il se change en statue d'or, s'élève, et explose en fontaine de pièces.
function PLAY.fin_pieces(scene)
	local body = grab(scene)
	statue(body, scene.Colors[1], Enum.Material.Metal)
	noise(scene, "Blocked")
	sparks(scene, body.Home, 10, 5 * scene.Size)
	circle(scene, 7, scene.Colors[1], 1.6)
	during(1, function(_, share)
		place(body, body.Home + up(smooth(share) * 5 * scene.Size), CFrame.Angles(0, share * share * 14, 0))
	end)
	local top = body.Model:GetPivot().Position
	shatter(scene, body, 1, 22, scene.Colors[1], Enum.Material.Metal)
	noise(scene, "Heavy", top)
	glow(scene, top, scene.Colors[1], 1.2)
	rings(scene, 3, 14, 10)
	sparks(scene, top, 20, 9 * scene.Size)
	for index = 1, 46 do
		coin(scene, top, around(4 + math.random() * 10) + up(20 + math.random() * 16), index)
		if index % 6 == 0 then
			task.wait(0.06)
		end
	end
end

-- Attaché à une fusée, il part exploser dans le ciel.
function PLAY.fin_artifice(scene)
	local body = grab(scene)
	noise(scene, "Light")
	chunks(scene, scene.Ground, 8, 0.6, 12, 9, Color3.fromRGB(150, 150, 165))
	local top = body.Home + up(30 * scene.Size)
	during(0.9, function(time, share)
		local at = body.Home:Lerp(top, share ^ 2.4) + around(0.12)
		place(body, at, CFrame.Angles(0, time * 22, 0), 1 - share * 0.35)
		Streaks.leaf(at - up(2 * scene.Size), -Vector3.yAxis, 3.5 * scene.Size, 0.5 * scene.Size, 2, 0.35, scene.Colors[math.random(#scene.Colors)], scene.World)
	end)
	body.Model:Destroy()
	-- Trois boules de feu d'artifice, l'une dans l'autre, puis des bouquets autour
	local function bloom(center: Vector3, reach: number, count: number, color: Color3)
		for index = 1, count do
			-- des directions bien réparties sur une boule
			local y = 1 - 2 * (index - 0.5) / count
			local side = math.sqrt(1 - y * y)
			local direction = Vector3.new(math.cos(index * 2.4) * side, y, math.sin(index * 2.4) * side)
			Streaks.leaf(center + direction * reach * 0.2, direction - up(0.12), reach * 0.34, 0.4 * scene.Size, reach, 0.85, color, scene.World)
		end
	end
	noise(scene, "Heavy", top)
	glow(scene, body.Home, scene.Colors[1], 1.2)
	for index = 1, 3 do
		bloom(top, (17 - index * 4) * scene.Size, 34 - index * 7, scene.Colors[(index - 1) % #scene.Colors + 1])
	end
	for index = 1, 5 do
		task.wait(0.2)
		local center = top + (around(9) + up(math.random() * 8 - 5)) * scene.Size
		bloom(center, 6 * scene.Size, 14, scene.Colors[index % #scene.Colors + 1])
		noise(scene, "Light", center)
	end
end

-- Un nuage d'orage se forme, la foudre le frappe trois fois, et il finit en cendres.
function PLAY.fin_foudre(scene)
	local body = grab(scene)
	local sky = scene.Ground + up(24 * scene.Size)
	for index = 1, 11 do
		local cloud = ball(scene, sky + around(1), 0.5, BLACK:Lerp(scene.Colors[1], index % 3 * 0.12))
		cloud.Material = Enum.Material.SmoothPlastic
		local spread = around(math.random() * 7) * scene.Size
		TweenService:Create(cloud, TweenInfo.new(0.5, Enum.EasingStyle.Back), {
			Size = Vector3.one * (5 + math.random() * 4) * scene.Size,
			Position = sky + spread + up(math.random() * 2),
		}):Play()
		later(2, cloud, 0.5, Enum.EasingStyle.Quad, { Size = Vector3.one * 0.2, Transparency = 1 })
	end
	circle(scene, 7, scene.Colors[1], 2)
	local lift = up(4 * scene.Size)
	during(0.6, function(_, share)
		place(body, body.Home + lift * smooth(share), CFrame.Angles(share * 0.5, share, 0))
	end)
	for strike = 1, 3 do
		local target = body.Home + lift
		local last = strike == 3
		bolt(scene, sky + around(3 * scene.Size), target, (if last then 1.3 else 0.6) * scene.Size, if last then 0.6 else 0.35)
		sparks(scene, target, 10, 6 * scene.Size)
		noise(scene, if last then "Slam" else "Heavy")
		if last then
			break
		end
		if strike == 1 then
			statue(body, BLACK, Enum.Material.Slate)
		end
		during(0.4, function(time)
			place(body, target + random:NextUnitVector() * 0.14, CFrame.Angles(0.5, 1 + time, 0))
		end)
	end
	bolt(scene, body.Home + lift, scene.Ground, 1.1 * scene.Size, 0.6)
	glow(scene, body.Home, scene.Colors[1], 1)
	rings(scene, 3, 18, 12)
	cracks(scene, 9, 12, scene.Colors[1], 1.6)
	shatter(scene, body, 3, 16, BLACK, Enum.Material.Slate)
end

-- Une soucoupe volante l'enlève.
function PLAY.fin_ovni(scene)
	local hover = scene.Ground + up((HIGH + 4) * scene.Size)
	local size = 4.2 * scene.Size
	local away = around(1)
	task.spawn(function()
		animate(scene, "fin_ovni", 3.3, function(model, time)
			local at
			if time < 0.6 then -- elle arrive du ciel
				local share = 1 - (1 - time / 0.6) ^ 3
				at = hover + (away * 40 + up(24)) * scene.Size * (1 - share)
			elseif time < 2.7 then
				at = hover + up(math.sin(time * 4) * 0.4 * scene.Size)
			else -- et repart d'un coup
				local share = (time - 2.7) / 0.6
				at = hover + (up(26) - away * 60) * scene.Size * share * share * share
			end
			model:ScaleTo(size * (if time > 2.35 and time < 2.55 then 1.12 else 1))
			local lean = if time < 0.6 or time > 2.7 then 0.35 else 0.08
			model:PivotTo(CFrame.new(at) * CFrame.Angles(math.sin(time * 3) * lean, time * 3.2, math.cos(time * 3) * lean))
		end)
	end)
	task.wait(0.6)
	noise(scene, "Light", hover)
	local body = grab(scene)
	-- Le rayon : un cône de disques transparents, on voit à travers
	local height = hover.Y - scene.Ground.Y - 1.2 * scene.Size
	local beam: { Part } = {}
	for index = 1, 7 do
		local share = (index - 0.5) / 7
		local width = (7.5 - share * 4.5) * scene.Size
		local part = Shockwave.newCylinder(height / 7, width, scene.Ground + up(height * share), scene.Colors[1])
		part.Transparency = 0.82
		part.Parent = scene.World
		Debris:AddItem(part, 2)
		table.insert(beam, part)
	end
	circle(scene, 5, scene.Colors[1], 1.9)
	during(1.8, function(time, share)
		local rise = share * share * (3 - 2 * share)
		local at = body.Home:Lerp(hover - up(0.8 * scene.Size), rise)
		place(body, at, CFrame.Angles(time * 1.6, time * 2.4, 0), 1 - 0.8 * smooth((share - 0.55) / 0.45))
		for index, part in beam do
			part.Transparency = 0.84 - 0.12 * math.max(0, math.sin(time * 9 - index))
		end
	end)
	body.Model:Destroy()
	for _, part in beam do
		tween(part, 0.2, Enum.EasingStyle.Quad, { Size = Vector3.new(part.Size.X, 0.1, 0.1), Transparency = 1 })
	end
	noise(scene, "Blocked", hover)
	sparks(scene, hover, 14, 8 * scene.Size)
end

-- Il est pris dans un cristal géant, des piques jaillissent tout autour, et tout éclate.
function PLAY.fin_glace(scene)
	local body = grab(scene)
	statue(body, scene.Colors[1]:Lerp(WHITE, 0.4), Enum.Material.Ice)
	noise(scene, "Blocked")
	local blocks: { BasePart } = {}
	local function spike(at: Vector3, width: number, height: number, lean: CFrame, clear: number, pointed: boolean?)
		local block: BasePart = Shockwave.newPart(Vector3.new(width, 0.2, width), at, scene.Colors[#blocks % #scene.Colors + 1])
		if pointed then
			local wedge = Instance.new("WedgePart")
			wedge.Anchored, wedge.CanCollide, wedge.CanQuery, wedge.CanTouch, wedge.CastShadow = true, false, false, false, false
			wedge.Size, wedge.Color = block.Size, block.Color
			block = wedge
		end
		block.Material = Enum.Material.Ice
		block.Transparency = clear
		block.CFrame = CFrame.new(at) * lean
		block.Parent = scene.World
		TweenService:Create(block, TweenInfo.new(0.28, Enum.EasingStyle.Back), {
			Size = Vector3.new(width, height, width),
			CFrame = block.CFrame * CFrame.new(0, height / 2, 0),
		}):Play()
		Debris:AddItem(block, 3)
		table.insert(blocks, block)
	end
	-- Le cristal
	spike(scene.Ground, 4.6 * math.sqrt(scene.Size), 7.6 * math.sqrt(scene.Size), CFrame.Angles(0, 0.6, 0), 0.62)
	circle(scene, 11, scene.Colors[1], 1.7)
	-- Trois vagues de piques, de plus en plus loin mais basses : on voit par-dessus.
	for wave = 1, 3 do
		task.wait(0.14)
		noise(scene, "Light")
		local count = 5 + wave * 3
		for index = 1, count do
			local angle = (index + wave * 0.4) / count * 2 * math.pi
			local out = flat(angle, (1.5 + wave * 2.7) * scene.Size)
			local lean = CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, math.rad(-28 - math.random() * 12)) * CFrame.Angles(0, -math.pi / 2, 0)
			spike(scene.Ground + out, (1.5 - wave * 0.15) * scene.Size, (4.4 - wave * 0.6) * scene.Size, lean, 0.2, true)
		end
	end
	task.wait(0.95)
	noise(scene, "Heavy")
	shatter(scene, body, 2, 18, scene.Colors[1], Enum.Material.Ice)
	for _, block in blocks do
		for _ = 1, 2 do
			local shard = Shockwave.newPart(Vector3.new(0.25, 1.1, 0.35) * scene.Size, block.Position, block.Color)
			shard.Material = Enum.Material.Ice
			throw(scene, shard, (random:NextUnitVector() * 9 + up(12)) * math.sqrt(scene.Size), 0.8 + math.random() * 0.5)
		end
		block:Destroy()
	end
	rings(scene, 3, 18, 12)
	sparks(scene, body.Home, 26, 10 * scene.Size)
end

-- Une tornade l'aspire, le fait tourner jusqu'en haut et l'envoie briller dans le ciel.
function PLAY.fin_tornade(scene)
	local size = 6.4 * scene.Size
	task.spawn(function()
		animate(scene, "fin_tornade", 2.5, function(model, time)
			local open = smooth(time / 0.4) * (1 - smooth((time - 2.1) / 0.4))
			model:ScaleTo(math.max(0.05, size * open))
			local sway = Vector3.new(math.sin(time * 5), 0, math.cos(time * 4)) * 0.6 * scene.Size
			model:PivotTo(CFrame.new(scene.Ground + sway + up(1.25 * size * open)) * CFrame.Angles(0, -time * 15, 0))
			fade(model, 0.5) -- on voit toujours l'adversaire derrière
		end)
	end)
	noise(scene, "Light")
	task.spawn(function() -- la poussière aspirée
		for index = 1, 34 do
			local angle = index * 0.9
			local out = flat(angle, 9 * scene.Size)
			Streaks.leaf(scene.Ground + out + up(0.5), flat(angle + 2.2, 1) + up(0.12), 3 * scene.Size, 0.25, 7 * scene.Size, 0.4, scene.Colors[index % 2 + 1], scene.World)
			task.wait(0.05)
		end
	end)
	task.wait(0.35)
	local body = grab(scene)
	local tall = 2.3 * size
	during(1.45, function(time, share)
		local turn = time * 9
		local radius = (0.6 + share * 4.4) * scene.Size
		local start = smooth(time / 0.25)
		local at = body.Home:Lerp(scene.Ground + flat(-turn, radius) + up(1.5 * scene.Size + share * tall), start)
		place(body, at, CFrame.Angles(turn * 0.7, -turn, turn * 0.4))
	end)
	noise(scene, "Heavy")
	rings(scene, 2, 16, 12)
	-- Éjecté : il devient une étoile.
	local from = body.Model:GetPivot().Position
	local far = from + (around(26) + up(34)) * scene.Size
	during(0.6, function(time, share)
		place(body, from:Lerp(far, 1 - (1 - share) ^ 2), CFrame.Angles(time * 20, 0, time * 14), 1 - share * 0.95)
	end)
	body.Model:Destroy()
	for index = 0, 3 do
		local direction = CFrame.Angles(0, 0, index * math.pi / 2).UpVector
		Streaks.leaf(far, direction, 5 * scene.Size, 0.5 * scene.Size, 3 * scene.Size, 0.5, WHITE, scene.World)
	end
end

-- Le sol devient de l'eau, un aileron tourne autour de lui, puis le requin jaillit et l'avale.
function PLAY.fin_requin(scene)
	local water = Shockwave.newCylinder(0.12, 1, scene.Ground + up(0.05), scene.Colors[1])
	water.Material = Enum.Material.Glass
	water.Transparency = 0.25
	water.Parent = scene.World
	Debris:AddItem(water, 3.5)
	local wide = 17 * scene.Size
	TweenService:Create(water, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = Vector3.new(0.12, wide, wide) }):Play()
	local fin = Instance.new("WedgePart")
	fin.Anchored, fin.CanCollide, fin.CanQuery, fin.CanTouch, fin.CastShadow = true, false, false, false, false
	fin.Size = Vector3.new(0.35, 2.1, 2.1) * scene.Size
	fin.Color = Color3.fromHex("3a6f9e")
	fin.Material = Enum.Material.SmoothPlastic
	fin.Parent = scene.World
	Debris:AddItem(fin, 2)
	during(0.95, function(time)
		local angle = time * 8
		local radius = (7 - time * 3.5) * scene.Size
		local at = scene.Ground + flat(angle, radius) + up(math.min(time * 6, 1) * scene.Size * 0.9)
		fin.CFrame = CFrame.lookAt(at, at - flat(angle + math.pi / 2, 1))
		if math.random() < 0.35 then
			Streaks.leaf(at - up(0.6 * scene.Size), up(1) - flat(angle + math.pi / 2, 1), 1.2 * scene.Size, 0.25, 1.5 * scene.Size, 0.3, scene.Colors[2], scene.World)
		end
	end)
	fin:Destroy()
	local body = grab(scene)
	local side = around(1)
	noise(scene, "Slam")
	rings(scene, 3, 14, 9)
	chunks(scene, scene.Ground, 22, 0.55, 24, 9, scene.Colors[2], Enum.Material.Glass)
	local size = 4 * scene.Size
	local dive = CFrame.lookAlong(Vector3.zero, side) -- il replonge dans cette direction
	local eaten = false
	animate(scene, "fin_requin", 1.5, function(model, time)
		local share = time / 1.5
		-- Un saut : il monte, bascule, et rentre dans l'eau la tête la première.
		local height = (-11 + 25 * math.sin(math.pi * math.min(share * 0.96 + 0.1, 1))) * scene.Size
		local lean = smooth((share - 0.3) / 0.6) * math.pi * 0.95
		local at = scene.Ground + side * smooth((share - 0.25) / 0.75) * 7 * scene.Size + up(height)
		local where = CFrame.new(at) * dive * CFrame.Angles(-lean, 0, 0)
		model:ScaleTo(size)
		model:PivotTo(where)
		-- La gueule est à 0,8 au-dessus du milieu du modèle.
		local mouth = where * Vector3.new(0, 0.75 * size, 0)
		if not eaten and mouth.Y >= body.Home.Y - 0.5 then
			eaten = true
		end
		if eaten and body.Model.Parent then
			place(body, mouth, CFrame.Angles(time * 7, time * 5, 0), 1 - smooth((share - 0.2) / 0.3) * 0.8)
			if share > 0.52 then
				body.Model:Destroy()
				noise(scene, "Heavy", mouth)
			end
		end
	end)
	if body.Model.Parent then
		body.Model:Destroy()
	end
	noise(scene, "Light")
	chunks(scene, scene.Ground + side * 5 * scene.Size, 16, 0.5, 18, 8, scene.Colors[2], Enum.Material.Glass)
	Shockwave.ring(scene.Ground + side * 5 * scene.Size + up(0.15), 16 * scene.Size, 0.6, scene.Colors[2], scene.World)
	tween(water, 0.5, Enum.EasingStyle.Quad, { Size = Vector3.new(0.12, 0.2, 0.2) }, Enum.EasingDirection.In)
end

-- Un trou noir s'ouvre au-dessus de lui, l'aspire en spirale, puis s'effondre sur lui-même et disparaît.
function PLAY.fin_trounoir(scene)
	local center = scene.Ground + up((HIGH + 1) * scene.Size)
	local size = 5 * scene.Size
	local swallowed, collapse = 1.95, 2.35
	local ended = 2.75
	task.spawn(function()
		animate(scene, "fin_trounoir", ended, function(model, time)
			local open = smooth(time / 0.45)
			local gulp = if time > swallowed then math.exp(-(time - swallowed) * 7) * math.sin((time - swallowed) * 16) * 0.35 else 0
			local close = 1 - smooth((time - collapse) / (ended - collapse))
			model:ScaleTo(math.max(0.05, size * open * close * (1 + gulp)))
			model:PivotTo(CFrame.new(center) * CFrame.Angles(0.25, time * 5 + time * time * 2, 0.15))
		end)
	end)
	noise(scene, "Light", center)
	circle(scene, 8, scene.Colors[1], 2.2)
	-- Tout ce qui est autour part en spirale dans le trou.
	task.spawn(function()
		for index = 1, 52 do
			local angle = index * 2.4
			local from = center + (flat(angle, 11 + math.random() * 4) + up(math.random() * 5 - 2.5)) * scene.Size
			local toward = (center - from).Unit + flat(angle + math.pi / 2, 0.7)
			Streaks.leaf(from, toward, 3 * scene.Size, 0.28 * scene.Size, 9 * scene.Size, 0.42, if index % 4 == 0 then WHITE else scene.Colors[1], scene.World)
			if index % 5 == 0 then -- des morceaux du sol montent aussi
				local rock = Shockwave.newPart(Vector3.one * 0.7 * scene.Size, scene.Ground + around(6 * scene.Size), scene.Colors[2])
				rock.Material = Enum.Material.Slate
				rock.Parent = scene.World
				tween(rock, 0.7, Enum.EasingStyle.Quad, { Position = center, Size = Vector3.one * 0.05 }, Enum.EasingDirection.In)
			end
			task.wait(0.036)
		end
	end)
	task.wait(0.45)
	local body = grab(scene)
	local from = body.Home - center
	local start = math.atan2(from.Z, from.X)
	during(swallowed - 0.45, function(time, share)
		-- Il décolle doucement, puis tourne de plus en plus vite et de plus en plus près.
		local pull = share * share
		local radius = 5 * scene.Size * math.sin(math.min(share * 1.25, 1) * math.pi) * (1 - share * 0.4)
		local angle = start + pull * 15
		local at = Vector3.new(center.X, body.Home.Y + (center.Y - body.Home.Y) * pull, center.Z) + flat(angle, radius)
		if share < 0.15 then
			at = body.Home:Lerp(at, share / 0.15)
		end
		place(body, at, CFrame.Angles(time * 4, angle, time * 3), 1 - smooth((share - 0.5) / 0.5) * 0.93)
		if share > 0.35 then
			Streaks.leaf(at, center - at, 1.6 * scene.Size, 0.3 * scene.Size, 1, 0.25, scene.Colors[1], scene.World)
		end
	end)
	body.Model:Destroy()
	noise(scene, "Heavy", center)
	Shockwave.ring(center, 20 * scene.Size, 0.4, scene.Colors[1], scene.World)
	task.wait(ended - swallowed)
	-- Il s'effondre : un point de lumière, une onde, plus rien.
	noise(scene, "Slam", center)
	glow(scene, center, scene.Colors[1], 0.8)
	sparks(scene, center, 34, 15 * scene.Size, { scene.Colors[1], WHITE })
	Shockwave.ring(center, 44 * scene.Size, 0.55, WHITE, scene.World)
	rings(scene, 2, 26, 14)
end

-- Une météorite s'écrase sur lui et laisse un cratère de lave.
function PLAY.fin_meteore(scene)
	local fall = 0.8
	circle(scene, 8, scene.Colors[1], fall + 0.2)
	local from = scene.Ground + Vector3.new(24, 62, 16) * scene.Size
	local size = 5.5 * scene.Size
	local rest = scene.Ground + up(1.2 * scene.Size)
	task.delay(fall, function()
		grab(scene).Model:Destroy() -- il ne reste rien de lui
		noise(scene, "Slam")
		glow(scene, scene.Position, scene.Colors[1], 1.6)
		rings(scene, 4, 20, 13)
		cracks(scene, 13, 17, scene.Colors[1], 2.1)
		chunks(scene, scene.Ground, 26, 1.1, 24, 17, Color3.fromRGB(62, 44, 48), Enum.Material.Slate)
		chunks(scene, scene.Ground, 12, 0.6, 30, 13, scene.Colors[1], Enum.Material.Neon)
		sparks(scene, scene.Ground + up(1), 30, 13 * scene.Size)
		-- Des geysers de lave autour du cratère, l'un après l'autre
		for index = 1, 7 do
			task.wait(0.09)
			local at = scene.Ground + flat(index / 7 * 2 * math.pi, 8.5 * scene.Size)
			for leaf = 1, 3 do
				Streaks.leaf(at, up(1) + around(0.18), 3.4 * scene.Size, 0.6 * scene.Size, 4.5 * scene.Size, 0.5, scene.Colors[leaf % 2 + 1], scene.World)
			end
		end
	end)
	animate(scene, "fin_meteore", 2.6, function(model, time)
		local share = math.min(time / fall, 1)
		local after = math.max(0, time - fall)
		model:ScaleTo(size * (if after > 0 then math.max(0.05, 0.62 * (1 - smooth((after - 1.1) / 0.7))) else 1))
		model:PivotTo(CFrame.new(from:Lerp(rest, share * share) - up(after * 0.8 * scene.Size)) * CFrame.Angles(0, if after > 0 then 0 else time * 2, 0))
		if after == 0 and time > 0.05 then
			local at = model:GetPivot().Position
			Streaks.leaf(at + around(1.6 * scene.Size), from - rest, 7 * scene.Size, 0.9 * scene.Size, 5, 0.4, scene.Colors[math.random(2)], scene.World)
		end
	end)
end

-- Le ciel s'ouvre et un poing géant l'écrase. Son fantôme doré s'envole.
function PLAY.fin_poing(scene)
	local sky = scene.Ground + up(30 * scene.Size)
	local wind, hit = 0.75, 1
	-- La porte dans le ciel
	for index = 1, 3 do
		local halo = Shockwave.newCylinder(0.3, 1, sky + up(index * 0.8), scene.Colors[index % 2 + 1])
		halo.Transparency = 0.35 + index * 0.15
		halo.Parent = scene.World
		TweenService:Create(halo, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Size = Vector3.new(0.3, (10 + index * 5) * scene.Size, (10 + index * 5) * scene.Size) }):Play()
		later(2, halo, 0.5, Enum.EasingStyle.Quad, { Size = Vector3.new(0.3, 0.2, 0.2) })
	end
	circle(scene, 9, scene.Colors[1], 1.3)
	pillar(scene, 4, scene.Colors[1], 1)
	noise(scene, "Light", sky)
	local size = 5 * scene.Size
	task.delay(hit, function()
		local body = grab(scene)
		noise(scene, "Slam")
		glow(scene, scene.Position, scene.Colors[1], 1.4)
		rings(scene, 4, 22, 14)
		cracks(scene, 14, 18, scene.Colors[1], 2)
		chunks(scene, scene.Ground, 24, 1, 22, 18, Color3.fromRGB(205, 200, 215), Enum.Material.Slate)
		sparks(scene, scene.Ground + up(1), 26, 13 * scene.Size)
		statue(body, scene.Colors[1], Enum.Material.Neon, 0.35)
		place(body, body.Home - up(20)) -- caché sous le poing
		task.wait(0.7)
		noise(scene, "Blocked")
		during(1.3, function(time, share)
			local at = scene.Ground + up((3 + smooth(share) * 20) * scene.Size)
			place(body, at, CFrame.Angles(0, time * 4, 0), 1 - share * 0.4)
			for _, part in visible(body) do
				part.Transparency = 0.35 + share * 0.55
			end
			if math.random() < 0.5 then
				Streaks.leaf(at + around(1.4), up(1), 1.4 * scene.Size, 0.16, 2, 0.4, scene.Colors[2], scene.World)
			end
		end)
		body.Model:Destroy()
	end)
	animate(scene, "fin_poing", 2.3, function(model, time)
		-- Il sort de la porte, prend son élan, puis frappe d'un coup.
		local height
		if time < wind then
			height = 27 + 3 * smooth(time / wind)
		elseif time < hit then
			height = 30 - 29 * ((time - wind) / (hit - wind)) ^ 2
		else
			local after = time - hit
			height = 1 + math.abs(math.sin(after * 14)) * math.exp(-after * 9) * 1.5 + smooth((after - 0.6) / 0.6) * 27
		end
		model:ScaleTo(size * smooth(time / 0.4) * 0.98 + 0.05)
		model:PivotTo(CFrame.new(scene.Ground + up((height + 3) * scene.Size)) * CFrame.Angles(0, math.max(0, 1 - time / wind) * 3, 0))
		fade(model, (time - hit - 0.75) / 0.5)
	end)
end

----------------------------------------------------------------------------------------------------
-- Passe de combat

-- L'homme canon : il est tiré vers le ciel et retombe en pluie de confettis.
function PLAY.fin_confettis(scene)
	local shot = 0.95
	local size = 3 * math.sqrt(scene.Size)
	task.delay(0.3, function()
		local body = grab(scene)
		local inside = scene.Ground + up(1.6 * size)
		during(0.45, function(time, share) -- il saute dans le canon
			local hop = math.sin(share * math.pi) * 5 * scene.Size
			place(body, body.Home:Lerp(inside, share) + up(hop), CFrame.Angles(time * 12, 0, 0), 1 - share * 0.55)
		end)
		task.wait(shot - 0.75)
		noise(scene, "Slam")
		rings(scene, 2, 14, 10)
		sparks(scene, inside, 16, 7 * scene.Size)
		local top = scene.Ground + up(27 * scene.Size)
		during(0.45, function(time, share)
			place(body, inside:Lerp(top, 1 - (1 - share) ^ 2), CFrame.Angles(time * 16, 0, 0), 0.6)
		end)
		body.Model:Destroy()
		noise(scene, "Heavy", top)
		sparks(scene, top, 24, 12 * scene.Size)
		for index = 1, 70 do
			local paper = Shockwave.newPart(Vector3.new(0.6, 0.06, 0.4), top, scene.Colors[index % #scene.Colors + 1])
			paper.Material = Enum.Material.SmoothPlastic
			paper.Parent = scene.World
			local out = around(math.random() * 14) * scene.Size
			local turn = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			local high = top + out + up(math.random() * 6 - 3) * scene.Size
			TweenService:Create(paper, TweenInfo.new(0.5, Enum.EasingStyle.Quint), { CFrame = CFrame.new(high) * turn }):Play()
			later(0.5, paper, 1.3 + math.random() * 0.6, Enum.EasingStyle.Sine, {
				CFrame = CFrame.new(high.X, scene.Ground.Y + 0.1, high.Z) * CFrame.Angles(0, math.random() * 6, 0) * turn:Inverse(),
			})
		end
	end)
	animate(scene, "fin_confettis", 1.9, function(model, time)
		local rise = math.min(time / 0.3, 1)
		local kick = if time > shot then math.exp(-(time - shot) * 9) else 0
		local charge = if time < shot then smooth((time - 0.75) / 0.2) * 0.14 else 0 -- il se tasse avant le tir
		model:ScaleTo(math.max(0.05, size * (1 - (1 - rise) ^ 3) * (1 + kick * 0.4 - charge)))
		model:PivotTo(CFrame.new(scene.Ground + up(size - kick * 1.4)) * CFrame.Angles(0, rise * math.pi * 2, 0))
		fade(model, (time - 1.5) / 0.4)
	end)
end

-- Trois coups de griffes géants ; le dernier fend le sol et le fait tomber en morceaux.
function PLAY.fin_griffes(scene)
	local position = scene.Position
	local body: Body? = nil
	for slash = 0, 2 do
		local last = slash == 2
		local camera = if scene.World:IsA("ViewportFrame") then scene.World.CurrentCamera else Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else position + Vector3.zAxis * 10
		local toward = (eye - position) * Vector3.new(1, 0, 1)
		local face = CFrame.lookAlong(position, if toward.Magnitude > 0.1 then toward else Vector3.zAxis)
		local tilt = CFrame.Angles(0, 0, math.rad(({ 20, -55, 90 })[slash + 1]))
		noise(scene, if last then "Slam" else "Heavy")
		sparks(scene, position, 10 + slash * 6, (6 + slash * 3) * scene.Size)
		task.spawn(function()
			animate(scene, "fin_griffes", 0.6, function(model, time)
				local open = math.min(time / 0.09, 1)
				model:ScaleTo((0.6 + open * (2.4 + slash * 0.9)) * math.sqrt(scene.Size))
				-- Glisse dans le sens de la coupure
				model:PivotTo(face * CFrame.new(0, 0.4 + slash * 0.8, -1.4) * tilt * CFrame.new(0, 2.6 * (1 - open) - time, 0))
				fade(model, (time - 0.22) / 0.38)
			end)
		end)
		-- Les marques des griffes restent dans le sol
		local heading = CFrame.new(scene.Ground + up(0.07)) * CFrame.Angles(0, slash * 1.05 + 0.4, 0)
		for claw = -1, 1 do
			local mark = Shockwave.newPart(Vector3.new(0.7 * scene.Size, 0.08, 0.5), scene.Ground, scene.Colors[1])
			mark.CFrame = heading * CFrame.new(claw * 1.9 * scene.Size, 0, 0)
			mark.Parent = scene.World
			TweenService:Create(mark, TweenInfo.new(0.14), { Size = Vector3.new(0.7 * scene.Size, 0.08, (15 - math.abs(claw) * 3) * scene.Size) }):Play()
			TweenService:Create(mark, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1), { Transparency = 1 }):Play()
			Debris:AddItem(mark, 1.8)
		end
		if last then
			break
		end
		local held = body or grab(scene)
		body = held
		local push = -toward.Unit * 0.7 * (slash + 1)
		during(0.3, function(time)
			place(held, held.Home + push + up((slash + 1) * 1.1 * scene.Size) + random:NextUnitVector() * 0.1, CFrame.Angles(time, slash * 1.5 + time * 2, 0))
		end)
	end
	rings(scene, 3, 18, 11)
	glow(scene, position, scene.Colors[1], 0.9)
	cracks(scene, 8, 13, scene.Colors[1], 1.4)
	if body then
		statue(body, scene.Colors[1], Enum.Material.Neon)
		shatter(scene, body, 3, 20, scene.Colors[2], Enum.Material.Neon)
	end
end

-- Il devient une statue d'or sur son socle, et la couronne géante vient se poser sur lui.
function PLAY.fin_couronne(scene)
	local drop, stop = 0.85, 2.6
	local body = grab(scene)
	statue(body, scene.Colors[1], Enum.Material.Metal)
	noise(scene, "Blocked")
	circle(scene, 9, scene.Colors[1], stop)
	local tall = 2 * scene.Size
	for step = 1, 2 do -- le socle, bas pour ne cacher personne
		local width = (8.4 - step * 2) * scene.Size
		local base = Shockwave.newCylinder(tall / 2, width, scene.Ground - up(tall), scene.Colors[step % 2 + 1])
		base.Material = Enum.Material.Metal
		base.Parent = scene.World
		TweenService:Create(base, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Position = scene.Ground + up((step - 0.5) * tall / 2) }):Play()
		later(stop, base, 0.35, Enum.EasingStyle.Quad, { Position = scene.Ground - up(tall) })
	end
	task.spawn(function()
		during(stop, function(time)
			if body.Model.Parent then
				place(body, body.Home + up(tall * smooth(time / 0.5)), CFrame.Angles(0, math.max(0, time - drop) * 1.5, 0))
			end
		end)
	end)
	task.delay(drop, function()
		noise(scene, "Slam")
		rings(scene, 4, 16, 12)
		cracks(scene, 10, 14, scene.Colors[1], 1.6)
		glow(scene, scene.Position, scene.Colors[1], 1.8)
		sparks(scene, body.Home + up(4 * scene.Size), 24, 10 * scene.Size)
		for index = 1, 26 do -- la fontaine de pièces, tout autour du socle
			local angle = index / 26 * 4 * math.pi
			coin(scene, scene.Ground + flat(angle, 4.4 * scene.Size) + up(0.5), flat(angle, 7) + up(24), index)
			task.wait(0.035)
		end
	end)
	task.spawn(function()
		animate(scene, "fin_couronne", stop + 0.35, function(model, time)
			local fall = math.min(time / drop, 1)
			local after = math.max(0, time - drop)
			local bounce = math.abs(math.sin(after * 9)) * math.exp(-after * 5) * 1.8
			model:ScaleTo(2.7 * scene.Size)
			model:PivotTo(CFrame.new(body.Home + up((6.2 + 30 * (1 - fall * fall) + bounce) * scene.Size)) * CFrame.Angles(0, time * 2.4, 0))
			fade(model, (time - stop) / 0.35)
		end)
	end)
	task.wait(stop)
	noise(scene, "Heavy")
	sparks(scene, body.Model:GetPivot().Position, 18, 8 * scene.Size)
	shatter(scene, body, 2, 18, scene.Colors[1], Enum.Material.Metal)
end

----------------------------------------------------------------------------------------------------
-- Bêta-testeurs

-- Erreur fatale : le corps bugge, tombe en pixels, et les pixels forment un envahisseur géant qui plante à son tour.
function PLAY.fin_beta(scene)
	local body = grab(scene)
	local list = visible(body)
	-- La grille du jeu apparaît sous lui.
	local reach = 9 * scene.Size
	for index = -3, 3 do
		for axis = 0, 1 do
			local line = Shockwave.newPart(Vector3.new(0.14, 0.08, 0.2), scene.Ground, scene.Colors[axis + 1])
			local turn = CFrame.new(scene.Ground + up(0.07 + axis * 0.02)) * CFrame.Angles(0, axis * math.pi / 2, 0)
			line.CFrame = turn * CFrame.new(index * reach / 3, 0, 0)
			line.Parent = scene.World
			TweenService:Create(line, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = Vector3.new(0.14, 0.08, reach * 2) }):Play()
			later(2.6, line, 0.35, Enum.EasingStyle.Quad, { Size = Vector3.new(0.14, 0.08, 0.1) })
		end
	end
	noise(scene, "Blocked")
	-- Il saute d'une place à l'autre, comme un jeu qui rame.
	local jump = 0
	during(0.75, function(time)
		if time >= jump then
			jump = time + 0.09
			local offset = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 2.2 * scene.Size
			place(body, body.Home + offset, CFrame.Angles(0, math.random(0, 3) * math.pi / 2, 0))
			local ghost = list[math.random(#list)]
			local copy = Shockwave.newPart(ghost.Size * Vector3.new(1.9, 0.35, 1.9), ghost.Position, scene.Colors[math.random(#scene.Colors)])
			copy.Transparency = 0.3
			copy.Parent = scene.World
			Debris:AddItem(copy, 0.16)
		end
	end)
	-- Les pixels montent et s'assemblent.
	local center = scene.Ground + up((HIGH + 1) * scene.Size)
	noise(scene, "Heavy")
	rings(scene, 2, 14, 10)
	for index = 1, 60 do
		local part = list[index % #list + 1]
		local cube = Shockwave.newPart(Vector3.one * 0.7 * math.sqrt(scene.Size), part.Position + random:NextUnitVector() * 0.7, scene.Colors[index % #scene.Colors + 1])
		cube.Parent = scene.World
		local goal = center + Vector3.new(math.random() * 8 - 4, math.random() * 5 - 2.5, math.random() * 2 - 1) * scene.Size
		local delay = math.random() * 0.35
		TweenService:Create(cube, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, delay), { Position = goal }):Play()
		Debris:AddItem(cube, delay + 0.5)
	end
	body.Model:Destroy()
	task.wait(0.7)
	noise(scene, "Slam", center)
	local size = 3.3 * scene.Size
	local camera = if scene.World:IsA("ViewportFrame") then scene.World.CurrentCamera else Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else center + Vector3.zAxis
	local face = CFrame.lookAt(center, Vector3.new(eye.X, center.Y, eye.Z + 0.01))
	animate(scene, "fin_beta", 1.25, function(model, time)
		-- Il avance par petits sauts, comme dans les vieux jeux d'arcade.
		local step = math.floor(time / 0.16)
		local pop = 1 + 0.35 * math.exp(-time * 12)
		local slip = if time > 0.9 then (math.random() - 0.5) * 2.4 * scene.Size else 0
		model:ScaleTo(size * pop)
		model:PivotTo(face * CFrame.new(({ -1, 0, 1, 0 })[step % 4 + 1] * scene.Size + slip, (step % 2) * 0.5 * scene.Size, 0))
	end)
	-- Et il plante.
	noise(scene, "Heavy", center)
	glow(scene, center, scene.Colors[1], 0.7)
	rings(scene, 3, 18, 12)
	for index = 1, 34 do
		local cube = Shockwave.newPart(Vector3.one * 0.75 * scene.Size, center + Vector3.new(math.random() * 8 - 4, math.random() * 5 - 2.5, 0) * scene.Size, scene.Colors[index % #scene.Colors + 1])
		throw(scene, cube, (random:NextUnitVector() * 15 + up(8)) * math.sqrt(scene.Size), 0.8 + math.random() * 0.5)
	end
end

----------------------------------------------------------------------------------------------------

local Finishers = {}

-- `victim` donne une copie du corps à animer et cache le vrai. `world` : une vitrine ou une scène, au lieu de la map.
-- Renvoie vrai si un finisher joue : il s'occupe alors du corps.
function Finishers.play(id: unknown, position: Vector3, world: Instance?, victim: (() -> Model?)?): boolean
	local item = if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
	local play = item and PLAY[item.Id]
	if not item or not play then
		return false
	end
	task.spawn(play, {
		World = world or Workspace,
		Position = position,
		Ground = position - FEET,
		Colors = Skins.colors(item),
		Size = if world and world ~= Workspace then SMALL else 1,
		Victim = victim,
	})
	return true
end

return Finishers
