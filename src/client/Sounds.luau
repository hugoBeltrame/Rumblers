--!strict
-- Joue les sons du jeu. Les sons de combat sont tous dans un seul fichier (SoundIds.Bank), découpé par SoundBank.
-- Un numéro mis dans SoundIds remplace le son du même nom. Un son sans numéro est simplement ignoré.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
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

-- Charge les sons d'avance : sinon le premier coup de chaque sorte arrive en retard.
function Sounds.start()
	local list = {}
	for _, id in SoundIds do
		if id ~= 0 then
			local sound = Instance.new("Sound")
			sound.SoundId = `rbxassetid://{id}`
			table.insert(list, sound)
		end
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
end

function Sounds.play(name: string)
	local sound = create(name)
	if sound then
		sound.Parent = SoundService
		sound:Play()
		Debris:AddItem(sound, MAX_DURATION)
	end
end

function Sounds.playAt(name: string, position: Vector3)
	local sound = create(name)
	if sound then
		local attachment = Instance.new("Attachment")
		attachment.Parent = Workspace.Terrain
		attachment.WorldPosition = position
		sound.RollOffMaxDistance = 120
		sound.Parent = attachment
		sound:Play()
		Debris:AddItem(attachment, MAX_DURATION)
	end
end

return Sounds
