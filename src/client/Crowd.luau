--!strict
-- Le public, seulement pendant un duel : un bruit de fond qui monte avec l'action, et des réactions à ce qui se passe dans le match.
-- Les sons sont dans src/shared/SoundIds.luau (Crowd...). Tant qu'ils valent 0, le public est muet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)

local ClientSettings = require(script.Parent.ClientSettings)
local Sounds = require(script.Parent.Sounds)
local Stadium = require(script.Parent.Stadium)

local settings = Config.Crowd

-- Ce que chaque événement ajoute à l'excitation (0 à 1), et le son qu'il déclenche.
local REACTIONS: { [string]: { Excitement: number, Sound: string? } } = {
	Light = { Excitement = 0.04 },
	Heavy = { Excitement = 0.12 },
	Slam = { Excitement = 0.12 },
	Dodged = { Excitement = 0.08 },
	Countered = { Excitement = 0.25, Sound = "CrowdOoh" },
	WallStun = { Excitement = 0.35, Sound = "CrowdOoh" },
	KO = { Excitement = 1, Sound = "CrowdRoar" },
	RoundStart = { Excitement = 0.5, Sound = "CrowdOoh" },
	MatchEnd = { Excitement = 1, Sound = "CrowdCheer" },
}

local Crowd = {}
local excitement = 0
local quietUntil = 0
local mood = "Calme" -- ou « Ooh » et « KO », pendant un moment
local moodUntil = 0

function Crowd.react(event: string)
	local reaction = REACTIONS[event]
	if not reaction or not Stadium.duel() then
		return
	end
	excitement = math.min(1, excitement + reaction.Excitement)
	local now = Workspace:GetServerTimeNow()
	if event == "KO" or event == "MatchEnd" then
		mood, moodUntil = "KO", now + Config.Scene.CelebrationTime
	elseif (event == "WallStun" or event == "Countered") and (mood ~= "KO" or now >= moodUntil) then
		mood, moodUntil = "Ooh", now + 1.6
	end
	-- Un « ooh » ne coupe jamais un autre cri, mais un K.O. passe toujours.
	if reaction.Sound and (now >= quietUntil or reaction.Excitement >= 1) then
		quietUntil = now + settings.ReactionPause
		Sounds.play(reaction.Sound)
	end
end

-- Pour les supporters : l'humeur du moment et l'excitation (0 à 1)
function Crowd.mood(): (string, number)
	return if Workspace:GetServerTimeNow() < moodUntil then mood else "Calme", excitement
end

function Crowd.start()
	RunService.Heartbeat:Connect(function(dt: number)
		excitement = math.max(0, excitement - dt / settings.CalmTime)
	end)
	if SoundIds.CrowdLoop == 0 then
		return
	end
	local ambience = Instance.new("Sound")
	ambience.Name = "AmbianceStade"
	ambience.SoundId = `rbxassetid://{SoundIds.CrowdLoop}`
	ambience.Looped = true
	ambience.Volume = 0
	ambience.Parent = SoundService
	ambience:Play()

	RunService.Heartbeat:Connect(function(dt: number)
		local target = 0
		if Stadium.duel() then
			target = settings.QuietVolume + (settings.LoudVolume - settings.QuietVolume) * excitement
		end
		target *= ClientSettings.values.Volume / 100
		ambience.Volume += (target - ambience.Volume) * (1 - math.exp(-4 * dt))
	end)
end

return Crowd
