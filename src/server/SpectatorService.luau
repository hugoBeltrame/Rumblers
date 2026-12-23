--!strict
-- Roblox n'envoie pas aux autres joueurs si on regarde vers le haut ou vers le bas. Chaque joueur l'annonce ici,
-- et ceux qui regardent sa vue le lisent dans l'attribut « Regard » de son personnage (en degrés).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MAX_ANGLE = 80
local MIN_DELAY = 0.05

local SpectatorService = {}
local lastAt: { [Player]: number } = {}

function SpectatorService.start()
	ReplicatedStorage.Remotes.Regard.OnServerEvent:Connect(function(player: Player, angle: unknown)
		local character = player.Character
		local now = os.clock()
		if not character or typeof(angle) ~= "number" or angle ~= angle or now - (lastAt[player] or 0) < MIN_DELAY then
			return
		end
		lastAt[player] = now
		character:SetAttribute("Regard", math.round(math.clamp(angle, -MAX_ANGLE, MAX_ANGLE)))
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastAt[player] = nil
	end)
end

return SpectatorService
