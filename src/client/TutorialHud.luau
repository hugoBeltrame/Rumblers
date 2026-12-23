--!strict
-- Le tutoriel côté joueur : l'explication de l'étape avec la bonne touche, la flèche vers l'objectif et les fondus.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Lessons = require(ReplicatedStorage.Shared.Lessons)
local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local MovementController = require(script.Parent.MovementController)
local Place = require(script.Parent.Place)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local TutorialEvent = ReplicatedStorage.Remotes.Tutorial
local WHITE = Color3.new(1, 1, 1)
local NEXT_KEY, QUIT_KEY = Enum.KeyCode.N, Enum.KeyCode.O -- à la même place sur tous les claviers

-- Pour chaque étape : ce qu'il faut appuyer (clavier, téléphone, manette), puis la phrase.
type Help = { Keys: () -> string, Touch: string, Gamepad: string, Text: string }

local function key(action: string): () -> string
	return function()
		return ClientSettings.keyName(action)
	end
end

local function nameOf(code: Enum.KeyCode): string
	local name = UserInputService:GetStringForKeyCode(code)
	return if name ~= "" then name else code.Name
end

-- stylua: ignore start
local HELP: { [string]: Help } = {
	Marche = {
		Keys = function()
			return `{nameOf(Enum.KeyCode.W)} {nameOf(Enum.KeyCode.A)} {nameOf(Enum.KeyCode.S)} {nameOf(Enum.KeyCode.D)}`
		end,
		Touch = "POUCE GAUCHE", Gamepad = "STICK GAUCHE", Text = "Va jusqu'à la flèche",
	},
	Saut = { Keys = function() return "ESPACE x2" end, Touch = "SAUT x2", Gamepad = "A x2", Text = "Saute, puis ressaute en l'air" },
	Glissade = { Keys = key("Accroupi"), Touch = "GLISSE", Gamepad = "B", Text = "Appuie en courant" },
	Mur = { Keys = function() return "ESPACE" end, Touch = "SAUT", Gamepad = "A", Text = "Longe le mur en courant et saute" },
	Pad = { Keys = function() return "AVANCE" end, Touch = "AVANCE", Gamepad = "AVANCE", Text = "Marche sur le disque orange" },
	Poing = { Keys = key("Poing"), Touch = "POING", Gamepad = "R2", Text = "Touche-le 4 fois" },
	Charge = { Keys = key("Poing"), Touch = "POING", Gamepad = "R2", Text = "Garde appuyé, puis relâche" },
	Kick = { Keys = key("Kick"), Touch = "KICK", Gamepad = "X", Text = "Contre un mur, il est sonné" },
	Garde = { Keys = key("Garde"), Touch = "GARDE", Gamepad = "L2", Text = "Garde appuyé quand il frappe" },
	Impact = {
		Keys = function() return `ESPACE + {ClientSettings.keyName("Kick")}` end,
		Touch = "SAUT + IMPACT", Gamepad = "A + X", Text = "Saute près de lui, puis frappe en l'air",
	},
	Combat = { Keys = function() return "K.O." end, Touch = "K.O.", Gamepad = "K.O.", Text = "Mets le bot K.O., tu ne peux pas perdre" },
}
-- stylua: ignore end

local TutorialHud = {}

