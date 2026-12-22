--!strict
local Players = game:GetService("Players")

local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local CombatController = require(script.Parent.CombatController)
local Controls = require(script.Parent.Controls)
local Crowd = require(script.Parent.Crowd)
local EndScreen = require(script.Parent.EndScreen)
local EnemyBars = require(script.Parent.EnemyBars)
local Footsteps = require(script.Parent.Footsteps)
local Hud = require(script.Parent.Hud)
local LobbyHud = require(script.Parent.LobbyHud)
local LocalFighter = require(script.Parent.LocalFighter)
local MovementController = require(script.Parent.MovementController)
local Music = require(script.Parent.Music)
local PartyHud = require(script.Parent.PartyHud)
local SceneEffects = require(script.Parent.SceneEffects)
local SceneLights = require(script.Parent.SceneLights)
local ScreenEffects = require(script.Parent.ScreenEffects)
local SettingsMenu = require(script.Parent.SettingsMenu)
local Sounds = require(script.Parent.Sounds)
local Streaks = require(script.Parent.Streaks)
local TouchButtons = require(script.Parent.TouchButtons)

local player = Players.LocalPlayer

local function onCharacter(character: Model)
	MovementController.reset()
	CombatController.reset()
	LocalFighter.set(character)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

CameraController.start()
MovementController.start()
CombatController.start()
Streaks.start()
TouchButtons.start()
Controls.setup()
Hud.start()
EndScreen.start()
EnemyBars.start()
ScreenEffects.start()
PartyHud.start()
SceneEffects.start()
SceneLights.start()
Sounds.start()
Footsteps.start()
Crowd.start()
Music.start()
SettingsMenu.start()
LobbyHud.start(SettingsMenu.toggle, SettingsMenu.toggleKeys)
ClientSettings.start() -- en dernier : applique les réglages à tout le reste
