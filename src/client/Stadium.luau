--!strict
-- Dans quel stade se trouve un point ? Chaque map posée dans le Workspace a une pièce « Sol ».

local Workspace = game:GetService("Workspace")

local Stadium = {}

function Stadium.groundAt(position: Vector3): BasePart?
	for _, map in Workspace:GetChildren() do
		local ground = map:IsA("Model") and map:FindFirstChild("Sol")
		if ground and ground:IsA("BasePart") then
			local offset = position - ground.Position
			if math.abs(offset.X) <= ground.Size.X / 2 and math.abs(offset.Z) <= ground.Size.Z / 2 then
				return ground
			end
		end
	end
	return nil
end

-- Le stade où se trouve le joueur.
function Stadium.here(): BasePart?
	local camera = Workspace.CurrentCamera
	return if camera then Stadium.groundAt(camera.CFrame.Position) else nil
end

-- Le stade du duel en cours, ou rien dans le lobby et la zone d'entraînement.
function Stadium.duel(): BasePart?
	local ground = Stadium.here()
	local map = ground and ground.Parent
	if map == Workspace:FindFirstChild("Map") or map == Workspace:FindFirstChild("Entrainement") then
		return nil
	end
	return ground
end

-- Vrai si ce qui se passe à cet endroit est dans le même stade que le joueur.
function Stadium.isHere(position: Vector3): boolean
	local ground = Stadium.groundAt(position)
	return ground ~= nil and ground == Stadium.here()
end

return Stadium
