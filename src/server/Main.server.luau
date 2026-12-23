--!strict
local CombatService = require(script.Parent.CombatService)
local LobbyBoard = require(script.Parent.LobbyBoard)
local LobbyDecor = require(script.Parent.LobbyDecor)
local MatchService = require(script.Parent.MatchService)
local PartyService = require(script.Parent.PartyService)
local ProgressService = require(script.Parent.ProgressService)
local RankedService = require(script.Parent.RankedService)
local Servers = require(script.Parent.Servers)
local SettingsService = require(script.Parent.SettingsService)
local StatsService = require(script.Parent.StatsService)
local TopService = require(script.Parent.TopService)
local TradeService = require(script.Parent.TradeService)
local TrainingDummies = require(script.Parent.TrainingDummies)
local TutorialService = require(script.Parent.TutorialService)
local ZoneService = require(script.Parent.ZoneService)

local isMatch = Servers.detect()
if isMatch then
	Servers.clearLobby()
else
	LobbyDecor.start() -- en premier : pose les plateformes que MatchService utilise
end
Servers.start()
StatsService.start()
TopService.start()
ProgressService.start()
SettingsService.start()
PartyService.start()
-- MatchService avant CombatService, qui utilise ses règles
if isMatch then
	MatchService.startHost()
	CombatService.start()
else
	MatchService.start()
	CombatService.start()
	RankedService.start()
	ZoneService.start()
	TrainingDummies.start()
	TutorialService.start()
	TradeService.start()
	LobbyBoard.start()
end
