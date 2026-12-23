--!strict
-- Les supporters des gradins. Les maps ne contiennent que des blocs « Public » : chacun est remplacé, sur l'écran du joueur
-- seulement, par un supporter animé. Modèles et animations faits dans Blender (tools/blender/supporters.py).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ScenePoses = require(ReplicatedStorage.Shared.ScenePoses)

local Crowd = require(script.Parent.Crowd)
local Ui = require(script.Parent.Ui)

local settings = Config.Supporters
local poses = ScenePoses.Supporters

type Clip = { { CFrame } }
type Fan = {
	Block: BasePart,
	Kind: number,
	Parts: { BasePart },
	Base: CFrame,
	Seed: number,
	Clip: string,
	StartedAt: number,
	Current: { CFrame },
}

-- frames[genre de supporter][animation][image] : la place de chaque morceau, déjà calculée à la bonne taille
local frames: { { [string]: Clip } } = {}
local templates: { { BasePart } } = {}
local fans: { [BasePart]: Fan } = {}
local list: { Fan } = {}
local pool: { { { BasePart } } } = {}
local folder: Folder

local Supporters = {}

local function prepare()
	local models = ReplicatedStorage:WaitForChild("Modeles")
	for kind = 1, settings.Kinds do
		local model = models:WaitForChild(`Supporter{kind}`)
		local parts, rests = {}, {}
		for _, name in poses.Pieces do
			local part = (model :: any)[name]:Clone() :: BasePart
			local rest = part.CFrame
			table.insert(rests, rest.Rotation + rest.Position * settings.Size)
			part.Size *= settings.Size
			part.CastShadow = false
			table.insert(parts, part)
		end
		templates[kind] = parts
		pool[kind] = {}
		frames[kind] = {}
		for name, rows in poses.Clips :: { [string]: { { number } } } do
			local clip = {}
			for _, row in rows do
				local pose = {}
				for piece, rest in rests do
					local i = (piece - 1) * 7
					local position = Vector3.new(row[i + 1], row[i + 2], row[i + 3]) * settings.Size
					table.insert(
						pose,
						CFrame.new(position.X, position.Y, position.Z, row[i + 4], row[i + 5], row[i + 6], row[i + 7])
							* rest
					)
				end
				table.insert(clip, pose)
			end
			frames[kind][name] = clip
		end
	end
end

local function create(block: BasePart, order: number): Fan
	local seed = block:GetAttribute("Phase") :: number? or math.random()
	local kind = (order + math.floor(seed * 1000)) % settings.Kinds + 1
	local parts = table.remove(pool[kind])
	if not parts then
		parts = {}
		for _, template in templates[kind] do
			table.insert(parts :: { BasePart }, template:Clone())
		end
	end
	for _, part in parts :: { BasePart } do
		part.Parent = folder
	end
	if order % settings.LightEvery == 0 and not (parts :: { BasePart })[1]:FindFirstChild("Lumiere") then
		-- Une lumière douce de temps en temps, pour qu'on voie le public dans le noir
		local light = Instance.new("PointLight")
		light.Name = "Lumiere"
		light.Color = Color3.fromRGB(255, 236, 214)
		light.Brightness = settings.LightBrightness
		light.Range = settings.LightRange
		light.Shadows = false
		light.Parent = (parts :: { BasePart })[1]
	end
	block.Transparency = 1
	return {
		Block = block,
		Kind = kind,
		Parts = parts :: { BasePart },
		-- Le bloc a son côté -x vers l'arène ; un supporter regarde vers -z.
		Base = block.CFrame * CFrame.new(0, -block.Size.Y / 2, 0) * CFrame.Angles(0, math.rad(90 + (seed - 0.5) * 30), 0),
		Seed = seed,
		Clip = "Repos",
		StartedAt = -seed * 10,
		Current = table.clone(frames[kind].Repos[1]),
	}
end

local function remove(fan: Fan)
	for _, part in fan.Parts do
		part.Parent = nil
	end
	table.insert(pool[fan.Kind], fan.Parts)
