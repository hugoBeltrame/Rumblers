--!strict
local CombatService = require(script.Parent.CombatService)
local LobbyBoard = require(script.Parent.LobbyBoard)
local LobbyDecor = require(script.Parent.LobbyDecor)
local MatchService = require(script.Parent.MatchService)
local PartyService = require(script.Parent.PartyService)
local ProgressService = require(script.Parent.ProgressService)
local SettingsService = require(script.Parent.SettingsService)
local StatsService = require(script.Parent.StatsService)
local TrainingDummies = require(script.Parent.TrainingDummies)
local ZoneService = require(script.Parent.ZoneService)

LobbyDecor.start() -- en premier : pose les plateformes que MatchService utilise
StatsService.start()
ProgressService.start()
SettingsService.start()
PartyService.start()
MatchService.start() -- avant CombatService, qui utilise ses règles
CombatService.start()
ZoneService.start()
TrainingDummies.start()
LobbyBoard.start()
