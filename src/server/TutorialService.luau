--!strict
-- Le tutoriel : chaque nouveau joueur a sa propre petite map et apprend les coups un par un, puis revient au lobby.
-- On ne peut pas y perdre : la vie ne descend jamais à zéro, et sortir de la map ramène au dernier point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Lessons = require(Shared.Lessons)

local Bot = require(script.Parent.Bot)
local CombatService = require(script.Parent.CombatService)
local MatchService = require(script.Parent.MatchService)
local NpcFactory = require(script.Parent.NpcFactory)
local ProgressService = require(script.Parent.ProgressService)
local Servers = require(script.Parent.Servers)
local ZoneService = require(script.Parent.ZoneService)

local TutorialEvent = ReplicatedStorage.Remotes.Tutorial
local settings = Config.Tutorial

local SPACING = 200
local FAR = Vector3.new(0, 0, -3000) -- loin du lobby et des arènes
local START = "Depart"
local PAD_PARTS = { JumpPad = true, AnneauPad = true, FlechePad = true, LueurPad = true }

type Session = {
	Player: Player,
	Map: Model,
	Slot: number,
	Index: number,
	Hits: number,
	Busy: boolean, -- entre deux étapes
	Over: boolean,
	Checkpoint: string,
	Pad: { [Instance]: Instance }?, -- caché jusqu'à son étape, pour que personne ne saute les étapes d'avant
	Character: Model?, -- déjà placé sur la map
	Dummy: Model?,
	DummyPoint: string?,
	AttackAt: number,
}

local TutorialService = {}
local sessions: { [Player]: Session } = {}
local slots: { [number]: boolean } = {}
-- Ceux dont l'écran du tutoriel est prêt. On n'attend pas la fin du chargement des images et des sons.
local ready: { [Player]: boolean } = {}

local function pointOf(session: Session, name: string): BasePart
	return session.Map:FindFirstChild(name) :: BasePart
end

local function lessonOf(session: Session): Lessons.Lesson?
	return if session.Busy or session.Over then nil else Lessons[session.Index]
end

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function removeDummy(session: Session)
	if session.Dummy then
		session.Dummy:Destroy()
		session.Dummy = nil
		session.DummyPoint = nil
	end
end

local function toCheckpoint(session: Session, character: Model)
	local point = pointOf(session, session.Checkpoint)
	character:PivotTo(CFrame.lookAlong(point.Position, Vector3.zAxis))
	TutorialEvent:FireClient(session.Player, { Kind = "Place", Look = Vector3.zAxis })
end

-- Le mannequin, tourné vers le joueur qui arrive. Le même sert à toutes les étapes.
local function placeDummy(session: Session, name: string)
	local point = pointOf(session, name)
	local cframe = CFrame.lookAlong(point.Position, -Vector3.zAxis)
	local dummy = session.Dummy
	if not dummy or not dummy.Parent then
		dummy = NpcFactory.create("Mannequin", cframe)
		CombatService.register(dummy, nil, function() end)
		dummy:SetAttribute("VieMin", settings.DummyMinHealth)
		if session.Over then
			dummy:Destroy()
			return
		end
		session.Dummy = dummy
	elseif session.DummyPoint ~= name then
		dummy:PivotTo(cframe)
	end
	session.DummyPoint = name
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
	end
end

local function spawnBot(session: Session, name: string)
	removeDummy(session)
	local cframe = CFrame.lookAlong(pointOf(session, name).Position, -Vector3.zAxis)
	local bot = Bot.spawn("Bot", cframe, function()
		return session.Player.Character
	end, function()
		return lessonOf(session) ~= nil
	end)
	local humanoid = bot:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = settings.BotHealth
		humanoid.Health = settings.BotHealth
	end
	if session.Over then
		bot:Destroy()
		return
	end
	session.Dummy = bot
	session.DummyPoint = name
end

-- Fin du tutoriel : le joueur réapparaît au lobby, puis sa map est enlevée.
local function finish(session: Session, completed: boolean)
	if session.Over then
		return
	end
	session.Over = true
	local player = session.Player
	if player.Parent then
		local coins = ProgressService.finishTutorial(player, completed)
		TutorialEvent:FireClient(player, { Kind = "End", Completed = completed, Coins = coins })
		task.wait(if completed then settings.EndTime else 0.35)
	end
	if player.Parent then
		pcall(player.LoadCharacterAsync, player)
		MatchService.hold({ player }, false)
		TutorialEvent:FireClient(player, { Kind = "None" })
	end
	removeDummy(session)
	session.Map:Destroy()
	slots[session.Slot] = nil
	if sessions[player] == session then
		sessions[player] = nil
	end
