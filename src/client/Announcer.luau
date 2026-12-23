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
local NeonFx = require(script.Parent.NeonFx)
local Ui = require(script.Parent.Ui)

local settings = Config.Announcer

local WIDTH, HEIGHT = 1000, 64 -- le bandeau d'un K.O.
local MAX_TEXT = 32
local LETTER = 0.66 -- largeur moyenne d'une lettre, par rapport à la taille du texte
local WHITE = Color3.new(1, 1, 1)
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.15),
	NumberSequenceKeypoint.new(0.8, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})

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

-- Un trait de laser au bord du bandeau, qui s'efface aux deux bouts
local function edge(parent: Instance, y: number, first: Color3, second: Color3)
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, y)
	line.Size = UDim2.new(1, 0, 0, 3)
	line.BackgroundColor3 = WHITE
	line.BorderSizePixel = 0
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(first, second)
	shade.Transparency = FADE
	shade.Parent = line
	line.Parent = parent
end

function Announcer.start(gui: ScreenGui)
	-- En haut de l'écran, pour ne pas cacher le combat. Le bandeau s'ouvre depuis le milieu.
	local banner = Instance.new("CanvasGroup")
	banner.Name = "KO"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0.145)
	banner.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	banner.BackgroundTransparency = 1
	banner.Visible = false
	banner.Parent = gui
	Ui.autoScale(banner, Vector2.new(WIDTH, 1))
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Ui.INK
	back.BorderSizePixel = 0
	local backShade = Instance.new("UIGradient")
	backShade.Transparency = FADE
	backShade.Parent = back
	back.Parent = banner
	edge(banner, 0.04, Ui.BLUE, Ui.PINK)
	edge(banner, 0.96, Ui.PINK, Ui.BLUE)

	-- Une seule phrase, dans un seul style : les deux noms ont la même taille et la même couleur.
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	line.BackgroundTransparency = 1
	line.Parent = banner
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 18)
	layout.Parent = line
	Ui.icon(line, "KO", UDim2.new(), 34, Ui.PINK).LayoutOrder = 1
	local text = Ui.title(line, "", UDim2.new(), UDim2.fromScale(0, 1), MAX_TEXT)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.LayoutOrder = 2
	text.TextColor3 = WHITE
	Ui.glowText(text, Ui.PINK, 3)
	Ui.icon(line, "KO", UDim2.new(), 34, Ui.PINK).LayoutOrder = 3

	local shown = 0
	showBanner = function(victim: string, killer: string)
		shown += 1
		local id = shown
		local sentence = if killer ~= "" then `{victim} KNOCKED OUT BY {killer} !` else `{victim} KNOCKED OUT !`
		text.Text = Ui.upper(sentence)
		-- Deux noms très longs tiennent quand même sur la ligne.
		text.TextSize = math.min(MAX_TEXT, (WIDTH - 200) / (utf8.len(sentence) or #sentence) / LETTER)
		banner.Visible = true
		banner.GroupTransparency = 0
		banner.Size = UDim2.fromOffset(if NeonFx.isCalm() then WIDTH else 40, HEIGHT)
		local open = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		TweenService:Create(banner, open, { Size = UDim2.fromOffset(WIDTH, HEIGHT) }):Play()
		if not NeonFx.isCalm() then
			NeonFx.sweep(back, Ui.PINK, 0.5, 120)
		end
		task.delay(settings.BannerTime, function()
			if id ~= shown then
				return
			end
			local close = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(banner, close, { GroupTransparency = 1 }):Play()
			task.wait(0.25)
			if id == shown then
				banner.Visible = false
			end
		end)
	end
end

return Announcer
