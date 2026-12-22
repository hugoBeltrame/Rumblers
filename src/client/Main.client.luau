--!strict
local Players = game:GetService("Players")

local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local CombatController = require(script.Parent.CombatController)
local Controls = require(script.Parent.Controls)
local Crowd = require(script.Parent.Crowd)
local Hud = require(script.Parent.Hud)
local LocalFighter = require(script.Parent.LocalFighter)
local MovementController = require(script.Parent.MovementController)
local Music = require(script.Parent.Music)
local PartyHud = require(script.Parent.PartyHud)
local SceneEffects = require(script.Parent.SceneEffects)
local SceneLights = require(script.Parent.SceneLights)
local SettingsMenu = require(script.Parent.SettingsMenu)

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
Controls.start()
Hud.start()
PartyHud.start()
SceneEffects.start()
SceneLights.start()
Crowd.start()
Music.start()
SettingsMenu.start()
ClientSettings.start() -- en dernier : applique les réglages à tout le reste
