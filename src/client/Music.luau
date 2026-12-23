--!strict
-- La musique, en duel, à l'entraînement et moins fort au lobby : un morceau au hasard à chaque fois, plus bas pendant un K.O.
-- Les morceaux sont dans src/shared/SoundIds.luau (Music1, Music2...). Ceux qui valent 0 sont ignorés.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)

local ClientSettings = require(script.Parent.ClientSettings)
local Place = require(script.Parent.Place)
local Stadium = require(script.Parent.Stadium)

local settings = Config.Music

local Music = {}
local duckedUntil = 0

-- Baisse la musique un moment, pour laisser la place à l'annonceur et au public.
function Music.duck()
	duckedUntil = Workspace:GetServerTimeNow() + settings.DuckTime
end

local function tracks(): { number }
	local ids = {}
	for name, id in SoundIds do
		if string.match(name, "^Music%d+$") and id ~= 0 then
			table.insert(ids, id)
		end
	end
	return ids
end

-- L'endroit où on se bat, ou rien dans le lobby.
local function fightGround(): BasePart?
	local ground = Stadium.here()
	return if ground and ground.Parent ~= Workspace:FindFirstChild("Map") then ground else nil
end

function Music.start()
	local ids = tracks()
	if #ids == 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "Musique"
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService

	local current: (BasePart | string)? = nil
	RunService.Heartbeat:Connect(function(dt: number)
		local fight = fightGround()
		local ground = fight or (if Place.inLobby() then "Lobby" else nil)
		if ground and ground ~= current then
			sound.SoundId = `rbxassetid://{ids[math.random(#ids)]}`
			sound.TimePosition = 0
			sound:Play()
			current = ground
		end
		local target = 0
		if ground then
			local ducked = Workspace:GetServerTimeNow() < duckedUntil
			target = settings.Volume * (if not fight then settings.LobbyShare elseif ducked then settings.DuckedShare else 1)
			target *= ClientSettings.values.Music / 100 * ClientSettings.values.Volume / 100
		end
		sound.Volume += (target - sound.Volume) * (1 - math.exp(-settings.FadeSpeed * dt))
		if not ground and sound.IsPlaying and sound.Volume < 0.005 then
			sound:Stop()
			current = nil -- pas avant : la caméra peut sortir un instant du stade entre deux manches
		end
	end)
end

return Music
