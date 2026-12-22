--!strict
-- L'annonceur du stade : une voix de synthèse Roblox lit le vrai nom des joueurs, avec l'écho d'un micro de stade.
-- Roblox limite le nombre de phrases par minute : on espace les annonces, et le texte s'affiche toujours.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local ClientSettings = require(script.Parent.ClientSettings)
local Ui = require(script.Parent.Ui)

local settings = Config.Announcer

local Announcer = {}
local speech: AudioTextToSpeech? = nil
local nextSpeech = 0
local latest = 0
local showBanner: ((victim: string, killer: string) -> ())? = nil

local function nameOf(model: Model): string
	local player = Players:GetPlayerFromCharacter(model)
	return if player then player.DisplayName else model.Name
end

local function wire(source: Instance, target: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = target
end

-- Voix -> écho -> réverbération -> haut-parleurs du joueur.
local function createSpeech(): AudioTextToSpeech
	local voice = Instance.new("AudioTextToSpeech")
	voice.Name = "Annonceur"
	voice.VoiceId = settings.VoiceId
	voice.AutoLocalize = false -- toujours en anglais, comme dans une vraie salle
	voice.Pitch = settings.Pitch
	voice.Speed = settings.Speed

	local echo = Instance.new("AudioEcho")
	echo.DelayTime = 0.28
	echo.Feedback = 0.3
	echo.WetLevel = -9
	echo.Parent = voice
	local reverb = Instance.new("AudioReverb")
	reverb.DecayTime = 2.5
	reverb.WetLevel = -8
	reverb.Parent = voice
	local output = Instance.new("AudioDeviceOutput")
	output.Player = Players.LocalPlayer
	output.Parent = voice

	wire(voice, echo)
	wire(echo, reverb)
	wire(reverb, output)
	voice.Parent = SoundService
	return voice
end

local function say(text: string)
	local now = Workspace:GetServerTimeNow()
	local volume = settings.Volume * ClientSettings.values.Volume / 100
	if now < nextSpeech or volume <= 0 then
		return
	end
	nextSpeech = now + settings.Pause
	latest += 1
	local id = latest
	task.spawn(function()
		local ok, message = pcall(function()
			local voice = speech or createSpeech()
			speech = voice
			voice:Pause()
			voice.Text = text
			voice.TimePosition = 0
			voice.Volume = volume
			local status = voice:LoadAsync()
			if status == Enum.AssetFetchStatus.Success and id == latest then
				voice:Play()
			end
		end)
		if not ok then
			warn(`Annonceur : {message}`)
		end
	end)
end

function Announcer.knockOut(victim: Model, killer: Model?)
	local victimName = nameOf(victim)
	local killerName = if killer then nameOf(killer) else ""
	if showBanner then
		showBanner(victimName, killerName)
	end
	-- « princesse_hugo » se lit mieux sans le tiret du bas.
	local spokenVictim = string.gsub(victimName, "_+", " ")
	local spokenKiller = string.gsub(killerName, "_+", " ")
	say(
		if killerName ~= ""
			then `{spokenVictim}... knocked OUUUT! By {spokenKiller}!`
			else `{spokenVictim}... knocked OUUUT!`
	)
end

function Announcer.start(gui: ScreenGui)
	-- En haut de l'écran, pour ne pas cacher le combat.
	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0.16)
	banner.Size = UDim2.fromOffset(800, 80)
	banner.BackgroundTransparency = 1
	banner.Visible = false
	banner.Parent = gui
	Ui.autoScale(banner, Vector2.new(800, 1))
	local title = Ui.title(banner, "", UDim2.fromScale(0.5, 0.3), UDim2.fromOffset(800, 46), 36)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	Ui.glowText(title, Ui.PINK, 3)
	local subtitle = Ui.label(banner, "", UDim2.fromOffset(0, 48), UDim2.fromOffset(800, 28), 22)
	subtitle.TextXAlignment = Enum.TextXAlignment.Center
	Ui.glowText(subtitle, Ui.INK, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = title

	local shown = 0
	showBanner = function(victim: string, killer: string)
		shown += 1
		local id = shown
		title.Text = `{victim} KNOCKED OUT !`
		subtitle.Text = if killer ~= "" then `by {killer}` else ""
		banner.Visible = true
		scale.Scale = 1.5
		local info = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(scale, info, { Scale = 1 }):Play()
		task.delay(settings.BannerTime, function()
			if id == shown then
				banner.Visible = false
			end
		end)
	end
end

return Announcer
