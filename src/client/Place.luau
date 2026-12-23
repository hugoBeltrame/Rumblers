--!strict
-- Où est le joueur : au lobby, dans la zone d'entraînement ou en duel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalFighter = require(script.Parent.LocalFighter)

local Place = {
	inMatch = Workspace:GetAttribute("ServeurMatch") == true, -- un serveur privé n'a pas de lobby
}

ReplicatedStorage.Remotes.MatchState.OnClientEvent:Connect(function(state: { Phase: string })
	Place.inMatch = state.Phase ~= "None" or Workspace:GetAttribute("ServeurMatch") == true
end)

function Place.inZone(): boolean
	local current = LocalFighter.current
	local zone = Workspace:FindFirstChild("Entrainement")
	local ground = zone and zone:FindFirstChild("Sol")
	if Place.inMatch or not current or not ground or not ground:IsA("BasePart") then
		return false
	end
	local offset = current.Root.Position - ground.Position
	return math.abs(offset.X) <= ground.Size.X / 2 and math.abs(offset.Z) <= ground.Size.Z / 2
end

function Place.inLobby(): boolean
	return not Place.inMatch and not Place.inZone()
end

return Place
