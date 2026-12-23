--!strict
-- L'écran affiché entre deux serveurs : départ vers le match, attente des autres joueurs, retour au lobby.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local NeonFx = require(script.Parent.NeonFx)
local Ui = require(script.Parent.Ui)

local DOTS = 5

local TravelScreen = {}

-- Remplacés dans start
function TravelScreen.show(_title: string, _text: string) end
function TravelScreen.hide() end

function TravelScreen.start()
	local gui = Ui.screen("RumblersTravel", 9)
	local backdrop = Instance.new("Frame")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 7, 24)
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.Parent = gui
	local lights = NeonFx.backdrop(backdrop, Ui.BLUE, Ui.PINK)
	local content = Instance.new("Frame")
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromOffset(900, 200)
	content.BackgroundTransparency = 1
	content.ZIndex = 2
	content.Parent = backdrop
	Ui.autoScale(content, Vector2.new(900, 200))
	local title = Ui.title(content, "", UDim2.fromOffset(0, 20), UDim2.fromOffset(900, 70), 50)
	title.TextColor3 = Color3.new(1, 1, 1)
	Ui.glowText(title, Ui.PINK, 4)
	local text = Ui.label(content, "", UDim2.fromOffset(0, 96), UDim2.fromOffset(900, 34), 24)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextColor3 = Ui.SKY
	-- Des points de lumière qui avancent, pour montrer que ça charge
	local dots: { Frame } = {}
	for index = 1, DOTS do
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromOffset(450 + (index - (DOTS + 1) / 2) * 34, 160)
		dot.Size = UDim2.fromOffset(16, 16)
		dot.BackgroundColor3 = Ui.BLUE:Lerp(Ui.PINK, (index - 1) / (DOTS - 1))
		Ui.round(dot, 8)
		dot.Parent = content
		dots[index] = dot
	end

	function TravelScreen.show(newTitle: string, newText: string)
		title.Text = newTitle
		text.Text = newText
		if not backdrop.Visible then
			backdrop.Visible = true
			lights.setOpen(true)
			-- Roblox garde ce même écran pendant le changement de serveur.
			pcall(function()
				TeleportService:SetTeleportGui(gui:Clone())
			end)
		end
	end
	function TravelScreen.hide()
		if backdrop.Visible then
			backdrop.Visible = false
			lights.setOpen(false)
		end
	end
	RunService.RenderStepped:Connect(function()
		if backdrop.Visible then
			for index, dot in dots do
				local wave = 0.5 + 0.5 * math.sin(os.clock() * 5 - index * 0.8)
				dot.BackgroundTransparency = 0.8 - 0.8 * wave
				dot.Size = UDim2.fromOffset(10 + 8 * wave, 10 + 8 * wave)
			end
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if Workspace:GetAttribute("ServeurMatch") then
		TravelScreen.show("LE MATCH SE PRÉPARE", "Les autres joueurs arrivent")
	end
end

return TravelScreen
