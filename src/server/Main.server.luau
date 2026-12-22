--!strict
local CombatService = require(script.Parent.CombatService)
local MatchService = require(script.Parent.MatchService)
local PartyService = require(script.Parent.PartyService)
local StatsService = require(script.Parent.StatsService)
local TrainingDummies = require(script.Parent.TrainingDummies)

StatsService.start()
PartyService.start()
MatchService.start() -- avant CombatService, qui utilise ses règles
CombatService.start()
TrainingDummies.start()
