--!strict
-- Trois petits oiseaux tournent autour de la tête d'un combattant étourdi.
-- Modèle et vol faits dans Blender (tools/blender/supporters.py). En première personne, ils passent devant les yeux.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ScenePoses = require(ReplicatedStorage.Shared.ScenePoses)

local COUNT = 3
local FADE = 0.15 -- secondes pour grossir à l'arrivée et rapetisser au départ
local ABOVE_HEAD = 1.25

type Piece = { Part: BasePart, Rest: CFrame, Size: Vector3, Index: number }

local flight = ScenePoses.Oiseaux
local frames: { { CFrame } } = {}
for _, row in flight.Clips.Tour do
	local pose = {}
	for i = 1, #row, 7 do
		table.insert(pose, CFrame.new(row[i], row[i + 1], row[i + 2], row[i + 3], row[i + 4], row[i + 5], row[i + 6]))
	end
	table.insert(frames, pose)
end

local StunBirds = {}
local flying: { [Model]: { Until: number } } = {}

local function build(parent: Instance): { { Piece } }
	local source = ReplicatedStorage:WaitForChild("Modeles"):WaitForChild("Oiseau")
	local birds = {}
	for _ = 1, COUNT do
		local pieces = {}
		for index, name in flight.Pieces do
			local part = (source :: any)[name]:Clone() :: BasePart
			part.CastShadow = false
			part.Parent = parent
			table.insert(pieces, { Part = part, Rest = part.CFrame, Size = part.Size, Index = index })
		end
		table.insert(birds, pieces)
	end
	return birds
end

-- Là où ils tournent, et de quelle taille. Pour soi-même, un peu plus loin et plus haut que les yeux.
local function center(target: Model, head: BasePart): (CFrame, number, number)
	local camera = Workspace.CurrentCamera
	if camera and target == Players.LocalPlayer.Character and head.LocalTransparencyModifier > 0.5 then
		local view = camera.CFrame
		return view * CFrame.new(0, 1.15, 0) * CFrame.Angles(math.rad(4), 0, 0), 2.1, 0.8
	end
	return CFrame.new(head.Position + Vector3.new(0, ABOVE_HEAD, 0)), 1, 1.1
end

function StunBirds.play(target: Model, duration: number)
	local head = target:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local now = os.clock()
	if flying[target] then
		flying[target].Until = now + duration -- déjà étourdi : les mêmes oiseaux restent
		return
	end
	local state = { Until = now + duration }
	flying[target] = state
	local folder = Instance.new("Folder")
	folder.Name = "Oiseaux"
	folder.Parent = Workspace
	local birds = build(folder)

	-- Juste après la caméra, pour que les oiseaux ne tremblent pas devant les yeux
	local step = "Oiseaux" .. HttpService:GenerateGUID(false)
	RunService:BindToRenderStep(step, Enum.RenderPriority.Camera.Value + 2, function()
		local time = os.clock()
		if time >= state.Until or not head:IsDescendantOf(Workspace) or target:GetAttribute("KO") then
			RunService:UnbindFromRenderStep(step)
			folder:Destroy()
			flying[target] = nil
			return
		end
		local grow = math.clamp(math.min(time - now, state.Until - time) / FADE, 0.05, 1)
		local middle, radius, size = center(target, head)
		size *= grow
		for i, bird in birds do
			local at = ((time - now) * flight.Rate + (i - 1) * #frames / COUNT) % #frames
			local first, second = frames[math.floor(at) + 1], frames[math.floor(at + 1) % #frames + 1]
			for _, piece in bird do
				local pose = first[piece.Index]:Lerp(second[piece.Index], at % 1)
				local body = first[1].Position:Lerp(second[1].Position, at % 1)
				-- Le cercle s'agrandit avec `radius`, l'oiseau avec `size`.
				local place = pose.Position - body
				piece.Part.Size = piece.Size * size
				piece.Part.CFrame = middle
					* CFrame.new(body * radius + place * size)
					* pose.Rotation
					* CFrame.new(piece.Rest.Position * size)
					* piece.Rest.Rotation
			end
		end
	end)
end

return StunBirds
