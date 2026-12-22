--!strict
local Players = game:GetService("Players")

local CameraController = require(script.Parent.CameraController)
local CombatController = require(script.Parent.CombatController)
local Controls = require(script.Parent.Controls)
local Hud = require(script.Parent.Hud)
local LocalFighter = require(script.Parent.LocalFighter)
local MovementController = require(script.Parent.MovementController)
local PartyHud = require(script.Parent.PartyHud)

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
