--!strict
-- Stands de duel et duels en manches. Dans le lobby, chaque stand a une plateforme par équipe.
-- Une fois le jeu publié, chaque duel se joue sur un serveur privé (voir Servers) : le même code y tourne avec startHost.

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
local Servers = require(script.Parent.Servers)
local SpectatorService = require(script.Parent.SpectatorService)
local StatsService = require(script.Parent.StatsService)
local ZoneService = require(script.Parent.ZoneService)

local LobbyRequest = ReplicatedStorage.Remotes.LobbyRequest
local MatchState = ReplicatedStorage.Remotes.MatchState
local Tableau = ReplicatedStorage.Remotes.Tableau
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
	Deaths: number,
	Damage: number,
	Choice: ("Replay" | "Lobby")?, -- sur l'écran de fin
	Reward: ProgressService.Reward?, -- pièces et expérience gagnées
	Rank: ProgressService.RankChange?, -- points ranked gagnés ou perdus, une fois comptés
}

-- Un duel à lancer. Avec `Bots`, des bots prennent les places vides des deux équipes.
export type Plan = {
	Teams: { { Player } },
	Mode: string, -- « 1V1 », « 2V2 »..., « BOTS » (le stand) ou « BOTS_2V2 » (le menu)
	Size: number, -- joueurs par équipe, bots compris
	Bots: boolean,
	Counted: boolean, -- faux contre un bot ou entre amis : ni victoire ni K.O. comptés
	Ranked: boolean, -- les points ranked bougent
	Map: string?, -- nil : une map au hasard
}

type Match = {
	Arena: Model,
	Participants: { Participant },
	Scores: { number },
	Fighting: boolean,
	Mode: string, -- « 1V1 », « 2V2 »... ou « BOTS »
	StartedAt: number,
	Over: boolean, -- l'écran de fin est affiché
	Counted: boolean,
	Ranked: boolean,
	BoardChanged: boolean, -- le tableau des scores a changé depuis le dernier envoi
	BoardAt: number,
	Points: { number }, -- la moyenne des points ranked de chaque équipe, au départ
}

type Booth = {
	Mode: string,
	Pads: { BasePart }, -- une par équipe, une seule contre des bots
	Counters: { TextLabel },
	TeamSize: number,
	Bots: boolean,
	ReadySince: number?,
}

-- Tous les stands d'un même mode. Ceux qui y attendent finissent par jouer ensemble, avec des bots s'il manque du monde.
type Queue = {
	Booths: { Booth },
	Count: number, -- joueurs qui attendent
	LeavesAt: number?, -- heure du départ
	Label: string?, -- affiché au-dessus des plateformes occupées
	Complete: boolean, -- pas besoin de bots
}

local MatchService = {}
local matchOf: { [Player]: Match } = {}
local held: { [Player]: boolean } = {} -- vote de map ou téléportation : on ne peut rien faire d'autre
local hostData: Servers.MatchData? = nil -- sur un serveur privé : le match à jouer
local hostStarted = false

-- Remplacé par RankedService : remet un joueur dans la file ranked.
MatchService.queueRanked = function(_player: Player, _mode: string) end
-- Remplacé par TutorialService : qui peut toucher qui dans un tutoriel (nil : aucun des deux n'y est).
MatchService.lessonCanHit = function(_attacker: Model, _target: Model): boolean?
	return nil
end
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

local BOARD_STEP = 0.5

-- Le tableau des scores (TAB) : la ligne de chaque combattant, à tous les joueurs du match.
local function sendBoard(match: Match)
	match.BoardChanged, match.BoardAt = false, now()
	local lines = {}
	for _, participant in match.Participants do
		table.insert(lines, {
			Id = if participant.Player then participant.Player.UserId else nil,
			Name = participant.Name,
			Team = participant.Team,
			Damage = math.round(participant.Damage),
			KnockOuts = participant.KnockOuts,
			Deaths = participant.Deaths,
			Left = participant.Left,
		})
	end
	for _, participant in match.Participants do
		if participant.Player and not participant.Left then
			Tableau:FireClient(participant.Player, lines)
		end
	end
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
				Rank = participant.Rank,
			}
			for key, value in extra or {} do
				state[key] = value
			end
			MatchState:FireClient(participant.Player, state)
		end
	end
	sendBoard(match)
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
	character:SetAttribute("Equipe", participant.Team) -- lu par EnemyBars : les alliés sont en bleu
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
			character:SetAttribute("Equipe", participant.Team)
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

