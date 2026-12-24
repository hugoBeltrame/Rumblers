--!strict
-- Menu de réglages (touche P), avec un sous-menu par sujet : touches, caméra, son et jeu.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local ClientSettings = require(script.Parent.ClientSettings)
local Controls = require(script.Parent.Controls)
local NeonFx = require(script.Parent.NeonFx)
local Progression = require(script.Parent.Progression)
local SkinCards = require(script.Parent.SkinCards)
local Ui = require(script.Parent.Ui)

local PAGES: { Ui.Page } = {
	{ Id = "Touches", Title = "TOUCHES", Icon = "Commandes" },
	{ Id = "Camera", Title = "CAMÉRA", Icon = "Training" },
	{ Id = "Son", Title = "SON", Icon = "Volume" },
	{ Id = "Jeu", Title = "JEU", Icon = "Reglages" },
	{ Id = "Codes", Title = "CODES", Icon = "Quetes" },
}
local TITLES = { Touches = "TOUCHES", Camera = "CAMÉRA", Son = "SON", Jeu = "JEU", Codes = "CODES" }

-- Les réglages de PlayerSettings.Ranges affichés dans chaque page
local RANGES: { [string]: { string } } = {
	Touches = {},
	Camera = { "Sensitivity", "FieldOfView", "Shake" },
	Son = { "Volume", "Music" },
	Jeu = { "Lights" },
	Codes = {},
}

-- Action : une touche qu'on peut changer. Sinon, Key est une touche fixe.
type KeyLine = { Title: string, Action: string?, Key: string?, Pad: string, Touch: string }
type KeyGroup = { Title: string, Lines: { KeyLine } }

-- stylua: ignore
local KEY_GROUPS: { KeyGroup } = {
	{ Title = "COMBAT", Lines = {
		{ Title = "Coup de poing (maintenir : chargé)", Action = "Poing", Pad = "R2", Touch = "Poing" },
		{ Title = "Blocage (2 s maximum)", Action = "Garde", Pad = "L2", Touch = "Garde" },
		{ Title = "Frontkick, impact au sol en l'air", Action = "Kick", Pad = "X", Touch = "Kick" },
		{ Title = "Dash", Action = "Esquive", Pad = "R1", Touch = "Dash" },
		{ Title = "Inspecter ses gants", Action = "Inspecter", Pad = "L1", Touch = "Gants" },
	} },
	{ Title = "BOUGER", Lines = {
		{ Title = "S'accroupir et glisser", Action = "Accroupi", Pad = "B", Touch = "Glisse" },
		{ Title = "Sprint", Action = "Sprint", Pad = "L3", Touch = "Automatique" },
		{ Title = "Double saut", Key = "Espace en l'air", Pad = "A en l'air", Touch = "Saut en l'air" },
		{ Title = "Courir sur un mur", Key = "Espace au mur", Pad = "A au mur", Touch = "Saut au mur" },
		{ Title = "Tyrolienne", Key = "Espace à côté", Pad = "A à côté", Touch = "Saut à côté" },
		{ Title = "Jump pad orange", Key = "Marche dessus", Pad = "Marche dessus", Touch = "Marche dessus" },
	} },
	{ Title = "MENUS", Lines = {
		{ Title = "Jouer", Action = "Jouer", Pad = "Y", Touch = "En bas" },
		{ Title = "Inventaire", Action = "Inventaire", Pad = "En bas", Touch = "En bas" },
		{ Title = "Boutique", Action = "Boutique", Pad = "En bas", Touch = "En bas" },
		{ Title = "Quêtes, passe et niveau", Action = "Quetes", Pad = "En haut", Touch = "En haut" },
		{ Title = "Échanger", Action = "Echanger", Pad = "Menu Groupe", Touch = "Menu Groupe" },
		{ Title = "Tableau des scores (en match)", Action = "Tableau", Pad = "Flèche droite", Touch = "En haut" },
		{ Title = "Groupe", Action = "Groupe", Pad = "Flèche haut", Touch = "En bas" },
		{ Title = "Entraînement ou lobby", Action = "Training", Pad = "Menu Jouer", Touch = "Menu Jouer" },
		{ Title = "Voir les touches", Action = "Touches", Pad = "Réglages", Touch = "Réglages" },
		{ Title = "Réglages", Key = "P", Pad = "Flèche bas", Touch = "En bas" },
	} },
}

local SettingsMenu = {}

-- Remplacés dans start
function SettingsMenu.toggle() end
function SettingsMenu.toggleKeys() end

