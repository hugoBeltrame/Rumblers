--!strict
-- Le tableau des scores d'un match : dégâts, kills, morts et K/D de chacun. On maintient TAB (ou le bouton sur téléphone).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Place = require(script.Parent.Place)
local Ui = require(script.Parent.Ui)

local WIDTH = 720
local ROW = 38
local COLUMNS = { -- titre, début, largeur
	{ "DÉGÂTS", 330, 110 },
	{ "KILLS", 440, 90 },
	{ "MORTS", 530, 90 },
	{ "K/D", 620, 90 },
}

export type Line = { Id: number?, Name: string, Team: number, Damage: number, KnockOuts: number, Deaths: number, Left: boolean }

local Scoreboard = {}
local lines: { Line } = {}
local held = false
local changed = true

function Scoreboard.hold(on: boolean)
	held = on
end

function Scoreboard.toggle()
	held = not held
end

local function ratio(line: Line): string
	return string.format("%.2f", line.KnockOuts / math.max(1, line.Deaths))
end

function Scoreboard.start()
	local gui = Ui.screen("RumblersTableau", 8) -- devant l'écran de fin
	local panel = Ui.panel(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(WIDTH, 200), Ui.BLUE)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundTransparency = 0.06
	panel.Visible = false
	Ui.autoScale(panel, Vector2.new(WIDTH + 40, 500))
	local content = Instance.new("Frame")
	content.Size = UDim2.fromScale(1, 1)
	content.BackgroundTransparency = 1
	content.Parent = panel

	local function cell(parent: Instance, text: string, column: { any }, y: number, height: number, size: number, color: Color3)
		local label = Ui.title(parent, text, UDim2.fromOffset(column[2], y), UDim2.fromOffset(column[3], height), size)
		label.FontFace = Ui.NUMBER_FONT
		label.TextColor3 = color
	end

	local function draw()
		content:ClearAllChildren()
		local myTeam = 1
		local me = Players.LocalPlayer.UserId
		for _, line in lines do
			myTeam = if line.Id == me then line.Team else myTeam
		end
		local y = 14
		for _, column in COLUMNS do
			cell(content, column[1], column, y, 24, 15, Ui.SKY)
		end
		y += 28
		for _, team in { myTeam, 3 - myTeam } do
			local color = if team == myTeam then Ui.BLUE else Ui.PINK
			local heading = Ui.title(content, if team == myTeam then "TON ÉQUIPE" else "ADVERSAIRES", UDim2.fromOffset(20, y), UDim2.fromOffset(300, 26), 17)
			heading.TextXAlignment = Enum.TextXAlignment.Left
			heading.TextColor3 = color
			y += 28
			local members: { Line } = {}
			for _, line in lines do
				if line.Team == team then
					table.insert(members, line)
				end
			end
			table.sort(members, function(a, b)
				if a.KnockOuts ~= b.KnockOuts then
					return a.KnockOuts > b.KnockOuts
				end
				return a.Damage > b.Damage
			end)
			for _, line in members do
				local mine = line.Id == me
				local row = Instance.new("Frame")
				row.Position = UDim2.fromOffset(14, y)
				row.Size = UDim2.new(1, -28, 0, ROW - 4)
				row.BackgroundColor3 = if mine then color else Ui.ROW
				row.BackgroundTransparency = if mine then 0.55 else 0.35
				Ui.round(row, 4)
				row.Parent = content
				local textColor = if line.Left then Ui.GREY else Ui.TEXT
				local name = Ui.label(content, if line.Left then `{line.Name} (parti)` else line.Name, UDim2.fromOffset(28, y), UDim2.fromOffset(296, ROW - 4), 19)
				name.TextColor3 = textColor
				for index, value in { tostring(line.Damage), tostring(line.KnockOuts), tostring(line.Deaths), ratio(line) } do
					cell(content, value, COLUMNS[index], y, ROW - 4, 20, textColor)
				end
				y += ROW
			end
			y += 6
		end
		panel.Size = UDim2.fromOffset(WIDTH, y + 8)
	end

	ReplicatedStorage.Remotes.Tableau.OnClientEvent:Connect(function(new: { Line })
		lines, changed = new, true
	end)
	local listShown: boolean? = nil
	RunService.RenderStepped:Connect(function()
		-- En match, TAB ouvre notre tableau et plus la liste de Roblox.
		local wanted = not Place.inMatch
		if wanted ~= listShown then
			listShown = wanted
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, wanted)
		end
		if not Place.inMatch then
			lines, held = {}, false
		end
		local visible = held and #lines > 0
		if visible and (changed or not panel.Visible) then
			changed = false
			draw()
		end
		panel.Visible = visible
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return Scoreboard