-- L'équipe restante si toute l'autre équipe a quitté le jeu. Sans plus aucun vrai joueur, on arrête aussi.
local function forfeitWinner(match: Match): number?
	local present = { 0, 0 }
	local humans = 0
	for _, participant in match.Participants do
		if not participant.Left then
			present[participant.Team] += 1
			humans += if participant.Player then 1 else 0
		end
	end
	if present[1] == 0 or humans == 0 then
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
		if match.BoardChanged and now() - match.BoardAt >= BOARD_STEP then
			sendBoard(match)
		end
		local first, second = sides(match)
		result = MatchRules.roundResult(first, second, now() >= endsAt)
	end
	match.Fighting = false
	return result :: number
end

function MatchService.isFree(player: Player): boolean
	return matchOf[player] == nil and not held[player] and not Servers.isMatch
end

-- Réserve des joueurs pour un match qui se prépare, ou les libère.
function MatchService.hold(players: { Player }, on: boolean)
	for _, player in players do
		held[player] = if on and player.Parent then true else nil
	end
end

local function isAvailable(player: Player): boolean
	local character = player.Character
	return character ~= nil and MatchService.isFree(player) and CombatService.isReady(character)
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

-- « BOTS_2V2 » : un match contre des bots lancé depuis le menu, ici à 2 contre 2.
local function botsSize(mode: string): number?
	local size = tonumber(string.match(mode, "^BOTS_([1-4])V%1$"))
	return size
end

-- Lance tout de suite un match contre des bots, avec tout le groupe du joueur. Renvoie pourquoi c'est impossible.
local function launchBots(player: Player, size: number): string?
	local members = PartyService.membersOf(player)
	if members[1] ~= player then
		return "C'est au chef du groupe de lancer la partie"
	elseif #members > size then
		return `Ton groupe est trop grand pour un {size}V{size}`
	end
	for _, member in members do
		if not isAvailable(member) then
			return if member == player then "Attends un instant" else `{member.DisplayName} est occupé`
		end
	end
	if not Servers.available() and not MatchService.hasRoom() then
		return "Toutes les arènes sont occupées"
	end
	MatchService.launch({
		Teams = { table.clone(members), {} },
		Mode = `BOTS_{size}V{size}`,
		Size = size,
		Bots = true,
		Counted = false,
		Ranked = false,
	})
	return nil
end

-- Dès que le joueur est prêt au lobby, le remet au stand du même mode ou dans la file ranked.
local function replay(player: Player, mode: string, ranked: boolean)
	local deadline = now() + 10
	local bots = botsSize(mode)
	if bots and PartyService.membersOf(player)[1] ~= player then
		return -- le chef relance pour tout le groupe
	end
	while player.Parent and now() < deadline do
		if bots then
			if not launchBots(player, bots) then
				return
			end
		elseif isAvailable(player) then
			if ranked then
				MatchService.queueRanked(player, mode)
			else
				goToBooth(player, mode)
			end
			return
		end
		task.wait(0.1)
	end
end

local function returnToLobby(player: Player, replayMode: string?, ranked: boolean)
	pcall(player.LoadCharacterAsync, player)
	if replayMode then
		replay(player, replayMode, ranked)
	end
end

-- Sur un serveur privé : ramène tout le monde au lobby, ensemble.
local function sendHome(players: { Player }, choices: { [string]: string }, message: string?)
	local data = hostData
	for _, player in players do
		MatchState:FireClient(player, { Phase = "Travel", Home = true })
	end
	Servers.sendToLobby(players, {
		Kind = "Lobby",
		Parties = if data then data.Parties else {},
		Replay = choices,
		Ranked = data ~= nil and data.Ranked,
		Message = message,
	}, data and data.Vip)
end

-- Compte les points ranked d'un joueur, une seule fois : à la fin, ou dès qu'il quitte (il perd alors le match).
local function settleRank(match: Match, participant: Participant, won: boolean)
	if match.Ranked and participant.Player and not participant.Rank then
		participant.Rank = ProgressService.finishRanked(participant.Player, match.Points[3 - participant.Team], won)
	end
