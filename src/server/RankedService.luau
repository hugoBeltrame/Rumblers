--!strict
-- Le mode ranked : la file d'attente, le vote de map, puis le départ du match (joué par MatchService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Ranks = require(Shared.Ranks)

local MatchService = require(script.Parent.MatchService)
local PartyService = require(script.Parent.PartyService)
local ProgressService = require(script.Parent.ProgressService)
local TopService = require(script.Parent.TopService)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest
local RankedState = ReplicatedStorage.Remotes.RankedState
local settings = Config.Ranked

-- Les pièces d'une map montrées pendant le vote : le terrain, sans le stade autour
local PREVIEW_PARTS = {
	"Sol", "Bloc", "Pied", "Table", "Arche", "Rampe", "MurWallRun", "Tyrolienne", "JumpPad", "Pilier", "Tribune", "Etage",
	"Obelisque", "Tour",
}

type Entry = Ranks.Entry<Player>
type Vote = {
	Teams: { { Player } },
	Maps: { string },
	Choices: { [Player]: string },
	EndsAt: number,
	Changed: boolean,
}

local RankedService = {}
local queues: { [string]: { Entry } } = {}
local voteOf: { [Player]: Vote } = {}
local random = Random.new()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function entryOf(player: Player): (Entry?, string?)
	for mode, queue in queues do
		for _, entry in queue do
			if table.find(entry.Members, player) then
				return entry, mode
			end
		end
	end
	return nil, nil
end

local function waitingIn(mode: string): number
	local count = 0
	for _, entry in queues[mode] do
		count += #entry.Members
	end
	return count
end

-- Dit à tous ceux qui attendent dans une file combien ils sont.
local function publishQueue(mode: string)
	local count = waitingIn(mode)
	for _, entry in queues[mode] do
		for _, member in entry.Members do
			RankedState:FireClient(member, { Kind = "Queue", Mode = mode, Since = entry.Since, Count = count })
		end
	end
end

local function leaveQueue(player: Player, message: string?)
	local entry, mode = entryOf(player)
	if not entry or not mode then
		return
	end
	table.remove(queues[mode], table.find(queues[mode], entry))
	for _, member in entry.Members do
		RankedState:FireClient(member, { Kind = "None", Message = message })
	end
	publishQueue(mode)
end

local function joinQueue(player: Player, mode: string)
	local teamSize = Ranks.MODES[mode]
	local members = PartyService.membersOf(player)
	local function refuse(message: string)
		RankedState:FireClient(player, { Kind = "None", Message = message })
	end
	if not teamSize or voteOf[player] then
		return
	elseif members[1] ~= player then
		refuse("Seul le chef du groupe peut lancer un match ranked")
		return
	elseif #members > teamSize then
		refuse(`Ton groupe est trop grand pour le {mode} ranked`)
		return
	end
	local points = 0
	for _, member in members do
		if not MatchService.isFree(member) or voteOf[member] then
			refuse("Un membre de ton groupe est occupé")
			return
		elseif not ProgressService.isLoaded(member) then
			refuse("Ta progression charge encore, réessaie dans un instant")
			return
		end
		local missing = ProgressService.matchesMissing(member)
		if missing > 0 then
			local who = if member == player then "Il te reste" else `Il reste à {member.DisplayName}`
			refuse(`{who} {missing} {if missing > 1 then "parties" else "partie"} à jouer avant le ranked`)
			return
		end
		points += ProgressService.pointsOf(member) / #members
	end
	for _, member in members do
		leaveQueue(member)
	end
	table.insert(queues[mode], { Members = members, Points = points, Since = now() })
	publishQueue(mode)
end

local function card(player: Player): { [string]: any }
	return {
		Id = player.UserId,
		Name = player.DisplayName,
		Points = ProgressService.pointsOf(player),
		Place = TopService.placeOf(player.UserId),
	}
end