function SettingsMenu.start()
	local gui = Ui.screen("RumblersSettings", 6)
	local menu: Ui.Menu
	local waitingFor: string? = nil -- action dont on attend la nouvelle touche
	local message = ""
	local group = 1
	local typed, sending = "", false
	local answer: { Given: boolean?, Message: string, Items: { string } }? = nil
	local reset: TextButton

	local function drawRange(order: number, range: PlayerSettings.Range)
		local values: any = ClientSettings.values
		local row = menu.row(order, range.Title)
		local shown = Ui.label(row, "", UDim2.new(1, -62, 0, 0), UDim2.new(0, 48, 1, 0), 18)
		shown.TextXAlignment = Enum.TextXAlignment.Right
		shown.TextColor3 = Ui.SKY
		local moveKnob: (number) -> ()
		local function set(value: number)
			value = PlayerSettings.clamp(range, value)
			local changed = values[range.Name] ~= value
			values[range.Name] = value
			shown.Text = if range.Step < 1 then string.format("%.1f", value) else tostring(value)
			moveKnob((value - range.Min) / (range.Max - range.Min))
			if changed then
				ClientSettings.apply()
			end
		end
		moveKnob = Ui.slider(row, UDim2.new(1, -254, 0, 0), UDim2.new(0, 136, 1, 0), function(alpha)
			set(range.Min + alpha * (range.Max - range.Min))
		end)
		Ui.button(row, "-", UDim2.new(1, -302, 0, 8), UDim2.fromOffset(30, 30), Ui.BLUE, function()
			set(values[range.Name] - range.Step)
		end)
		Ui.button(row, "+", UDim2.new(1, -100, 0, 8), UDim2.fromOffset(30, 30), Ui.BLUE, function()
			set(values[range.Name] + range.Step)
		end)
		set(values[range.Name])
	end

	local function drawKeys()
		-- Les trois familles de touches
		local choices = menu.row(1, "", true)
		for index, keyGroup in KEY_GROUPS do
			local chosen = index == group
			local button = Ui.button(
				choices,
				keyGroup.Title,
				UDim2.new((index - 1) / 3, (index - 1) * 4, 0, 4),
				UDim2.new(1 / 3, -8, 0, 38),
				if chosen then Ui.PINK else Ui.BLUE,
				function()
					group = index
					waitingFor = nil
					message = ""
					menu.refresh()
				end
			)
			button.FontFace = Ui.TITLE_FONT
			button.TextSize = 15
			button.TextColor3 = if chosen then Color3.new(1, 1, 1) else Ui.SKY
		end

		local keyboard = Ui.isKeyboard()
		if keyboard then
			menu.row(2, if message ~= "" then message else "Clique sur une touche pour la changer", true)
		end
		local place, size = UDim2.new(1, -158, 0, 6), UDim2.fromOffset(150, 34)
		for index, line in KEY_GROUPS[group].Lines do
			local row = menu.row(10 + index, line.Title)
			local action = line.Action
			if keyboard and action then
				local waiting = waitingFor == action
				local button = Ui.button(
					row,
					if waiting then "Appuie..." else ClientSettings.keyName(action),
					place,
					size,
					if waiting then Ui.GREEN else Ui.BLUE,
					function()
						message = ""
						waitingFor = action
						menu.refresh()
					end
				)
				local stroke = button:FindFirstChildOfClass("UIStroke")
				if waiting and stroke then
					NeonFx.runBorder(stroke, Ui.GREEN, Ui.PINK, 300)
				end
			else
				local text = if keyboard then line.Key or "" elseif Ui.isTouch() then line.Touch else line.Pad
				local value = Ui.label(row, text, place, size, 17)
				value.TextXAlignment = Enum.TextXAlignment.Center
				value.TextColor3 = Ui.SKY
			end
		end
	end

	-- Un code à écrire, et ce qu'il vient de donner
	local function drawCodes()
		menu.row(1, "Écris un code pour recevoir sa récompense", true)
		local row = menu.row(2, "")
		local box = Instance.new("TextBox")
		box.Name = "Code"
		box.Position = UDim2.fromOffset(12, 6)
		box.Size = UDim2.new(1, -170, 1, -12)
		box.BackgroundColor3 = Ui.INK
		box.BackgroundTransparency = 0.2
		box.BorderSizePixel = 0
		box.ClearTextOnFocus = false
		box.PlaceholderText = "TON CODE"
		box.Text = typed
		box.FontFace = Ui.NUMBER_FONT
		box.TextSize = 20
		box.TextColor3 = Color3.new(1, 1, 1)
		box.PlaceholderColor3 = Ui.GREY
		Ui.round(box, 4)
		box.Parent = row
		local function send()
			if sending or typed == "" then
				return
			end
			sending = true
			local result = Progression.request("Code", typed)
			sending = false
			answer = result or { Message = "Réessaie dans un instant" }
			if answer.Given then
				typed = ""
			end
			menu.refresh()
		end
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local clean = string.sub(Ui.upper(box.Text), 1, 30)
			typed = clean
			if box.Text ~= clean then
				box.Text = clean
			end
		end)
		box.FocusLost:Connect(function(enter)
			if enter then
				send()
			end
		end)
		Ui.button(row, "Valider", UDim2.new(1, -150, 0, 6), UDim2.fromOffset(142, 34), Ui.PINK, send)
		if not answer then
			return
		end
		local note = menu.row(3, answer.Message)
		local label = note:FindFirstChildWhichIsA("TextLabel", true)
		if label then
			label.TextColor3 = if answer.Given then Ui.GREEN else Ui.ROSE
		end
		if answer.Given and #answer.Items > 0 then
			local grid = SkinCards.grid(menu, 4, #answer.Items, 4)
			for index, id in answer.Items do
				local item = Cosmetics.BY_ID[id]
				SkinCards.item(grid, index, item, { Caption = Cosmetics.RARITIES[item.Rarity].Name, Still = true })
			end
			menu.row(5, "Équipe-les dans l'inventaire", true)
		end
	end

	local function draw()
		reset.Visible = menu.page ~= "Codes"
		menu.title.Text = "RÉGLAGES  /  " .. (TITLES :: any)[menu.page]
		if menu.page == "Touches" then
			drawKeys()
			return
		elseif menu.page == "Codes" then
			drawCodes()
			return
		end
		for index, range in PlayerSettings.Ranges do
			if table.find(RANGES[menu.page], range.Name) then
				drawRange(index, range)
			end
		end
		if menu.page == "Jeu" then
			local values = ClientSettings.values
			local row = menu.row(50, "Sprint automatique")
			Ui.switch(row, UDim2.new(1, -84, 0, 6), values.AutoSprint, function()
				values.AutoSprint = not values.AutoSprint
				ClientSettings.apply()
				menu.refresh()
			end)
		end
	end

	menu = Ui.menu(gui, {
		Height = 520,
		Footer = 56,
		Pages = PAGES,
		OnToggle = function(open)
			waitingFor = nil
			message = ""
			answer = nil
			if open then
				Controls.stop() -- les touches ne doivent pas frapper pendant qu'on les choisit
			else
				Controls.start()
				ClientSettings.save()
			end
		end,
	}, draw)
	reset = Ui.button(
		menu.panel,
		"Remettre cette page par défaut",
		UDim2.new(0, 218, 1, -58),
		UDim2.fromOffset(290, 40),
		Ui.PINK,
		function()
			local values: any, default: any = ClientSettings.values, PlayerSettings.default()
			for _, name in RANGES[menu.page] do
				values[name] = default[name]
			end
			if menu.page == "Touches" then
				values.Keys = default.Keys
			elseif menu.page == "Jeu" then
				values.AutoSprint = default.AutoSprint
			end
			waitingFor = nil
			message = ""
			ClientSettings.apply()
			menu.refresh()
		end
	)

	SettingsMenu.toggle = menu.toggle
	function SettingsMenu.toggleKeys()
		if menu.isOpen() and menu.page == "Touches" then
			menu.setOpen(false)
		else
			menu.openPage("Touches")
		end
	end
	ContextActionService:BindAction("Reglages", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			menu.toggle()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.P, Enum.KeyCode.DPadDown)

	UserInputService.InputBegan:Connect(function(input)
		local action = waitingFor
		if not action then
			return
		end
		local key = if input.UserInputType == Enum.UserInputType.Keyboard
			then input.KeyCode.Name
			else input.UserInputType.Name
		if key == "P" or key == "Escape" then
			return -- P ferme le menu, Échap ouvre celui de Roblox
		elseif PlayerSettings.rebind(ClientSettings.values.Keys, action, key) then
			message = ""
		else
			message = "Cette touche est réservée, choisis-en une autre"
		end
		-- Après le clic en cours, pour qu'il n'appuie pas aussi sur un bouton du menu
		task.defer(function()
			waitingFor = nil
			ClientSettings.apply()
			menu.refresh()
		end)
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return SettingsMenu