end

-- Les arènes apparaissent et disparaissent avec les duels. Quelques supporters à la fois, pour ne pas figer l'image.
local function search(from: Vector3)
	local share = if Ui.isTouch() then settings.TouchShare else 1
	local old = fans
	local new = 0
	fans, list = {}, {}
	for order, instance in CollectionService:GetTagged("Public") do
		local block = instance :: BasePart
		if not block:IsDescendantOf(Workspace) or (block.Position - from).Magnitude > settings.ViewDistance then
			continue
		end
		local fan = old[block]
		if not fan then
			-- Sur téléphone, une partie des places reste vide.
			if (block:GetAttribute("Phase") :: number? or 0) > share then
				block.Transparency = 1
				continue
			elseif new >= settings.PerSearch then
				continue
			end
			new += 1
			fan = create(block, order)
		end
		fans[block] = fan
		table.insert(list, fan)
	end
	for block, fan in old do
		if not fans[block] then
			remove(fan)
		end
	end
end

-- Ce que fait un supporter maintenant, selon l'ambiance. Il va au bout de son geste avant d'en changer, sauf pour un K.O.
local function choose(fan: Fan, mood: string, excitement: number, now: number): string
	if mood == "KO" then
		return if fan.Seed < 0.65 then "Saut" elseif fan.Seed < 0.85 then "Poing" else "Vague"
	elseif mood == "Ooh" and fan.Seed < 0.75 then
		return "Ooh"
	end
	-- Un nouveau tirage toutes les quelques secondes, pas tous en même temps
	local draw = math.noise(fan.Seed * 97, math.floor(now / 4 + fan.Seed * 4) * 0.73) + 0.5
	if draw > 0.35 + 0.5 * excitement then
		return "Repos"
	end
	return ({ "Clap", "Vague", "Poing" })[math.floor(fan.Seed * 1000) % 3 + 1]
end

local tick = 0
local function update(now: number, from: Vector3)
	tick += 1
	local mood, excitement = Crowd.mood()
	local parts: { BasePart } = {}
	local places: { CFrame } = {}
	for index, fan in list do
		-- De loin, trois fois moins d'images : ça ne se voit pas.
		local far = (fan.Base.Position - from).Magnitude > settings.NearDistance
		if far and (index + tick) % 3 ~= 0 then
			continue
		end
		local clips = frames[fan.Kind]
		local speed = poses.Rate * (0.9 + fan.Seed * 0.2)
		local frame = math.floor((now - fan.StartedAt) * speed)
		if frame >= #clips[fan.Clip] or mood == "KO" then
			local wanted = choose(fan, mood, excitement, now)
			if wanted ~= fan.Clip then
				fan.Clip = wanted
				fan.StartedAt = now - fan.Seed * 0.4 -- jamais tous ensemble
				frame = math.floor((now - fan.StartedAt) * speed)
			end
		end
		local clip = clips[fan.Clip]
		local pose = clip[frame % #clip + 1]
		if frame >= #clip then
			fan.StartedAt = now - (frame % #clip) / speed
		end
		for i, part in fan.Parts do
			-- Un petit fondu : pas de saut quand il change de geste.
			local place = fan.Current[i]:Lerp(pose[i], if far then 0.9 else 0.65)
			fan.Current[i] = place
			table.insert(parts, part)
			table.insert(places, fan.Base * place)
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Supporters.start()
	folder = Instance.new("Folder")
	folder.Name = "Supporters"
	folder.Parent = Workspace
	task.spawn(function()
		prepare()
		local nextSearch, nextUpdate = 0, 0
		RunService.Heartbeat:Connect(function()
			local camera = Workspace.CurrentCamera
			local now = os.clock()
			if not camera or now < nextUpdate then
				return
			end
			nextUpdate = now + 1 / poses.Rate
			local from = camera.CFrame.Position
			if now >= nextSearch then
				nextSearch = now + settings.SearchTime
				search(from)
			end
			update(now, from)
		end)
	end)
end

return Supporters
