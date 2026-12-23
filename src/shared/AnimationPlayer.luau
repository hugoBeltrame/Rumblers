--!strict
-- Joue les animations listées dans AnimationIds. Une animation à 0 est simplement ignorée.

local AnimationIds = require("./AnimationIds")

local AnimationPlayer = {}
AnimationPlayer.__index = AnimationPlayer

type Fields = {
	_tracks: { [string]: AnimationTrack },
	_loop: string?,
	_action: AnimationTrack?,
}

export type AnimationPlayer = typeof(setmetatable({} :: Fields, AnimationPlayer))

-- Animations jouées par-dessus les déplacements.
local HOLDS = { BlockHold = true, ChargeHold = true }
local LOOPS = {
	Idle = true,
	Walk = true,
	Run = true,
	Fall = true,
	CrouchIdle = true,
	CrouchWalk = true,
	Slide = true,
	WallRunLeft = true,
	WallRunRight = true,
	Zipline = true,
}

-- Une fois finies, elles restent sur leur dernière image : un combattant K.O. ne se relève pas tout seul.
local FROZEN_END = { KO = true }

-- Actions tenues jusqu'à la suivante.
local HELD_ACTIONS = { GroundSlam = true }

function AnimationPlayer.new(humanoid: Humanoid): AnimationPlayer
	local self = setmetatable({ _tracks = {}, _loop = nil, _action = nil } :: Fields, AnimationPlayer)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		local created = Instance.new("Animator")
		created.Parent = humanoid
		animator = created
	end

	for name, id in AnimationIds do
		if id ~= 0 then
			local animation = Instance.new("Animation")
			animation.Name = name
			animation.AnimationId = `rbxassetid://{id}`
			local track = (animator :: Animator):LoadAnimation(animation)
			track.Looped = LOOPS[name] or HOLDS[name] or HELD_ACTIONS[name] or false
			track.Priority = if LOOPS[name]
				then Enum.AnimationPriority.Movement
				elseif HOLDS[name] then Enum.AnimationPriority.Action
				else Enum.AnimationPriority.Action2
			self._tracks[name] = track
		end
	end
	return self
end

function AnimationPlayer.has(_self: AnimationPlayer, name: string): boolean
	return (AnimationIds[name] or 0) ~= 0
end

-- Joue une animation une fois. `duration` l'accélère ou la ralentit pour durer exactement ce temps.
function AnimationPlayer.play(self: AnimationPlayer, name: string, duration: number?)
	if self._action then
		self._action:Stop(0.05)
		self._action = nil
	end
	local track = self._tracks[name]
	if not track then
		return
	end
	self._action = track
	track:Play(0.05)
	if FROZEN_END[name] then
		task.delay(math.max(track.Length, 3) - 0.2, function()
			if self._action == track and track.IsPlaying then
				track:AdjustSpeed(0)
			end
		end)
	end
	if duration and track.Length > 0 then
		track:AdjustSpeed(track.Length / duration)
	end
end

-- Arrête cette action, si c'est bien elle qui est en cours.
function AnimationPlayer.stopAction(self: AnimationPlayer, name: string)
	if self._action and self._action == self._tracks[name] then
		self._action:Stop(0.1)
		self._action = nil
	end
end

-- Change l'animation de déplacement en cours.
function AnimationPlayer.setLoop(self: AnimationPlayer, name: string?)
	if self._loop == name then
		return
	end
	local old = self._loop and self._tracks[self._loop]
	if old then
		old:Stop(0.12)
	end
	self._loop = name
	local new = name and self._tracks[name]
	if new then
		new:Play(0.12)
	end
end

-- Vrai si ce déplacement est joué seul, sans coup ni garde par-dessus.
function AnimationPlayer.isOnlyLoop(self: AnimationPlayer, name: string): boolean
	if self._loop ~= name or (self._action and self._action.IsPlaying) then
		return false
	end
	for hold in HOLDS do
		local track = self._tracks[hold]
		if track and track.IsPlaying then
			return false
		end
	end
	return true
end

function AnimationPlayer.setHold(self: AnimationPlayer, name: string, playing: boolean)
	local track = self._tracks[name]
	if not track or track.IsPlaying == playing then
		return
	end
	if playing then
		track:Play(0.08)
	else
		track:Stop(0.1)
	end
end

return AnimationPlayer
