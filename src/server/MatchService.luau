--!strict
-- Stands de duel et duels en manches. Dans le lobby, chaque stand a une plateforme par équipe.

local CollectionService = game:GetService("CollectionService")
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
local ProgressService = require(script.Parent.ProgressService)
local StatsService = require(script.Parent.StatsService)
local ZoneService = require(script.Parent.ZoneService)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest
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
	KnockOuts: number,
	Damage: number,
	Choice: ("Replay" | "Lobby")?, -- sur l'écran de fin
	Reward: ProgressService.Reward?, -- pièces et expérience gagnées
}

type Match = {
	Arena: Model,
	Participants: { Participant },
	Scores: { number },
	Fighting: boolean,
	Mode: string, -- « 1V1 », « 2V2 »... ou « BOTS »
	StartedAt: number,
	Over: boolean, -- l'écran de fin est affiché
	Ranked: boolean, -- faux contre un bot ou entre amis : rien n'est compté
}

type Booth = {
	Mode: string,
	Pads: { BasePart }, -- une par équipe, une seule contre des bots
	Counters: { TextLabel },
	TeamSize: number,
	Bots: boolean,
	ReadySince: number?,
}

local MatchService = {}
local matchOf: { [Player]: Match } = {}
local fighterOf: { [Model]: { Match: Match, Participant: Participant } } = {}

