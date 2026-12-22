--!strict
local CombatService = require(script.Parent.CombatService)
local MatchService = require(script.Parent.MatchService)
local StatsService = require(script.Parent.StatsService)
local TrainingDummies = require(script.Parent.TrainingDummies)

StatsService.start()
MatchService.start() -- avant CombatService, qui utilise ses règles
CombatService.start()
TrainingDummies.start()
