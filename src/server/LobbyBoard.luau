--!strict
-- Le grand tableau du lobby : les joueurs du serveur, classés par victoires.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ROWS = 8

local LobbyBoard = {}

local function victories(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Victoires")
	return if value and value:IsA("IntValue") then value.Value else 0
end

local function content(): string
	local players = Players:GetPlayers()
	table.sort(players, function(a: Player, b: Player): boolean
		local first, second = victories(a), victories(b)
		return if first == second then a.UserId < b.UserId else first > second
	end)
	local lines = { `EN LIGNE : {#players}` }
	for rank, player in players do
		if rank > ROWS then
			break
		end
		local wins = victories(player)
		table.insert(
			lines,
			`{rank}. {player.DisplayName}  {wins} {if wins > 1 then "victoires" else "victoire"}`
		)
	end
	return table.concat(lines, "\n")
end

function LobbyBoard.start()
	local board = Workspace:WaitForChild("Map"):WaitForChild("Classement")
	local label = board:FindFirstChildWhichIsA("TextLabel", true) :: TextLabel
	task.spawn(function()
		while true do
			label.Text = content()
			task.wait(2)
		end
	end)
end

return LobbyBoard
