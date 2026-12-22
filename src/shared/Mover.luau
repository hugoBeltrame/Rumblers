--!strict
-- Pousse un personnage pendant un court moment (glissade, recul, esquive, wall run...).
-- Un seul mouvement à la fois par personnage : le nouveau remplace l'ancien.
-- À appeler là où la physique du personnage est calculée : le client pour un joueur, le serveur pour un mannequin.

local RunService = game:GetService("RunService")

local CombatRules = require("./CombatRules")

local FORCE = 200000

export type Options = {
	Duration: number,
	Vertical: boolean?, -- true : contrôle aussi la hauteur (wall run)
	Velocity: (elapsed: number) -> Vector3?, -- nil arrête le mouvement
	OnEnd: (() -> ())?,
}

local Mover = {}
local active: { [BasePart]: () -> () } = {}

function Mover.stop(root: BasePart)
	local stopActive = active[root]
	if stopActive then
		stopActive()
	end
end

-- Faux si le mouvement s'est arrêté avant même de commencer.
function Mover.isActive(root: BasePart): boolean
	return active[root] ~= nil
end

function Mover.start(root: BasePart, options: Options)
	Mover.stop(root)

	local firstVelocity = options.Velocity(0)
	if not firstVelocity then
		return
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "MoverAttachment"
	attachment.Parent = root

	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.ForceLimitsEnabled = true
	mover.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	mover.MaxAxesForce = Vector3.new(FORCE, if options.Vertical then FORCE else 0, FORCE)
	mover.VectorVelocity = firstVelocity
	mover.Parent = root

	local elapsed = 0
	local connection: RBXScriptConnection
	local function stop()
		active[root] = nil
		connection:Disconnect()
		mover:Destroy()
		attachment:Destroy()
		if options.OnEnd then
			options.OnEnd()
		end
	end

	connection = RunService.PreSimulation:Connect(function(dt)
		elapsed += dt
		local velocity = if elapsed < options.Duration and root.Parent then options.Velocity(elapsed) else nil
		-- Velocity peut elle-même avoir lancé un autre mouvement.
		if active[root] ~= stop then
			return
		end
		if velocity then
			mover.VectorVelocity = velocity
		else
			stop()
		end
	end)
	active[root] = stop
end

-- Recul qui part vite et freine.
function Mover.knockback(root: BasePart, direction: Vector3, distance: number, duration: number)
	Mover.start(root, {
		Duration = duration,
		Velocity = function(elapsed)
			return direction * CombatRules.knockbackSpeed(distance, duration, elapsed)
		end,
	})
end

-- Propulse en l'air, avec un élan horizontal qui diminue un peu.
function Mover.launch(root: BasePart, horizontal: Vector3, up: number, duration: number)
	Mover.start(root, {
		Duration = duration,
		Velocity = function(elapsed)
			return horizontal * (1 - 0.4 * elapsed / duration)
		end,
	})
	root.AssemblyLinearVelocity = horizontal + Vector3.yAxis * up
end

return Mover