-- Chaque duel joue sur sa propre copie de map, loin du lobby et des autres duels.
local MAX_MATCHES = 8
local POSITION_SPACING = 600
local usedPositions: { [number]: boolean } = {}
local lastMap: string? = nil
local random = Random.new()
local booths: { Booth } = {}
-- Les bots montrent les gants qu'on peut gagner.
local BOT_GLOVES = { "laiton_acier", "tactique_tigre", "punk_toxique", "cyber_rose", "boxe_rouge" }

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Le nom affiché à côté du score : celui du joueur s'il est seul dans son équipe.
local function sideName(match: Match, team: number, mine: boolean): string
	local name = ""
	local count = 0
	for _, participant in match.Participants do
		if participant.Team == team then
			name = participant.Name
			count += 1
		end
	end
	if count == 1 then
		return name
	end
	return if mine then "Ton équipe" else "Adversaires"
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
				YourName = sideName(match, team, true),
				TheirName = sideName(match, 3 - team, false),
				KnockOuts = participant.KnockOuts,
				Damage = math.round(participant.Damage),
				Reward = participant.Reward,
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
	local teamSize = 0
	for _, ally in match.Participants do
		teamSize += if ally.Team == participant.Team then 1 else 0
	end
	local side = (participant.Slot - (teamSize + 1) / 2) * 6
	return CFrame.lookAt(mine.Position, other.Position) * CFrame.new(side, 0, 0)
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
			character:SetAttribute("Gants", BOT_GLOVES[random:NextInteger(1, #BOT_GLOVES)])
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

-- La meilleure plateforme pour ce mode : avec son groupe, sinon face à quelqu'un qui attend déjà.
local function bestPad(player: Player, mode: string): BasePart?
	local group = PartyService.membersOf(player)
	local best: BasePart? = nil
	local bestScore = -math.huge
	for _, booth in booths do
		if booth.Mode ~= mode then
			continue
		end
		for team, pad in booth.Pads do
			local score = 0
			local allies = 0
			for _, other in Players:GetPlayers() do
				if other == player or not isAvailable(other) then
					continue
				elseif isOn(other, pad) then
					allies += 1
					score += if table.find(group, other) then 100 else 1
				elseif booth.Pads[3 - team] and isOn(other, booth.Pads[3 - team]) then
					score += 10
				end
			end
			if allies >= booth.TeamSize then
				score -= 1000 -- équipe déjà complète
			end
			if score > bestScore then
				best, bestScore = pad, score
			end
		end
	end
	return best
end

-- Emmène un joueur à un stand du lobby. Le duel part ensuite comme s'il y était allé à pied.
local function goToBooth(player: Player, mode: string)
	local character = player.Character
	local pad = bestPad(player, mode)
	if not character or not pad or not isAvailable(player) then
		return
	end
	ZoneService.leave(player)
	local offset = Vector3.new(random:NextNumber() * 4 - 2, 3.6, random:NextNumber() * 4 - 2)
	character:PivotTo(character:GetPivot().Rotation + pad.Position + offset)
end

local function everyoneChose(match: Match): boolean
	for _, participant in match.Participants do
		if participant.Player and not participant.Left and not participant.Choice then
			return false
		end
	end
	return true
end

local function returnToLobby(player: Player, replayMode: string?)
	pcall(player.LoadCharacterAsync, player)
	local deadline = now() + 5
	while replayMode and now() < deadline do
		if isAvailable(player) then
			goToBooth(player, replayMode)
			return
		end
		task.wait(0.1)
	end
end

local function finish(match: Match, winner: number)
	match.Over = true
	for _, participant in match.Participants do
		if participant.Player and not participant.Left then
			local won = participant.Team == winner
			participant.Reward =
				ProgressService.finishMatch(participant.Player, won, participant.KnockOuts, match.Ranked)
		end
	end
	publish(match, "MatchEnd", {
		Winner = winner,
		Duration = now() - match.StartedAt,
		EndsAt = now() + settings.MatchEndTime,
	})
	for _, participant in match.Participants do
		if participant.Player and not participant.Left and participant.Team == winner and match.Ranked then
			StatsService.add(participant.Player, "Victoires")
		end
	end
	local deadline = now() + settings.MatchEndTime
	while now() < deadline and not everyoneChose(match) do
		task.wait(0.1)
	end

	for _, participant in match.Participants do
		if participant.Character then
			fighterOf[participant.Character] = nil
		end
		removeBot(participant)
		local player = participant.Player
		if player and not participant.Left then
			matchOf[player] = nil
			MatchState:FireClient(player, { Phase = "None" })
			task.spawn(returnToLobby, player, if participant.Choice == "Replay" then match.Mode else nil)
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
			for _, participant in match.Participants do
				if participant.Player and participant.Team == result and not participant.Left then
					ProgressService.count(participant.Player, "Manches", 1)
				end
			end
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
local function startMatch(teams: { { Player } }, mode: string, withBot: boolean, ranked: boolean)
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
		Mode = mode,
		StartedAt = now(),
		Over = false,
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
					KnockOuts = 0,
					Damage = 0,
				} :: Participant
			)
			matchOf[player] = match
			ZoneService.leave(player)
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
					KnockOuts = 0,
					Damage = 0,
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

-- Le numéro de la plateforme du stand sur laquelle se tient un joueur.
local function platformOf(player: Player, booth: Booth): number?
	for team, pad in booth.Pads do
		if isOn(player, pad) then
			return team
		end
	end
	return nil
end

-- Les groupes en attente à un stand. Il suffit que le chef y soit : tout son groupe le suit.
-- Renvoie aussi, par plateforme, pourquoi quelqu'un qui s'y tient ne peut pas partir.
local function groupsAt(booth: Booth): ({ MatchRules.Group<Player> }, { [number]: string })
	local groups: { MatchRules.Group<Player> } = {}
	local problems: { [number]: string } = {}
	for _, player in Players:GetPlayers() do
		local team = platformOf(player, booth)
		if not team or not isAvailable(player) then
			continue
		end
		local members = PartyService.membersOf(player)
		if members[1] ~= player then
			if not platformOf(members[1], booth) then
				problems[team] = "LE CHEF DOIT VENIR"
			end
			continue
		end
		local places: { [Player]: number } = {}
		local ready = true
		for _, member in members do
			ready = ready and isAvailable(member)
			local place = platformOf(member, booth)
			if place then
				places[member] = place
			end
		end
		if ready then
			table.insert(groups, { Members = members, Places = places })
		else
			problems[team] = "UN MEMBRE EST OCCUPÉ"
		end
	end
	return groups, problems
end

local function updateBooth(booth: Booth)
	local groups, problems = groupsAt(booth)
	if booth.Bots then
		-- Un seul groupe à la fois, contre autant de bots.
		groups = { groups[1] }
	end
	local teams, groupCount, tooBig = MatchRules.fillTeams(groups, booth.TeamSize)
	for team in tooBig do
		problems[team] = "GROUPE TROP GRAND"
	end

	local ready = if booth.Bots
		then #teams[1] > 0
		else #teams[1] == booth.TeamSize and #teams[2] == booth.TeamSize
	local full = ready and not freePosition()
	for team, pad in booth.Pads do
		pad:SetAttribute("Occupe", #teams[team] > 0) -- allume la pyramide de lasers
		pad:SetAttribute("Depart", ready and not full)
	end
	for team, counter in booth.Counters do
		if ready then
			counter.Text = if full then "ARÈNES OCCUPÉES" else "DÉPART !"
		elseif problems[team] then
			counter.Text = problems[team]
		else
			counter.Text = if booth.Bots then "SOLO" else `{#teams[team]}/{booth.TeamSize}`
		end
	end

	if not ready or full then
		booth.ReadySince = nil
		return
	end
	local since = booth.ReadySince or now()
	booth.ReadySince = since
	if now() - since >= settings.QueueDelay then
		booth.ReadySince = nil
		-- Entre amis du même groupe ou contre des bots, rien n'est compté.
		startMatch(teams :: { { Player } }, booth.Mode, booth.Bots, groupCount > 1)
	end
end

local function findBooths(): { Booth }
	local map = Workspace:WaitForChild("Map")
	local byKey: { [string]: Booth } = {}
	for _, pad in CollectionService:GetTagged("PlateformeDuel") do
		local key = pad:GetAttribute("Stand") :: string
		local team = pad:GetAttribute("Equipe") :: number
		local booth: Booth = byKey[key]
			or {
				Mode = string.match(key, "^%w+") :: string, -- « 1V1_A » et « 1V1_B » : le même mode
				Pads = {},
				Counters = {},
				TeamSize = pad:GetAttribute("Taille") :: number,
				Bots = pad:GetAttribute("Bots") :: boolean,
				ReadySince = nil,
			}
		byKey[key] = booth
		booth.Pads[team] = pad :: BasePart
		local counter = map:WaitForChild("Decor"):WaitForChild(`Compteur_{key}_{team}`)
		booth.Counters[team] = counter:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel
	end
	local list: { Booth } = {}
	for _, booth in byKey do
		table.insert(list, booth)
	end
	return list
end

local function onKnockOut(victim: Model, attacker: Model?)
	local fighter = fighterOf[victim]
	if not fighter or not fighter.Match.Fighting then
		return
	end
	fighter.Participant.Alive = false
	local killer = attacker and fighterOf[attacker]
	if killer then
		killer.Participant.KnockOuts += 1
		if killer.Participant.Player then
			ProgressService.count(killer.Participant.Player, "KO", 1)
		end
	end
	if fighter.Match.Ranked and killer and killer.Participant.Player and fighter.Participant.Player then
		StatsService.add(killer.Participant.Player, "KO")
	end
end

local function canHit(attacker: Model, target: Model): boolean
	local first, second = fighterOf[attacker], fighterOf[target]
	if not first and not second then
		-- Hors d'un duel, on ne se bat que dans la zone d'entraînement.
		return ZoneService.contains(attacker) and ZoneService.contains(target)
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

local function onDamage(attacker: Model, amount: number, attackId: string)
	local fighter = fighterOf[attacker]
	if fighter then
		fighter.Participant.Damage += amount
		if fighter.Participant.Player then
			ProgressService.count(fighter.Participant.Player, "Degats", amount)
			ProgressService.count(fighter.Participant.Player, attackId, 1) -- « FrontKick », « GroundSlam »...
		end
	end
end

-- Les boutons de l'interface : aller à un stand, à l'entraînement, au lobby, ou rejouer.
local function onLobbyRequest(player: Player, action: unknown, mode: unknown)
	local match, participant = participantOf(player)
	if match and participant then
		if match.Over and (action == "Replay" or action == "Lobby") then
			participant.Choice = action :: any
		end
	elseif action == "Duel" and typeof(mode) == "string" then
		goToBooth(player, mode)
	elseif action == "Training" then
		ZoneService.goToZone(player)
	elseif action == "Lobby" then
		ZoneService.goToLobby(player)
	end
end

function MatchService.start()
	CombatService.canHit = canHit
	local function isFree(player: Player): boolean
		return matchOf[player] == nil
	end
	CombatService.canRespawn = isFree
	ZoneService.canEnter = isFree
	CombatService.onKnockOut(onKnockOut)
	CombatService.onDamage(onDamage)
	LobbyRequest.OnServerEvent:Connect(onLobbyRequest)

	Players.PlayerRemoving:Connect(function(player: Player)
		local _, participant = participantOf(player)
		if participant then
			participant.Left = true
			participant.Alive = false
		end
		matchOf[player] = nil
	end)

	booths = findBooths()
	for _, booth in booths do
		task.spawn(function()
			while true do
				task.wait(0.25)
				updateBooth(booth)
			end
		end)
	end
end

return MatchService