local function votersOf(vote: Vote): { Player }
	local voters = table.clone(vote.Teams[1])
	return table.move(vote.Teams[2], 1, #vote.Teams[2], #voters + 1, voters)
end

local function count(vote: Vote): { [string]: number }
	local votes: { [string]: number } = {}
	for _, map in vote.Choices do
		votes[map] = (votes[map] or 0) + 1
	end
	return votes
end

local function publishVote(vote: Vote, chosen: string?)
	local cards = {}
	for team, players in vote.Teams do
		cards[team] = {}
		for _, player in players do
			table.insert(cards[team], card(player))
		end
	end
	for _, player in votersOf(vote) do
		RankedState:FireClient(player, {
			Kind = "Vote",
			Maps = vote.Maps,
			Votes = count(vote),
			Mine = vote.Choices[player],
			EndsAt = vote.EndsAt,
			Teams = cards,
			Chosen = chosen,
		})
	end
end

-- Trois maps au hasard parmi celles à la bonne taille
local function pickMaps(playerCount: number): { string }
	local maps = MatchService.mapsFor(playerCount)
	random:Shuffle(maps)
	return table.move(maps, 1, math.min(#maps, settings.VoteMaps), 1, {})
end

local function allHere(players: { Player }): boolean
	for _, player in players do
		if not player.Parent then
			return false
		end
	end
	return true
end

-- Le vote, puis le match. `teams` : les groupes choisis, par équipe.
local function runVote(teams: { { Entry } }, mode: string, bots: boolean)
	local vote: Vote = {
		Teams = { {}, {} },
		Maps = pickMaps(Ranks.MODES[mode] * 2),
		Choices = {},
		EndsAt = now() + settings.VoteTime,
		Changed = true,
	}
	for team, entries in teams do
		for _, entry in entries do
			table.move(entry.Members, 1, #entry.Members, #vote.Teams[team] + 1, vote.Teams[team])
		end
	end
	local voters = votersOf(vote)
	for _, player in voters do
		voteOf[player] = vote
	end
	MatchService.hold(voters, true)

	-- Une fois que tout le monde a voté, inutile d'attendre la fin du temps.
	while now() < vote.EndsAt and allHere(voters) do
		if vote.Changed then
			vote.Changed = false
			local voted = 0
			for _ in vote.Choices do
				voted += 1
			end
			if voted == #voters then
				vote.EndsAt = math.min(vote.EndsAt, now() + 1)
			end
			publishVote(vote)
		end
		task.wait(0.1)
	end
	local map = Ranks.winner(vote.Maps, count(vote), random:NextNumber())
	if allHere(voters) then
		publishVote(vote, map)
		task.wait(settings.ChosenTime)
	end

	for _, player in voters do
		voteOf[player] = nil
	end
	if not allHere(voters) then
		-- Quelqu'un est parti : les autres groupes reprennent leur place dans la file.
		MatchService.hold(voters, false)
		for _, entries in teams do
			for _, entry in entries do
				if allHere(entry.Members) then
					table.insert(queues[mode], entry)
				else
					for _, member in entry.Members do
						if member.Parent then
							RankedState:FireClient(member, { Kind = "None", Message = "Un membre de ton groupe est parti" })
						end
					end
				end
			end
		end
		publishQueue(mode)
		return
	end
	for _, player in voters do
		RankedState:FireClient(player, { Kind = "None" })
	end
	MatchService.launch({
		Teams = vote.Teams,
		Mode = mode,
		Size = #vote.Teams[1],
		Bots = bots,
		Counted = not bots,
		Ranked = true,
		Map = map,
	})
end

local function start(teams: { { Entry } }, mode: string, bots: boolean)
	for _, entries in teams do
		for _, entry in entries do
			table.remove(queues[mode], table.find(queues[mode], entry))
		end
	end
	publishQueue(mode)
	task.spawn(function()
		local ok, message = pcall(runVote, teams, mode, bots)
		if not ok then
			warn(`Vote interrompu : {message}`)
			for _, entries in teams do
				for _, entry in entries do
					MatchService.hold(entry.Members, false)
					for _, member in entry.Members do
						voteOf[member] = nil
						RankedState:FireClient(member, { Kind = "None", Message = "Le vote a été interrompu" })
					end
				end
			end
		end
	end)
end

local function updateQueue(mode: string)
	local queue = queues[mode]
	-- Un joueur parti jouer ailleurs, ou un groupe qui a changé, ne cherche plus.
	for _, entry in table.clone(queue) do
		local members = PartyService.membersOf(entry.Members[1])
		local same = #members == #entry.Members
		for _, member in entry.Members do
			same = same and table.find(members, member) ~= nil and MatchService.isFree(member)
		end
		if not same then
			leaveQueue(entry.Members[1])
		end
	end
	local teams = Ranks.pickTeams(queue, Ranks.MODES[mode], now())
	if teams then
		start(teams, mode, false)
	elseif RunService:IsStudio() and #queue == 1 and #queue[1].Members == Ranks.MODES[mode] then
		-- Pour essayer seul dans Studio. En ligne, un match ranked se joue toujours contre de vrais joueurs.
		if now() - queue[1].Since >= settings.StudioBotDelay then
			start({ { queue[1] }, {} }, mode, true)
		end
	end
end

local function onVote(player: Player, map: string)
	local vote = voteOf[player]
	if vote and table.find(vote.Maps, map) and now() < vote.EndsAt and vote.Choices[player] ~= map then
		vote.Choices[player] = map
		vote.Changed = true
	end
end

-- Une copie légère de chaque map, que les joueurs voient en 3D pendant le vote.
local function buildPreviews()
	local folder = Instance.new("Folder")
	folder.Name = "ApercusMaps"
	for _, map in ServerStorage:WaitForChild("Arenes"):GetChildren() do
		local preview = Instance.new("Model")
		preview.Name = map.Name
		for _, item in map:GetChildren() do
			if item:IsA("BasePart") and table.find(PREVIEW_PARTS, item.Name) then
				local copy = item:Clone()
				copy:ClearAllChildren()
				for _, tag in copy:GetTags() do
					copy:RemoveTag(tag)
				end
				copy.Parent = preview
			end
		end
		preview.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function RankedService.start()
	for mode in Ranks.MODES do
		queues[mode] = {}
	end
	buildPreviews()
	MatchService.queueRanked = function(player: Player, mode: string)
		-- Au retour d'un match à deux, un seul des deux relance la recherche pour tout le groupe.
		if PartyService.membersOf(player)[1] == player then
			joinQueue(player, mode)
		end
	end
	LobbyRequest.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
		if action == "LeaveRanked" then
			leaveQueue(player)
		elseif typeof(value) ~= "string" then
			return
		elseif action == "Ranked" then
			joinQueue(player, value)
		elseif action == "Vote" then
			onVote(player, value)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		leaveQueue(player, "Un membre de ton groupe est parti")
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for mode in Ranks.MODES do
				updateQueue(mode)
			end
		end
	end)
end

return RankedService
