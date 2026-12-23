--!strict
-- Où est le joueur : au lobby, dans la zone d'entraînement, en duel ou dans le tutoriel (qui compte comme un duel).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalFighter = require(script.Parent.LocalFighter)

local Place = {
	inMatch = Workspace:GetAttribute("ServeurMatch") == true, -- un serveur privé n'a pas de lobby
	inTutorial = false,
}
local dueling = false

local function refresh()
	Place.inMatch = dueling or Place.inTutorial or Workspace:GetAttribute("ServeurMatch") == true
end

ReplicatedStorage.Remotes.MatchState.OnClientEvent:Connect(function(state: { Phase: string })
	dueling = state.Phase ~= "None"
	refresh()
end)
ReplicatedStorage.Remotes.Tutorial.OnClientEvent:Connect(function(state: { Kind: string })
	Place.inTutorial = state.Kind ~= "None"
	refresh()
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
