--!strict
-- Files d'attente et duels en manches. Se placer sur une plateforme du lobby lance un duel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local MatchRules = require(Shared.MatchRules)

local Bot = require(script.Parent.Bot)
local CombatService = require(script.Parent.CombatService)
local PartyService = require(script.Parent.PartyService)
local StatsService = require(script.Parent.StatsService)

local MatchState = ReplicatedStorage.Remotes.MatchState
local settings = Config.Match

type Participant = {
	Name: string,
	Player: Player?, -- nil pour un bot
	Team: number,
	Slot: number, -- place au départ
	Character: Model?,
	Alive: boolean,
	Left: boolean,
}

type Match = {
	Arena: Model,
	Participants: { Participant },
	Scores: { number },
	Fighting: boolean,
	Ranked: boolean, -- faux contre un bot ou entre amis : rien n'est compté
}

type Queue = { Pad: BasePart, Title: string, TeamSize: number, Bot: boolean, ReadySince: number? }

local MatchService = {}
local matchOf: { [Player]: Match } = {}
local fighterOf: { [Model]: { Match: Match, Participant: Participant } } = {}

-- Chaque duel joue sur sa propre copie de map, loin du lobby et des autres duels.
local MAX_MATCHES = 8
local POSITION_SPACING = 600
local usedPositions: { [number]: boolean } = {}
local lastMap: string? = nil
local random = Random.new()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function publish(match: Match, phase: string, extra: { [string]: any }?)
	for _, participant in match.Participants do
		if participant.Player and not participant.Left then
			local team = participant.Team
			local state: { [string]: any } = {
				Phase = phase,
				YourScore = match.Scores[team],
				TheirScore = match.Scores[3 - team],
				YourTeam = team,
			}
			for key, value in extra or {} do
				state[key] = value
			end
			MatchState:FireClient(participant.Player, state)
		end
	end
end

local function spawnPoint(match: Match, participant: Participant): CFrame
	local mine = match.Arena:FindFirstChild(`Depart{participant.Team}`) :: BasePart
	local other = match.Arena:FindFirstChild(`Depart{3 - participant.Team}`) :: BasePart
	return CFrame.lookAt(mine.Position, other.Position) * CFrame.new((participant.Slot - 1) * 6, 0, 0)
end

local function setFrozen(match: Match, frozen: boolean)
	for _, participant in match.Participants do
		if participant.Character then
			participant.Character:SetAttribute("Frozen", frozen)
		end
	end
end

-- Place un personnage de joueur dans l'arène dès qu'il apparaît.
local function placeCharacter(match: Match, participant: Participant, character: Model)
	if participant.Character and participant.Character ~= character then
		fighterOf[participant.Character] = nil
	end
	participant.Character = character
	fighterOf[character] = { Match = match, Participant = participant }
	character:SetAttribute("Frozen", not match.Fighting)
	character:PivotTo(spawnPoint(match, participant))
end

