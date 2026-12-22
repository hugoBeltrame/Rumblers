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

-- Remplacé dans start
function SettingsMenu.toggle() end

function SettingsMenu.start()
	local gui = Ui.screen("RumblersSettings", 6)
	local menu: Ui.Menu
	local waitingFor: string? = nil -- action dont on attend la nouvelle touche
	local message = ""

	local function redraw()
		if not menu.isOpen() then
			return
		end
		menu.clear()
		menu.title.Text = "RÉGLAGES"
		local values: any = ClientSettings.values

		for index, range in PlayerSettings.Ranges do
			local row = menu.row(index, range.Title)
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

		local place, size = UDim2.new(1, -158, 0, 6), UDim2.fromOffset(150, 34)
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

	menu = Ui.menu(gui, 540, 60, function(open)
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
		UDim2.new(0, 24, 1, -62),
		UDim2.fromOffset(270, 40),
		Ui.PINK,
		function()
			ClientSettings.values = PlayerSettings.default()
			ClientSettings.apply()
			waitingFor = nil
			message = ""
			redraw()
		end
	)

	SettingsMenu.toggle = menu.toggle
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

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return SettingsMenu