end

local function finish(match: Match, winner: number)
	match.Over = true
	for _, participant in match.Participants do
		if participant.Player and not participant.Left then
			local won = participant.Team == winner
			participant.Reward =
				ProgressService.finishMatch(participant.Player, won, participant.KnockOuts, match.Counted)
			if winner ~= 0 then
				settleRank(match, participant, won)
			end
		end
	end
	publish(match, "MatchEnd", {
		Winner = winner,
		Duration = now() - match.StartedAt,
		EndsAt = now() + settings.MatchEndTime,
	})
	for _, participant in match.Participants do
		if participant.Player and not participant.Left and participant.Team == winner and match.Counted then
			StatsService.add(participant.Player, "Victoires")
		end
	end
	local deadline = now() + settings.MatchEndTime
	while now() < deadline and not everyoneChose(match) do
		task.wait(0.1)
	end

	local leaving: { Player } = {}
	local choices: { [string]: string } = {}
	for _, participant in match.Participants do
		if participant.Character then
			fighterOf[participant.Character] = nil
		end
		removeBot(participant)
		local player = participant.Player
		if player and not participant.Left then
			local mode = if participant.Choice == "Replay" then match.Mode else nil
			matchOf[player] = nil
			if Servers.isMatch then
				table.insert(leaving, player)
				choices[tostring(player.UserId)] = mode :: string
			else
				MatchState:FireClient(player, { Phase = "None" })
				task.spawn(returnToLobby, player, mode, match.Ranked)
			end
		end
	end
	if Servers.isMatch then
		sendHome(leaving, choices)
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

function MatchService.hasRoom(): boolean
	return freePosition() ~= nil
end

-- Les maps à la bonne taille pour ce nombre de joueurs.
function MatchService.mapsFor(playerCount: number): { string }
	local names: { string } = {}
	for _, map in ServerStorage:WaitForChild("Arenes"):GetChildren() do
		local min: number = map:GetAttribute("JoueursMin") :: any or 0
		local max: number = map:GetAttribute("JoueursMax") :: any or math.huge
		if map:IsA("Model") and playerCount >= min and playerCount <= max then
			table.insert(names, map.Name)
		end
	end
	return names
end

