--!strict
-- Le personnage du joueur local et son état envoyé par le serveur.

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationPlayer = require(Shared.AnimationPlayer)

export type Current = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Animations: AnimationPlayer.AnimationPlayer,
}

local LocalFighter = {}
LocalFighter.current = nil :: Current?

function LocalFighter.set(character: Model)
	LocalFighter.current = nil
	-- Roblox annonce le personnage avant de le mettre dans le Workspace.
	local deadline = os.clock() + 10
	while not character:IsDescendantOf(Workspace) and os.clock() < deadline do
		task.wait()
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not root or not character.Parent then
		return
	end
	-- Créé par le serveur : sans lui, les autres joueurs ne verraient pas nos animations.
	humanoid:WaitForChild("Animator", 10)
	LocalFighter.current = {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Animations = AnimationPlayer.new(humanoid),
	}
end

function LocalFighter.get(attribute: string): any
	local current = LocalFighter.current
	return current and current.Character:GetAttribute(attribute)
end

function LocalFighter.isKnockedOut(): boolean
	return LocalFighter.get("KO") == true
end

-- Pendant le décompte d'une manche
function LocalFighter.isFrozen(): boolean
	return LocalFighter.get("Frozen") == true
end

function LocalFighter.isStunned(): boolean
	return Workspace:GetServerTimeNow() < (LocalFighter.get("StunnedUntil") or 0)
end

-- Secondes d'étourdissement restantes
function LocalFighter.stunLeft(): number
	return math.max(0, (LocalFighter.get("StunnedUntil") or 0) - Workspace:GetServerTimeNow())
end

function LocalFighter.isHeavilyStunned(): boolean
	return LocalFighter.isStunned() and LocalFighter.get("HeavyStun") == true
end

return LocalFighter