end

local function show(session: Session)
	local lesson = Lessons[session.Index]
	session.Hits = 0
	if lesson.Id == "Pad" and session.Pad then
		for part, parent in session.Pad do
			part.Parent = parent
		end
		session.Pad = nil
	end
	if lesson.Dummy then
		placeDummy(session, lesson.Point)
	elseif lesson.Fight then
		spawnBot(session, lesson.Point)
	end
	session.AttackAt = os.clock() + 1.2
	session.Busy = false
	if not session.Over then
		TutorialEvent:FireClient(session.Player, {
			Kind = "Lesson",
			Index = session.Index,
			Target = if lesson.Dummy or lesson.Fight then session.Dummy else pointOf(session, lesson.Point),
		})
	end
end

local function advance(session: Session, praise: boolean)
	local lesson = lessonOf(session)
	if not lesson then
		return
	end
	session.Busy = true
	if lesson.Reach or lesson.Move then
		session.Checkpoint = lesson.Point
	end
	if session.Index == #Lessons then
		task.spawn(finish, session, true)
		return
	end
	if praise then
		TutorialEvent:FireClient(session.Player, { Kind = "Done" })
	end
	task.delay(if praise then settings.PraiseTime else 0, function()
		if not session.Over then
			session.Index += 1
			show(session)
		end
	end)
end

local function countHit(session: Session)
	local lesson = lessonOf(session)
	if not lesson then
		return
	end
	session.Hits += 1
	if session.Hits >= (lesson.Count or 1) then
		advance(session, true)
	else
		TutorialEvent:FireClient(session.Player, { Kind = "Hit", Hits = session.Hits })
	end
end

-- Le mannequin regarde le joueur, revient à sa place en marchant, et frappe pendant l'étape du blocage.
local function updateDummy(session: Session, lesson: Lessons.Lesson, root: BasePart, blocking: boolean)
	local dummy = session.Dummy
	local dummyRoot = rootOf(dummy)
	if not dummy or not dummyRoot or not dummy:IsDescendantOf(Workspace) then
		session.Dummy = nil
		placeDummy(session, lesson.Point)
		return
	end
	local home = pointOf(session, lesson.Point).Position
	local offset = root.Position - dummyRoot.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	if not humanoid or not CombatService.isReady(dummy) then
		return
	elseif (dummyRoot.Position - home).Magnitude > 3 then
		humanoid:MoveTo(home)
	elseif flat.Magnitude > 0.5 then
		dummyRoot.CFrame = CFrame.lookAlong(dummyRoot.Position, flat)
	end
	-- Il frappe dès que la garde est levée : le blocage réussit du premier coup.
	if lesson.Block and flat.Magnitude < 7 and (blocking or os.clock() >= session.AttackAt) then
		session.AttackAt = os.clock() + 1.6
		CombatService.npcAttack(dummy, "Punch1")
	end
end

local function update(session: Session)
	local character = session.Player.Character
	local root = rootOf(character)
	if not character or not root or not CombatService.isRegistered(character) then
		return
	end
	if session.Character ~= character then
		-- Première arrivée, ou personnage réapparu : on le remet sur la map.
		session.Character = character
		character:SetAttribute("VieMin", settings.PlayerMinHealth)
		toCheckpoint(session, character)
		return
	end
	local ground = pointOf(session, "Sol")
	local offset = root.Position - ground.Position
	if offset.Y < -8 or math.abs(offset.X) > ground.Size.X / 2 + 8 or math.abs(offset.Z) > ground.Size.Z / 2 + 8 then
		toCheckpoint(session, character)
		return
	end
	local lesson = lessonOf(session)
	if not lesson then
		return
	end
	-- Déjà dans l'arène du bout, d'où on ne remonte pas : les étapes du couloir sont passées.
	local beyond = root.Position.Z > pointOf(session, "Pad").Position.Z + 8
	if lesson.Reach then
		local point = pointOf(session, lesson.Point).Position
		if beyond or (root.Position.Z > point.Z - 4 and root.Position.Y > point.Y - 3) then
			advance(session, true)
		end
	elseif lesson.Move and beyond then
		advance(session, false)
	elseif lesson.Dummy then
		updateDummy(session, lesson, root, character:GetAttribute("Blocking") == true)
	end
