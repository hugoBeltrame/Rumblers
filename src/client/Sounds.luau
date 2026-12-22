--!strict
-- Joue les sons listés dans SoundIds. Un son à 0 est simplement ignoré.

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local SoundIds = require(game:GetService("ReplicatedStorage").Shared.SoundIds)
local ClientSettings = require(script.Parent.ClientSettings)

local MAX_DURATION = 12

local Sounds = {}

local function create(name: string): Sound?
	local id = SoundIds[name] or 0
	if id == 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	sound.Volume = 0.5 * ClientSettings.values.Volume / 100
	-- Petite variation pour que les coups ne sonnent pas tous pareil
	sound.PlaybackSpeed = 0.93 + math.random() * 0.14
	return sound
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