function TutorialHud.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Ui.screen("RumblersTutoriel", 3)
	gui.Enabled = false

	-- L'explication, en haut au milieu
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 12)
	holder.Size = UDim2.fromOffset(560, 122)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	Ui.autoScale(holder, Vector2.new(580, 1))
	local panel = Ui.panel(holder, UDim2.new(), UDim2.fromScale(1, 1), Ui.BLUE)
	local border = panel:FindFirstChildOfClass("UIStroke") :: UIStroke
	local title = Ui.title(panel, "", UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 34), 28)
	local glow = Ui.glowText(title, Ui.BLUE, 3)
	local line = Instance.new("Frame")
	line.Position = UDim2.fromOffset(0, 48)
	line.Size = UDim2.new(1, 0, 0, 40)
	line.BackgroundTransparency = 1
	line.Parent = panel
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 14)
	list.Parent = line
	local chip = Ui.title(line, "", UDim2.new(), UDim2.fromOffset(0, 34), 20)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.BackgroundTransparency = 0
	chip.BackgroundColor3 = Ui.PINK
	chip.TextColor3 = WHITE
	Ui.round(chip, 6)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	padding.Parent = chip
	local text = Ui.label(line, "", UDim2.new(), UDim2.fromOffset(0, 34), 23)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.TextTruncate = Enum.TextTruncate.None
	text.LayoutOrder = 1

	-- Une case par étape
	local dots: { Frame } = {}
	for index = 1, #Lessons do
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(36, 6)
		dot.Position = UDim2.new(0.5, (index - (#Lessons + 1) / 2) * 44 - 18, 1, -18)
		dot.BorderSizePixel = 0
		Ui.round(dot, 3)
		dot.Parent = panel
		dots[index] = dot
	end

	-- Passer, toujours possible
	local buttons = Instance.new("Frame")
	buttons.AnchorPoint = Vector2.new(1, 0)
	buttons.Position = UDim2.new(1, -16, 0, 12)
	buttons.Size = UDim2.fromOffset(200, 110)
	buttons.BackgroundTransparency = 1
	buttons.Parent = gui
	Ui.autoScale(buttons)
	local function quit()
		TutorialEvent:FireServer("Quit")
	end
	local function skip()
		TutorialEvent:FireServer("Next")
	end
	local quitButton = Ui.button(buttons, "", UDim2.new(), UDim2.fromOffset(200, 50), Ui.GREY, quit)
	local nextButton = Ui.button(buttons, "", UDim2.fromOffset(0, 60), UDim2.fromOffset(200, 50), Ui.BLUE, skip)

	-- La flèche au-dessus de l'objectif. S'il est hors de l'écran, elle reste au bord et montre de quel côté tourner.
	local arrow = Instance.new("Frame")
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(60, 60)
	arrow.BackgroundTransparency = 1
	arrow.Visible = false
	Ui.icon(arrow, "Saut", UDim2.new(), 60, Ui.INK)
	Ui.icon(arrow, "Saut", UDim2.fromOffset(6, 6), 48, Ui.PINK)
	arrow.Parent = gui
	local target: BasePart? = nil
	local function updateArrow()
		local camera = Workspace.CurrentCamera
		local goal = target
		arrow.Visible = false
		if not goal or not camera or not goal:IsDescendantOf(Workspace) then
			return
		end
		local bob = 0.4 * math.sin(os.clock() * 5)
		local above = goal.Position + Vector3.new(0, 3.4 + bob, 0)
		local seen = camera:WorldToScreenPoint(above)
		local size = gui.AbsoluteSize
		local x, y = seen.X - gui.AbsolutePosition.X, seen.Y - gui.AbsolutePosition.Y
		if seen.Z > 0 and x > 50 and x < size.X - 50 then
			arrow.Visible = seen.Z > 11 or goal.Name ~= "Head" -- tout près, elle cacherait la vie de l'adversaire
			arrow.Rotation = 180
			arrow.Position = UDim2.fromOffset(x, math.clamp(y, size.Y * 0.32, size.Y * 0.75))
		else
			arrow.Visible = true
			local right = camera.CFrame:PointToObjectSpace(above).X > 0
			arrow.Rotation = if right then 90 else -90
			arrow.Position = UDim2.new(if right then 1 else 0, if right then -60 else 60, 0.42, 0)
		end
	end

	local curtainGui = Ui.screen("RumblersRideau", 8)
	local curtain = Instance.new("Frame")
	Ui.cover(curtain)
	curtain.BackgroundColor3 = Color3.fromRGB(6, 7, 24)
	curtain.BackgroundTransparency = 1
	curtain.BorderSizePixel = 0
	curtain.Parent = curtainGui
	curtainGui.Parent = playerGui
	local function fade(visible: boolean, duration: number)
		TweenService:Create(curtain, TweenInfo.new(duration), { BackgroundTransparency = if visible then 0 else 1 }):Play()
	end

	local index = 0
	local lesson: Lessons.Lesson? = nil
	local shownAt = 0
	local hits = 0
	local reported = false

	local function paint(color: Color3)
		border.Color = color
		glow.Color = color
	end

	local function setKeys(on: boolean)
		if on then
			ContextActionService:BindAction("TutorielSuite", function(_, state)
				if state == Enum.UserInputState.Begin and nextButton.Visible then
					skip()
				end
				return Enum.ContextActionResult.Sink
			end, false, NEXT_KEY, Enum.KeyCode.DPadRight)
			ContextActionService:BindAction("TutorielPasser", function(_, state)
				if state == Enum.UserInputState.Begin then
					quit()
				end
				return Enum.ContextActionResult.Sink
			end, false, QUIT_KEY, Enum.KeyCode.DPadDown)
		else
			ContextActionService:UnbindAction("TutorielSuite")
			ContextActionService:UnbindAction("TutorielPasser")
		end
	end

	TutorialEvent.OnClientEvent:Connect(function(state: any)
		local kind = state.Kind
		if kind == "Start" then
			fade(true, 0.3)
			setKeys(true)
			gui.Enabled = false
		elseif kind == "Place" then
			CameraController.face(state.Look)
			fade(false, 0.4)
		elseif kind == "Lesson" then
			index = state.Index
			lesson = Lessons[index]
			shownAt = os.clock()
			hits, reported = 0, false
			paint(Ui.BLUE)
			gui.Enabled = true
			line.Visible = true
			local goal: Instance? = state.Target
			if goal and goal:IsA("Model") then
				goal = goal:FindFirstChild("Head")
			end
			-- Pour glisser, pas d'endroit précis.
			target = if goal and lesson.Move ~= "Slide" then goal :: BasePart else nil
		elseif kind == "Hit" then
			hits = state.Hits
			Sounds.play("MenuHover")
		elseif kind == "Done" then
			lesson = nil
			paint(Ui.GREEN)
			title.Text = "BIEN JOUÉ !"
			line.Visible = false
			target = nil
			Sounds.play("MenuOpen")
		elseif kind == "End" then
			lesson = nil
			target = nil
			setKeys(false)
			if state.Completed then
				paint(Ui.GREEN)
				title.Text = if state.Coins > 0 then `TU ES PRÊT !  +{state.Coins} PIÈCES` else "TU ES PRÊT !"
				line.Visible = false
				index = #Lessons + 1
				Sounds.play("Victory")
				task.wait(Config.Tutorial.EndTime - 0.35)
			end
			fade(true, 0.3)
		elseif kind == "None" then
			gui.Enabled = false
			fade(false, 0.5)
		end
	end)

	RunService.RenderStepped:Connect(function()
		if not Place.inTutorial then
			return
		end
		updateArrow()
		for number, dot in dots do
			dot.BackgroundColor3 = if number < index then Ui.GREEN elseif number == index then Ui.PINK else Ui.GREY
			dot.BackgroundTransparency = if number > index then 0.6 else 0
		end
		local touch, keyboard = Ui.isTouch(), Ui.isKeyboard()
		quitButton.Text = "PASSER LE TUTORIEL" .. (if keyboard then ` [{nameOf(QUIT_KEY)}]` else "")
		nextButton.Text = "ÉTAPE SUIVANTE" .. (if keyboard then ` [{nameOf(NEXT_KEY)}]` else "")
		nextButton.Visible = lesson ~= nil and os.clock() - shownAt > Config.Tutorial.HelpTime
		if not lesson then
			return
		end
		local help = HELP[lesson.Id]
		title.Text = lesson.Title .. (if lesson.Count then `  {hits}/{lesson.Count}` else "")
		chip.Text = Ui.upper(if touch then help.Touch elseif keyboard then help.Keys() else help.Gamepad)
		text.Text = help.Text
		if lesson.Move and not reported and MovementController.mode == lesson.Move then
			reported = true
			TutorialEvent:FireServer("Move", lesson.Move)
		end
	end)
	gui.Parent = playerGui
end

return TutorialHud
