--!strict
-- Menu de réglages (touche P).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local ClientSettings = require(script.Parent.ClientSettings)
local Controls = require(script.Parent.Controls)
local Ui = require(script.Parent.Ui)

local SettingsMenu = {}

function SettingsMenu.start()
	local gui = Ui.screen("RumblersSettings", 6)
	local openButton =
		Ui.button(gui, "Réglages", UDim2.fromOffset(158, 70), UDim2.fromOffset(130, 36), Ui.INK, nil)
	openButton.AutoButtonColor = true

	local menu: Ui.Menu
	local waitingFor: string? = nil -- action dont on attend la nouvelle touche
	local message = ""

	local function redraw()
		if not menu.isOpen() then
			return
		end
		menu.clear()
		menu.title.Text = "Réglages"
		local values: any = ClientSettings.values

		for index, range in PlayerSettings.Ranges do
			local row = menu.row(index, range.Title)
			local value: number = values[range.Name]
			local function change(steps: number)
				values[range.Name] = PlayerSettings.clamp(range, value + steps * range.Step)
				ClientSettings.apply()
				redraw()
			end
			local text = if range.Step < 1 then string.format("%.1f", value) else tostring(value)
			Ui.button(row, "-", UDim2.new(1, -150, 0, 6), UDim2.fromOffset(38, 34), Ui.BLUE, function()
				change(-1)
			end)
			local shown = Ui.label(row, text, UDim2.new(1, -110, 0, 0), UDim2.new(0, 60, 1, 0), 20)
			shown.TextXAlignment = Enum.TextXAlignment.Center
			Ui.button(row, "+", UDim2.new(1, -46, 0, 6), UDim2.fromOffset(38, 34), Ui.BLUE, function()
				change(1)
			end)
		end

		local place, size = UDim2.new(1, -146, 0, 6), UDim2.fromOffset(138, 34)
		local sprint = menu.row(50, "Sprint automatique")
		Ui.button(
			sprint,
			if values.AutoSprint then "Oui" else "Non",
			place,
			size,
			if values.AutoSprint then Ui.GREEN else Ui.GREY,
			function()
				values.AutoSprint = not values.AutoSprint
				ClientSettings.apply()
				redraw()
			end
		)

		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			menu.row(
				99,
				if message ~= "" then message else "Touches : clique sur une touche pour la changer",
				true
			)
			for index, action in PlayerSettings.Actions do
				local row = menu.row(100 + index, action.Name)
				local waiting = waitingFor == action.Name
				Ui.button(
					row,
					if waiting then "Appuie..." else ClientSettings.keyName(action.Name),
					place,
					size,
					if waiting then Ui.GREEN else Ui.BLUE,
					function()
						message = ""
						waitingFor = action.Name
						redraw()
					end
				)
			end
		end
	end

	menu = Ui.menu(gui, 540, function(open)
		waitingFor = nil
		message = ""
		if open then
			Controls.stop() -- les touches ne doivent pas frapper pendant qu'on les choisit
		else
			Controls.start()
			ClientSettings.save()
		end
		redraw()
	end)
	Ui.button(
		menu.panel,
		"Tout remettre par défaut",
		UDim2.new(0, 20, 1, -58),
		UDim2.fromOffset(250, 40),
		Ui.RED,
		function()
			ClientSettings.values = PlayerSettings.default()
			ClientSettings.apply()
			waitingFor = nil
			message = ""
			redraw()
		end
	)

	openButton.Activated:Connect(function()
		menu.toggle()
	end)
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
			redraw()
		end)
	end)

	ClientSettings.onChanged(function()
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		openButton.Text = if keyboard then "Réglages [P]" else "Réglages"
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return SettingsMenu
