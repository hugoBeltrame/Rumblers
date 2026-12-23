--!strict
-- Joue les sons du jeu. Les sons de combat sont tous dans un seul fichier (SoundIds.Bank), découpé par SoundBank.
-- Un numéro mis dans SoundIds remplace le son du même nom. Un son sans numéro est simplement ignoré.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local RecordedHits = require(ReplicatedStorage.Shared.RecordedHits)
local SoundBank = require(ReplicatedStorage.Shared.SoundBank)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)
local ClientSettings = require(script.Parent.ClientSettings)

local MAX_DURATION = 12

local Sounds = {}
local lastTake: { [string]: number } = {}

-- Jamais deux fois de suite la même variante, pour que les coups ne sonnent pas tous pareil.
local function nextTake(name: string, count: number): number
	local take = math.random(count)
	if count > 1 and take == lastTake[name] then
		take = take % count + 1
	end
	lastTake[name] = take
	return take
end

-- Un vrai coup enregistré, qui s'ajoute au son fabriqué.
local function createRecorded(name: string): Sound?
	local takes = RecordedHits[name]
	if not takes or (SoundIds[name] or 0) ~= 0 then
		return nil
	end
	local take = takes[nextTake("Vrai" .. name, #takes)]
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{take.Id}`
	sound.Volume = take.Volume * Config.HitVolume * ClientSettings.values.Volume / 100
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = take.Region
	sound.PlaybackSpeed = take.Speed * (0.95 + math.random() * 0.1)
	return sound
end

local function create(name: string): Sound?
	local entry = SoundBank[name]
	local ownId = SoundIds[name] or 0
	local id = if ownId ~= 0 then ownId elseif entry then SoundIds.Bank else 0
	if id == 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	local volume = Config.Crowd.Reactions[name] or (if entry then entry.Volume else 0.5) * Config.HitVolume
	sound.Volume = volume * ClientSettings.values.Volume / 100
	if ownId == 0 then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = entry.Regions[nextTake(name, #entry.Regions)]
	end
	sound.PlaybackSpeed = 0.95 + math.random() * 0.1
	return sound
end

-- Charge les sons d'avance et les garde : Roblox oublie un son que plus rien n'utilise, et le coup suivant arrive en retard.
function Sounds.start()
	local reserve = Instance.new("Folder")
	reserve.Name = "SonsPrets"
	reserve.Parent = SoundService
	local list = {}
	local known: { [number]: boolean } = {}
	local function keep(id: number)
		if id ~= 0 and not known[id] then
			known[id] = true
			local sound = Instance.new("Sound")
			sound.SoundId = `rbxassetid://{id}`
			sound.Parent = reserve
			table.insert(list, sound)
		end
	end
	for _, id in SoundIds do
		keep(id)
	end
	for _, takes in RecordedHits do
		for _, take in takes do
			keep(take.Id)
		end
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
end

local function soundsFor(name: string): { Sound }
	local list = {}
	table.insert(list, create(name) :: any)
	table.insert(list, createRecorded(name) :: any)
	return list
end

-- `level` : entre 0 et 1, pour un son plus discret que d'habitude.
function Sounds.play(name: string, level: number?)
	for _, sound in soundsFor(name) do
		sound.Volume *= level or 1
		sound.Parent = SoundService
		sound:Play()
		Debris:AddItem(sound, MAX_DURATION)
	end
end

function Sounds.playAt(name: string, position: Vector3)
	local attachment = Instance.new("Attachment")
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = position
	Debris:AddItem(attachment, MAX_DURATION)
	for _, sound in soundsFor(name) do
		sound.RollOffMaxDistance = 120
		sound.Parent = attachment
		sound:Play()
	end
end

return Sounds