end

local function start(player: Player)
	if sessions[player] or not MatchService.isFree(player) then
		return
	end
	local slot = 1
	while slots[slot] do
		slot += 1
	end
	slots[slot] = true
	MatchService.hold({ player }, true)
	ZoneService.leave(player)
	local map = (ServerStorage:WaitForChild("Tutoriel") :: Model):Clone()
	local pad: { [Instance]: Instance } = {}
	for _, part in map:GetDescendants() do
		if PAD_PARTS[part.Name] then
			pad[part] = part.Parent :: Instance
		end
	end
	local session: Session = {
		Player = player,
		Map = map,
		Slot = slot,
		Index = 1,
		Hits = 0,
		Busy = true,
		Over = false,
		Checkpoint = START,
		Pad = pad,
		Character = nil,
		Dummy = nil,
		DummyPoint = nil,
		AttackAt = 0,
	}
	sessions[player] = session
	TutorialEvent:FireClient(player, { Kind = "Start" })
	map:TranslateBy(FAR + Vector3.new(slot * SPACING, 0, 0))
	for part, _ in pad do
		part.Parent = nil
	end
	map.Parent = Workspace
	task.wait(0.35) -- l'écran devient noir avant le voyage
	task.spawn(function()
		while not session.Over and player.Parent do
			local ok, message = pcall(update, session)
			if not ok then
				warn(`Tutoriel : {message}`)
				finish(session, false) -- jamais bloqué : au pire, retour au lobby
			end
			task.wait(0.1)
		end
		if not session.Over then
			finish(session, false)
		end
	end)
	task.wait(0.5)
	if not session.Over then
		show(session)
	end
end

-- Un joueur qui revient d'un match, ou qui l'a déjà fait, n'y passe pas.
local function onPlayer(player: Player)
	if not settings.Enabled or (RunService:IsStudio() and not settings.InStudio) or Servers.dataOf(player) then
		return
	end
	local deadline = os.clock() + 60
	while player.Parent and os.clock() < deadline do
		local character = player.Character
		if
			ready[player]
			and ProgressService.isLoaded(player)
			and character
			and CombatService.isReady(character)
		then
			if ProgressService.needsTutorial(player) then
				start(player)
			end
			return
		end
		task.wait(0.1)
	end
end

local function onRequest(player: Player, action: unknown, value: unknown)
	local session = sessions[player]
	if action == "Ready" then
		ready[player] = true
		return
	elseif action == "Start" then
		local character = player.Character
		if not session and character and CombatService.isReady(character) then
			start(player)
		end
		return
	elseif not session then
		return
	end
	local lesson = lessonOf(session)
	if action == "Quit" then
		finish(session, false)
	elseif not lesson then
		return
	elseif action == "Move" and lesson.Move ~= nil and value == lesson.Move then
		advance(session, true)
	elseif action == "Next" then
		local character = player.Character
		advance(session, false)
		if lesson.Reach and character then
			toCheckpoint(session, character)
		end
	end
end

-- Dans le tutoriel, on ne se bat qu'avec son mannequin. nil : ce combattant n'est pas dans un tutoriel.
local function canHit(attacker: Model, target: Model): boolean?
	for _, session in sessions do
		local mine = session.Character
		if attacker == mine or target == mine then
			return not session.Over and (attacker == session.Dummy or target == session.Dummy)
		end
	end
	return nil
end

function TutorialService.start()
	MatchService.lessonCanHit = canHit
	CombatService.onDamage(function(attacker: Model, _amount: number, attackId: string)
		for _, session in sessions do
			local lesson = lessonOf(session)
			if attacker == session.Character and lesson and lesson.Attack then
				if string.find(attackId, `^{lesson.Attack}`) then
					countHit(session)
				end
			end
		end
	end)
	CombatService.onBlock(function(blocker: Model)
		for _, session in sessions do
			local lesson = lessonOf(session)
			if blocker == session.Character and lesson and lesson.Block then
				countHit(session)
			end
		end
	end)
	CombatService.onKnockOut(function(victim: Model)
		for _, session in sessions do
			local lesson = lessonOf(session)
			if victim == session.Dummy and lesson and lesson.Fight then
				advance(session, true)
			end
		end
	end)
	TutorialEvent.OnServerEvent:Connect(onRequest)
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return TutorialService