local function closestEnemy(match: Match, participant: Participant): Model?
	local character = participant.Character
	local best: Model? = nil
	local bestDistance = math.huge
	for _, other in match.Participants do
		if character and other.Team ~= participant.Team and other.Alive and other.Character then
			local distance = (other.Character:GetPivot().Position - character:GetPivot().Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = other.Character, distance
			end
		end
	end
	return best
end

local function removeBot(participant: Participant)
	if not participant.Player and participant.Character then
		fighterOf[participant.Character] = nil
		participant.Character:Destroy()
		participant.Character = nil
	end
end

local function spawnEveryone(match: Match)
	for _, participant in match.Participants do
		participant.Alive = false
		local player = participant.Player
		if participant.Left then
			continue
		elseif player then
			-- Roblox place d'abord le personnage au lobby, on le déplace juste après.
			task.spawn(function()
				local ok = pcall(player.LoadCharacterAsync, player)
				local character = player.Character
				if ok and character and matchOf[player] == match then
					placeCharacter(match, participant, character)
				end
			end)
		else
			removeBot(participant)
			local character = Bot.spawn(participant.Name, spawnPoint(match, participant), function()
				return closestEnemy(match, participant)
			end, function()
				return match.Fighting
			end)
			participant.Character = character
			fighterOf[character] = { Match = match, Participant = participant }
			character:SetAttribute("Frozen", true)
		end
	end
end

local function waitForCharacters(match: Match, previous: { [Participant]: Model? })
	local deadline = now() + 8
	local missing = true
	while missing and now() < deadline do
		missing = false
		for _, participant in match.Participants do
			local character = participant.Character
			local ready = character
				and character ~= previous[participant]
				and character.Parent
				and CombatService.isRegistered(character)
			if ready then
				participant.Alive = true
			elseif not participant.Left then
				missing = true
			end
		end
		if missing then
			task.wait(0.05)
		end
	end
end

local function sides(match: Match): (MatchRules.Side, MatchRules.Side)
	local result = { { Alive = 0, Health = 0 }, { Alive = 0, Health = 0 } }
	for _, participant in match.Participants do
		if participant.Alive and not participant.Left and participant.Character then
			local side = result[participant.Team]
			side.Alive += 1
			side.Health += CombatService.healthOf(participant.Character)
		end
	end
	return result[1], result[2]
end

-- L'équipe restante si toute l'autre équipe a quitté le jeu.
local function forfeitWinner(match: Match): number?
	local present = { 0, 0 }
	for _, participant in match.Participants do
		if not participant.Left then
			present[participant.Team] += 1
		end
	end
	if present[1] == 0 then
		return 2
	end
	return if present[2] == 0 then 1 else nil
end

local function playRound(match: Match): number
	local previous: { [Participant]: Model? } = {}
	for _, participant in match.Participants do
		previous[participant] = participant.Character
	end
	match.Fighting = false
	spawnEveryone(match)
	waitForCharacters(match, previous)

	publish(match, "Countdown", { EndsAt = now() + settings.CountdownTime })
	task.wait(settings.CountdownTime)

	local endsAt = now() + settings.RoundTime
	match.Fighting = true
	setFrozen(match, false)
	publish(match, "Fight", { EndsAt = endsAt })

	local result: number? = nil
	while not result do
		task.wait(0.1)
		local first, second = sides(match)
		result = MatchRules.roundResult(first, second, now() >= endsAt)
	end
	match.Fighting = false
	return result :: number
end

local function finish(match: Match, winner: number)
	publish(match, "MatchEnd", { Winner = winner })
	for _, participant in match.Participants do
		if participant.Player and not participant.Left and participant.Team == winner and match.Ranked then
			StatsService.add(participant.Player, "Victoires")
		end
	end
	task.wait(settings.MatchEndTime)

	for _, participant in match.Participants do
		if participant.Character then
			fighterOf[participant.Character] = nil
		end
		removeBot(participant)
		local player = participant.Player
		if player and not participant.Left then
			matchOf[player] = nil
			MatchState:FireClient(player, { Phase = "None" })
			task.spawn(function()
				pcall(player.LoadCharacterAsync, player)
			end)
		end
	end
end

local function runMatch(match: Match)
	local rounds = 0
	local winner: number? = nil
	while not winner do
		local result = playRound(match)
		rounds += 1
		if result > 0 then
			match.Scores[result] += 1
		end
		winner = forfeitWinner(match) or MatchRules.matchResult(match.Scores, rounds)
		if not winner then
			publish(match, "RoundEnd", { Winner = result })
			task.wait(settings.RoundEndTime)
			winner = forfeitWinner(match)
		end
	end
	finish(match, winner :: number)
end

local function freePosition(): number?
	for position = 1, MAX_MATCHES do
		if not usedPositions[position] then
			return position
		end
	end
	return nil
end

-- Une map au hasard, à la bonne taille, et si possible pas deux fois la même de suite.
local function createArena(playerCount: number, position: number): Model
	local choices: { Model } = {}
	local lastChoice: Model? = nil
	for _, map in ServerStorage:WaitForChild("Arenes"):GetChildren() do
		local min: number = map:GetAttribute("JoueursMin") :: any or 0
		local max: number = map:GetAttribute("JoueursMax") :: any or math.huge
		if map:IsA("Model") and playerCount >= min and playerCount <= max then
			if map.Name == lastMap then
				lastChoice = map
			else
				table.insert(choices, map)
			end
		end
	end
	local chosen = if #choices > 0 then choices[random:NextInteger(1, #choices)] else lastChoice
	assert(chosen, `aucune map pour {playerCount} joueurs`)
	lastMap = chosen.Name
	local arena = chosen:Clone()
	arena:TranslateBy(Vector3.new(position * POSITION_SPACING, 0, 0))
	arena.Parent = Workspace
	return arena
end

-- `teams` : les joueurs de chaque équipe. Contre des bots, la deuxième est vide.
local function startMatch(teams: { { Player } }, withBot: boolean, ranked: boolean)
	local position = freePosition()
	if not position then
		return
	end
	local teamSize = #teams[1]
	local arena = createArena(teamSize * 2, position)
	usedPositions[position] = true
	local match: Match = {
		Arena = arena,
		Participants = {},
		Scores = { 0, 0 },
		Fighting = false,
		Ranked = ranked,
	}
	for team, players in teams do
		for slot, player in players do
			table.insert(
				match.Participants,
				{
					Name = player.DisplayName,
					Player = player,
					Team = team,
					Slot = slot,
					Character = nil,
					Alive = false,
					Left = false,
				} :: Participant
			)
			matchOf[player] = match
		end
	end
	if withBot then
		for slot = 1, teamSize do
			table.insert(
				match.Participants,
				{
					Name = if teamSize > 1 then `Bot {slot}` else "Bot",
					Player = nil,
					Team = 2,
					Slot = slot,
					Character = nil,
					Alive = false,
					Left = false,
				} :: Participant
			)
		end
	end

	task.spawn(function()
		-- Même si le duel plante, l'arène et les joueurs sont libérés.
		local ok, message = pcall(runMatch, match)
		if not ok then
			warn(`Duel interrompu : {message}`)
			for model, fighter in table.clone(fighterOf) do
				if fighter.Match == match then
					fighterOf[model] = nil
				end
			end
			for _, participant in match.Participants do
				removeBot(participant)
				local player = participant.Player
				if player and matchOf[player] == match then
					matchOf[player] = nil
					MatchState:FireClient(player, { Phase = "None" })
					task.spawn(function()
						pcall(player.LoadCharacterAsync, player)
					end)
				end
			end
		end
		-- Laisse aux joueurs le temps de revenir au lobby avant d'enlever le sol.
		task.wait(2)
		arena:Destroy()
		usedPositions[position] = nil
	end)
end

local function isAvailable(player: Player): boolean
	local character = player.Character
	return character ~= nil and matchOf[player] == nil and CombatService.isReady(character)
end

local function isOn(player: Player, pad: BasePart): boolean
	local character = player.Character
	if not character then
		return false
	end
	local offset = character:GetPivot().Position - pad.Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= settings.QueueRadius and math.abs(offset.Y) < 8
end

-- Les groupes en attente sur une plateforme. Il suffit que le chef y soit : tout son groupe le suit.
-- Renvoie aussi un message si quelqu'un est sur la plateforme mais ne peut pas partir.
local function groupsOn(pad: BasePart, maxSize: number): ({ { Player } }, string?)
	local groups: { { Player } } = {}
	local problem: string? = nil
	for _, player in Players:GetPlayers() do
		if not isAvailable(player) or not isOn(player, pad) then
			continue
		end
		local members = PartyService.membersOf(player)
		if members[1] ~= player then
			if not isOn(members[1], pad) then
				problem = "Le chef du groupe doit venir"
			end
		elseif #members > maxSize then
			problem = "Groupe trop grand"
		else
			local ready = true
			for _, member in members do
				ready = ready and isAvailable(member)
			end
			if ready then
				table.insert(groups, members)
			else
				problem = "Un membre du groupe est occupé"
			end
		end
	end
	return groups, problem
end

local function createLabel(pad: BasePart): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(11, 3.6)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.TextColor3 = pad.Color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	gui.Parent = pad
	return label
end

-- Les équipes prêtes à partir, ou nil. `ranked` est faux contre un bot ou entre amis du même groupe.
local function findTeams(queue: Queue, groups: { { Player } }): ({ { Player } }?, boolean)
	if queue.Bot then
		return if groups[1] then { groups[1], {} } else nil, false
	end
	local teams, groupCount = MatchRules.makeTeams(groups, queue.TeamSize)
	return teams, groupCount > 1
end

local function runQueue(queue: Queue)
	local label = createLabel(queue.Pad)
	local maxSize = if queue.Bot then queue.TeamSize else queue.TeamSize * 2
	while true do
		task.wait(0.25)
		local groups, problem = groupsOn(queue.Pad, maxSize)
		local teams, ranked = findTeams(queue, groups)
		local status: string
		if not teams then
			queue.ReadySince = nil
			local count = 0
			for _, group in groups do
				count += #group
			end
			status = problem or (if queue.Bot then "Viens ici" else `{math.min(count, maxSize)}/{maxSize}`)
		elseif not freePosition() then
			queue.ReadySince = nil
			status = "Arènes occupées"
		else
			local since = queue.ReadySince or now()
			queue.ReadySince = since
			status = "Départ !"
			if now() - since >= settings.QueueDelay then
				queue.ReadySince = nil
				startMatch(teams, queue.Bot, ranked)
			end
		end
		label.Text = `{queue.Title}\n{status}`
	end
end

local function onKnockOut(victim: Model, attacker: Model?)
	local fighter = fighterOf[victim]
	if not fighter or not fighter.Match.Fighting then
		return
	end
	fighter.Participant.Alive = false
	local killer = attacker and fighterOf[attacker]
	publish(fighter.Match, "KO", {
		Victim = fighter.Participant.Name,
		Killer = if killer then killer.Participant.Name else nil,
	})
	if fighter.Match.Ranked and killer and killer.Participant.Player and fighter.Participant.Player then
		StatsService.add(killer.Participant.Player, "KO")
	end
end

local function canHit(attacker: Model, target: Model): boolean
	local first, second = fighterOf[attacker], fighterOf[target]
	if not first and not second then
		return true -- dans le lobby, on s'entraîne librement
	elseif not first or not second or first.Match ~= second.Match then
		return false
	end
	return first.Match.Fighting
		and first.Participant.Team ~= second.Participant.Team
		and first.Participant.Alive
		and second.Participant.Alive
end

local function participantOf(player: Player): (Match?, Participant?)
	local match = matchOf[player]
	if match then
		for _, participant in match.Participants do
			if participant.Player == player then
				return match, participant
			end
		end
	end
	return nil, nil
end

function MatchService.start()
	CombatService.canHit = canHit
	CombatService.canRespawn = function(player: Player)
		return matchOf[player] == nil
	end
	CombatService.onKnockOut(onKnockOut)

	Players.PlayerRemoving:Connect(function(player: Player)
		local _, participant = participantOf(player)
		if participant then
			participant.Left = true
			participant.Alive = false
		end
		matchOf[player] = nil
	end)

	local map = Workspace:WaitForChild("Map")
	local queues: { Queue } = {
		{ Pad = map:WaitForChild("Bot") :: BasePart, Title = "CONTRE DES BOTS", TeamSize = 2, Bot = true },
		{ Pad = map:WaitForChild("Duel1v1") :: BasePart, Title = "DUEL 1V1", TeamSize = 1, Bot = false },
		{ Pad = map:WaitForChild("Duel2v2") :: BasePart, Title = "DUEL 2V2", TeamSize = 2, Bot = false },
	}
	for _, queue in queues do
		task.spawn(runQueue, queue)
	end
end

return MatchService