-- La map demandée, sinon une au hasard et si possible pas deux fois la même de suite.
local function createArena(playerCount: number, position: number, wanted: string?): Model
	local choices = MatchService.mapsFor(playerCount)
	assert(#choices > 0, `aucune map pour {playerCount} joueurs`)
	local last = table.find(choices, lastMap or "")
	if last and #choices > 1 then
		table.remove(choices, last)
	end
	local maps = ServerStorage:WaitForChild("Arenes")
	local chosen = (wanted and maps:FindFirstChild(wanted) or maps:FindFirstChild(choices[random:NextInteger(1, #choices)])) :: Model
	lastMap = chosen.Name
	local arena = chosen:Clone()
	arena:TranslateBy(Vector3.new(position * POSITION_SPACING, 0, 0))
	arena.Parent = Workspace
	return arena
end

-- Joue un duel ici, sur ce serveur.
local function startMatch(plan: Plan)
	local teams = plan.Teams
	local everyone: { Player } = {}
	for _, players in teams do
		table.move(players, 1, #players, #everyone + 1, everyone)
	end
	MatchService.hold(everyone, false)
	local position = freePosition()
	if not position then
		for _, player in everyone do
			MatchState:FireClient(player, { Phase = "None" })
		end
		return
	end
	local arena = createArena(plan.Size * 2, position, plan.Map)
	usedPositions[position] = true
	local match: Match = {
		Arena = arena,
		Participants = {},
		Scores = { 0, 0 },
		Fighting = false,
		Mode = plan.Mode,
		StartedAt = now(),
		Over = false,
		Counted = plan.Counted,
		Ranked = plan.Ranked,
		BoardChanged = false,
		BoardAt = 0,
		Points = { 0, 0 },
	}
	for team, players in teams do
		for slot, player in players do
			match.Points[team] += ProgressService.pointsOf(player) / #players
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
					Deaths = 0,
					Damage = 0,
				} :: Participant
			)
			matchOf[player] = match
			ZoneService.leave(player)
		end
	end
	local missing = plan.Size * 2 - #everyone
	local botNumber = 0
	for team, players in if plan.Bots then teams else {} do
		if #players == 0 then
			match.Points[team] = match.Points[3 - team]
		end
		for slot = #players + 1, plan.Size do
			botNumber += 1
			table.insert(
				match.Participants,
				{
					Name = if missing > 1 then `Bot {botNumber}` else "Bot",
					Player = nil,
					Team = team,
					Slot = slot,
					Character = nil,
					Alive = false,
					Left = false,
					KnockOuts = 0,
					Deaths = 0,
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
					if Servers.isMatch then
						task.spawn(sendHome, { player }, {}, "Le match a été interrompu")
					else
						MatchState:FireClient(player, { Phase = "None" })
						task.spawn(function()
							pcall(player.LoadCharacterAsync, player)
						end)
					end
				end
			end
		end
		-- Laisse aux joueurs le temps de revenir au lobby avant d'enlever le sol.
		task.wait(2)
		arena:Destroy()
		usedPositions[position] = nil
	end)
end

-- Lance un duel sur son propre serveur privé, ou ici si ce n'est pas possible.
function MatchService.launch(plan: Plan)
	if not Servers.available() then
		startMatch(plan)
		return
	end
	local everyone: { Player } = {}
	local ids: { { number } } = { {}, {} }
	local parties: { { number } } = {}
	for team, players in plan.Teams do
		for _, player in players do
			table.insert(everyone, player)
			table.insert(ids[team], player.UserId)
			local members = PartyService.membersOf(player)
			if #members > 1 and members[1] == player then
				local party = {}
				for _, member in members do
					table.insert(party, member.UserId)
				end
				table.insert(parties, party)
			end
		end
	end
	MatchService.hold(everyone, true)
	for _, player in everyone do
		MatchState:FireClient(player, { Phase = "Travel" })
	end
	local function release(player: Player)
		MatchService.hold({ player }, false)
		MatchState:FireClient(player, { Phase = "None" })
	end
	task.spawn(function()
		local sent = Servers.sendToMatch(everyone, {
			Kind = "Match",
			Teams = ids,
			Mode = plan.Mode,
			Size = plan.Size,
			Bots = plan.Bots,
			Counted = plan.Counted,
			Ranked = plan.Ranked,
			Map = plan.Map,
			Parties = parties,
		}, release)
		if sent then
			return
		end
		-- Roblox n'a pas pu ouvrir de serveur : on joue ici, si tout le monde est encore là.
		for _, player in everyone do
			if not player.Parent then
				for _, other in everyone do
					release(other)
				end
				return
			end
		end
		startMatch(plan)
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

-- Fait partir un stand complet. Sinon, renvoie les groupes qui y attendent encore.
local function updateBooth(booth: Booth, queue: Queue): { MatchRules.Group<Player> }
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
	local full = ready and not Servers.available() and not freePosition()
	local waiting = if ready or booth.Bots then {} else groups
	for team, pad in booth.Pads do
		pad:SetAttribute("Occupe", #teams[team] > 0) -- allume la pyramide de lasers
		pad:SetAttribute("Depart", (ready and not full) or (queue.Complete and #teams[team] > 0))
	end
	for team, counter in booth.Counters do
		if ready then
			counter.Text = if full then "ARÈNES OCCUPÉES" else "DÉPART !"
		elseif problems[team] then
			counter.Text = problems[team]
		elseif queue.Label and #teams[team] > 0 then
			counter.Text = queue.Label
		else
			counter.Text = if booth.Bots then "SOLO" else `{#teams[team]}/{booth.TeamSize}`
		end
	end

	if not ready or full then
		booth.ReadySince = nil
		return waiting
	end
	local since = booth.ReadySince or now()
	booth.ReadySince = since
	if now() - since >= settings.QueueDelay then
		booth.ReadySince = nil
		-- Entre amis du même groupe ou contre des bots, rien n'est compté.
		MatchService.launch({
			Teams = teams :: { { Player } },
			Mode = booth.Mode,
			Size = #teams[1],
			Bots = booth.Bots,
			Counted = groupCount > 1,
			Ranked = false,
		})
	end
	return waiting
end

local function updateQueue(queue: Queue)
	local waiting: { MatchRules.Group<Player> } = {}
	for _, booth in queue.Booths do
		local groups = updateBooth(booth, queue)
		table.move(groups, 1, #groups, #waiting + 1, waiting)
	end
	local first = queue.Booths[1]
	local teams, groupCount = MatchRules.gather(waiting, first.TeamSize)
	local count = #teams[1] + #teams[2]
	local busy = not Servers.available() and not freePosition()
	if count == 0 or busy then
		queue.Count, queue.LeavesAt, queue.Complete = 0, nil, false
		queue.Label = if busy then "ARÈNES OCCUPÉES" else nil
		return
	end

	local time = now()
	local leavesAt = queue.LeavesAt or time + settings.BotDelay
	if queue.LeavesAt and count > queue.Count then
		leavesAt = math.max(leavesAt, time + settings.BotDelayMore)
	end
	local complete = count == first.TeamSize * 2
	if complete then
		leavesAt = math.min(leavesAt, time + settings.QueueDelay)
	end
	queue.Count, queue.LeavesAt, queue.Complete = count, leavesAt, complete
	local left = math.max(1, math.ceil(leavesAt - time))
	queue.Label = if complete then "DÉPART !" else string.format("BOTS DANS %d:%02d", left // 60, left % 60)
	if time < leavesAt then
		return
	end
	queue.Count, queue.LeavesAt, queue.Label, queue.Complete = 0, nil, nil, false
	MatchService.launch({
		Teams = teams :: { { Player } },
		Mode = first.Mode,
		Size = first.TeamSize,
		Bots = not complete,
		Counted = complete and groupCount > 1,
		Ranked = false,
	})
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
	fighter.Participant.Deaths += 1
	fighter.Match.BoardChanged = true
	local killer = attacker and fighterOf[attacker]
	if killer then
		killer.Participant.KnockOuts += 1
		if killer.Participant.Player then
			ProgressService.count(killer.Participant.Player, "KO", 1)
		end
	end
	if fighter.Match.Counted and killer and killer.Participant.Player and fighter.Participant.Player then
		StatsService.add(killer.Participant.Player, "KO")
	end
end

local function canHit(attacker: Model, target: Model): boolean
	local lesson = MatchService.lessonCanHit(attacker, target)
	if lesson ~= nil then
		return lesson
	end
	local first, second = fighterOf[attacker], fighterOf[target]
	if not first and not second then
		-- Hors d'un duel, on ne se bat que dans la zone d'entraînement, et jamais contre quelqu'un qui vote.
		for _, model in { attacker, target } do
			local player = Players:GetPlayerFromCharacter(model)
			if player and held[player] then
				return false
			end
		end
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
		fighter.Match.BoardChanged = true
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
		local bots = botsSize(mode)
		local problem = if bots then launchBots(player, bots) else nil
		if problem then
			ReplicatedStorage.Remotes.RankedState:FireClient(player, { Kind = "None", Message = problem })
		elseif not bots then
			goToBooth(player, mode)
		end
	elseif action == "Training" then
		ZoneService.goToZone(player)
	elseif action == "Lobby" then
		ZoneService.goToLobby(player)
	end
end

-- Quitter un match ranked en cours, c'est le perdre.
local function settleLeaver(player: Player)
	local match, participant = participantOf(player)
	if match and participant and not match.Over then
		settleRank(match, participant, false)
	end
end

-- Ce qui sert autant au lobby que sur un serveur privé
local function connect()
	CombatService.canHit = canHit
	CombatService.canRespawn = function(player)
		return matchOf[player] == nil and not Servers.isMatch
	end
	ZoneService.canEnter = MatchService.isFree
	ProgressService.beforeLeave = settleLeaver
	CombatService.onKnockOut(onKnockOut)
	CombatService.onDamage(onDamage)
	LobbyRequest.OnServerEvent:Connect(onLobbyRequest)
	SpectatorService.start()

	Players.PlayerRemoving:Connect(function(player: Player)
		settleLeaver(player)
		local _, participant = participantOf(player)
		if participant then
			participant.Left = true
			participant.Alive = false
		end
		matchOf[player] = nil
		held[player] = nil
	end)
end

-- Un joueur qui revient d'un serveur privé retrouve son groupe, et rejoue s'il l'a demandé.
local function onReturn(player: Player)
	local data: Servers.LobbyData? = Servers.dataOf(player)
	if not data or data.Kind ~= "Lobby" then
		return
	end
	for _, ids in if typeof(data.Parties) == "table" then data.Parties else {} do
		if table.find(ids, player.UserId) then
			PartyService.expect(player, ids)
		end
	end
	if typeof(data.Message) == "string" then
		ReplicatedStorage.Remotes.RankedState:FireClient(player, { Kind = "None", Message = data.Message })
	end
	local mode = if typeof(data.Replay) == "table" then data.Replay[tostring(player.UserId)] else nil
	if typeof(mode) == "string" then
		player.CharacterAdded:Wait()
		PartyService.waitForParty(player, 8)
		replay(player, mode, data.Ranked == true)
	end
end

-- Attend les joueurs du match sur un serveur privé. Renvoie ceux qui sont arrivés, par équipe.
local function gather(data: Servers.MatchData): { { Player } }
	local expected = 0
	for _, ids in data.Teams do
		expected += #ids
	end
	local deadline = now() + settings.ArrivalTime
	while true do
		local teams: { { Player } } = { {}, {} }
		local ready = 0
		for team, ids in data.Teams do
			for _, id in ids do
				local player = Players:GetPlayerByUserId(id)
				-- Présent, mais aussi prêt à jouer : jeu chargé, et ses points connus
				if
					player
					and player.Presence == Enum.PlayerPresence.Connected
					and ProgressService.isLoaded(player)
				then
					ready += 1
					table.insert(teams[team], player)
				end
			end
		end
		if ready == expected or now() >= deadline then
			return teams
		end
		for _, player in Players:GetPlayers() do
			MatchState:FireClient(player, { Phase = "Waiting", Ready = ready, Expected = expected })
		end
		task.wait(0.5)
	end
end

-- Sur un serveur privé : un seul match, puis tout le monde rentre et le serveur se ferme.
function MatchService.startHost()
	connect()
	local function onArrival(player: Player)
		local data = Servers.dataOf(player)
		if not hostData and data and data.Kind == "Match" then
			hostData = data
		elseif hostData and matchOf[player] == nil and hostStarted then
			sendHome({ player }, {}, "Ton match est déjà fini") -- arrivé trop tard
		end
	end
	Players.PlayerAdded:Connect(onArrival)
	for _, player in Players:GetPlayers() do
		task.spawn(onArrival, player)
	end
	task.spawn(function()
		while not hostData do
			task.wait(0.1)
		end
		local data = hostData :: Servers.MatchData
		local teams = gather(data)
		hostStarted = true
		local complete = #teams[1] == #data.Teams[1] and #teams[2] == #data.Teams[2]
		local playable = #teams[1] + #teams[2] > 0
		if not playable or (data.Ranked and not complete) then
			sendHome(Players:GetPlayers(), {}, "Un joueur n'est pas arrivé : le match est annulé, aucun point perdu")
			return
		end
		startMatch({
			Teams = teams,
			Mode = data.Mode,
			Size = data.Size,
			Bots = data.Bots or not complete, -- un bot remplace celui qui n'est pas arrivé
			Counted = data.Counted and complete,
			Ranked = data.Ranked,
			Map = data.Map,
		})
	end)
end

function MatchService.start()
	connect()
	Players.PlayerAdded:Connect(onReturn)
	for _, player in Players:GetPlayers() do
		task.spawn(onReturn, player)
	end

	booths = findBooths()
	local queues: { [string]: Queue } = {}
	for _, booth in booths do
		local queue: Queue = queues[booth.Mode]
			or { Booths = {}, Count = 0, LeavesAt = nil, Label = nil, Complete = false }
		queues[booth.Mode] = queue
		table.insert(queue.Booths, booth)
	end
	for _, queue in queues do
		task.spawn(function()
			while true do
				task.wait(0.25)
				updateQueue(queue)
			end
		end)
	end
end

return MatchService
