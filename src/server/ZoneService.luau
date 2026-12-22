--!strict
-- La zone d'entraînement : les portails, les retours après un K.O. et qui a le droit de s'y battre.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local CombatService = require(script.Parent.CombatService)

local PORTAL_MARGIN = 4 -- un joueur très rapide ne doit pas traverser un portail entre deux vérifications

local ZoneService = {}
local training: { [Player]: boolean } = {}
local random = Random.new()

-- Changé par MatchService : un joueur en duel ne peut pas entrer.
ZoneService.canEnter = function(_player: Player): boolean
	return true
end

local zone = Workspace:WaitForChild("Entrainement")
local ground = zone:WaitForChild("Sol") :: BasePart
local lobby = Workspace:WaitForChild("Map")

local function isInside(position: Vector3, part: BasePart, margin: number): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2 + Vector3.one * margin
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

function ZoneService.contains(model: Model): boolean
	local offset = model:GetPivot().Position - ground.Position
	return math.abs(offset.X) <= ground.Size.X / 2 and math.abs(offset.Z) <= ground.Size.Z / 2
end

function ZoneService.leave(player: Player)
	training[player] = nil
end

-- Le point de départ le plus loin des autres joueurs.
local function spawnPoint(player: Player): CFrame
	local best: Vector3 = ground.Position + Vector3.new(0, 5, 0)
	local bestDistance = -1
	for _, point in CollectionService:GetTagged("DepartZone") do
		local position = (point :: BasePart).Position
		-- Un peu de hasard, sinon on réapparaît toujours au même endroit quand on est seul.
		local distance = 200 + random:NextNumber() * 60
		for other in training do
			if other ~= player and other.Character then
				distance = math.min(distance, (other.Character:GetPivot().Position - position).Magnitude)
			end
		end
		if distance > bestDistance then
			best, bestDistance = position, distance
		end
	end
	local center = Vector3.new(ground.Position.X, best.Y, ground.Position.Z)
	return CFrame.lookAt(best, center)
end

local function enter(player: Player, character: Model)
	training[player] = true
	character:PivotTo(spawnPoint(player))
	CombatService.protect(character, Config.Zone.SpawnProtection)
end

local function returnToLobby(player: Player, character: Model)
	ZoneService.leave(player)
	local spawnPart = lobby:WaitForChild("Spawn") :: BasePart
	character:PivotTo(spawnPart.CFrame + Vector3.new(random:NextNumber() * 10 - 5, 3.6, 0))
end

local function isReady(player: Player): boolean
	local character = player.Character
	return character ~= nil and CombatService.isReady(character) and ZoneService.canEnter(player)
end

-- Depuis les boutons du menu, sans passer par les portails.
function ZoneService.goToZone(player: Player)
	if isReady(player) and not training[player] then
		enter(player, player.Character :: Model)
	end
end

function ZoneService.goToLobby(player: Player)
	if isReady(player) and training[player] then
		returnToLobby(player, player.Character :: Model)
	end
end

local function update(player: Player, entrance: BasePart, exits: { BasePart })
	local character = player.Character
	if not character or not CombatService.isReady(character) then
		return
	end
	local position = character:GetPivot().Position
	if not training[player] then
		if isInside(position, entrance, PORTAL_MARGIN) and ZoneService.canEnter(player) then
			enter(player, character)
		end
		return
	end
	if not ZoneService.contains(character) then
		-- Roblox fait toujours réapparaître au lobby : après un K.O., on ramène le joueur ici.
		enter(player, character)
		return
	end
	for _, exit in exits do
		if isInside(position, exit, PORTAL_MARGIN / 2) then
			returnToLobby(player, character)
			return
		end
	end
end

function ZoneService.start()
	local entrance = lobby:WaitForChild("PortailEntrainement") :: BasePart
	local counter = lobby:WaitForChild("CompteurZone"):FindFirstChildWhichIsA("TextLabel", true) :: TextLabel
	local exits: { BasePart } = {}
	for _, part in zone:GetChildren() do
		if part.Name == "PortailLobby" and part:IsA("BasePart") then
			table.insert(exits, part)
		end
	end

	Players.PlayerRemoving:Connect(ZoneService.leave)
	task.spawn(function()
		while true do
			task.wait(0.1)
			local count = 0
			for _, player in Players:GetPlayers() do
				update(player, entrance, exits)
				count += if training[player] then 1 else 0
			end
			counter.Text = if count == 1 then "1 JOUEUR" else `{count} JOUEURS`
		end
	end)
end

return ZoneService
