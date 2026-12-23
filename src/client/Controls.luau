--!strict
-- Relie les touches aux actions. Les touches du clavier par défaut sont dans src/shared/PlayerSettings.luau ;
-- ici, il y a la manette. Les boutons du téléphone sont dans TouchButtons.luau.

local ContextActionService = game:GetService("ContextActionService")

local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local CombatController = require(script.Parent.CombatController)
local MovementController = require(script.Parent.MovementController)
local LobbyHud = require(script.Parent.LobbyHud)
local PartyHud = require(script.Parent.PartyHud)
local Scoreboard = require(script.Parent.Scoreboard)
local Spectator = require(script.Parent.Spectator)
local TouchButtons = require(script.Parent.TouchButtons)

type Binding = {
	Name: string,
	Gamepad: Enum.KeyCode?,
	Run: (pressed: boolean, input: InputObject) -> (),
}

local function onPress(run: () -> ()): (boolean, InputObject) -> ()
	return function(pressed)
		if pressed then
			run()
		end
	end
end

local function isUsed(key: string): boolean
	for _, used in ClientSettings.values.Keys do
		if used == key then
			return true
		end
	end
	return false
end

local BINDINGS: { Binding } = {
	{
		Name = "Poing",
		Gamepad = Enum.KeyCode.ButtonR2,
		Run = function(pressed)
			if CameraController.spectating then
				if pressed then
					Spectator.change(1)
				end
			elseif pressed then
				CombatController.pressPunch()
			else
				CombatController.releasePunch()
			end
		end,
	},
	{
		Name = "Garde",
		Gamepad = Enum.KeyCode.ButtonL2,
		Run = function(pressed)
			if CameraController.spectating and pressed then
				Spectator.change(-1)
				return
			end
			CombatController.setBlock(pressed)
		end,
	},
	{
		Name = "Kick",
		Gamepad = Enum.KeyCode.ButtonX,
		Run = onPress(CombatController.kick),
	},
	{
		Name = "Esquive",
		Gamepad = Enum.KeyCode.ButtonR1,
		Run = onPress(CombatController.dodge),
	},
	{
		Name = "Accroupi",
		Gamepad = Enum.KeyCode.ButtonB,
		Run = function(pressed)
			MovementController.setCrouch(pressed)
		end,
	},
	{
		-- Sur téléphone, le sprint est automatique.
		Name = "Sprint",
		Gamepad = Enum.KeyCode.ButtonL3,
		Run = function(pressed, input)
			if input.KeyCode == Enum.KeyCode.ButtonL3 then
				if pressed then
					MovementController.sprintHeld = not MovementController.sprintHeld
				end
			else
				MovementController.sprintHeld = pressed
			end
		end,
	},
	{
		Name = "Inspecter",
		Gamepad = Enum.KeyCode.ButtonL1,
		Run = onPress(CombatController.inspect),
	},
	{
		Name = "Groupe",
		Gamepad = Enum.KeyCode.DPadUp,
		Run = onPress(function()
			PartyHud.toggle()
		end),
	},
	{
		Name = "Jouer",
		Gamepad = Enum.KeyCode.ButtonY,
		Run = onPress(function()
			LobbyHud.togglePlay()
		end),
	},
	{
		Name = "Inventaire",
		Run = onPress(LobbyHud.toggleInventory),
	},
	{
		Name = "Boutique",
		Run = onPress(LobbyHud.toggleShop),
	},
	{
		Name = "Quetes",
		Run = onPress(LobbyHud.toggleQuests),
	},
	{
		Name = "Echanger",
		Run = onPress(LobbyHud.toggleTrade),
	},
	{
		-- Maintenu
		Name = "Tableau",
		Gamepad = Enum.KeyCode.DPadRight,
		Run = Scoreboard.hold,
	},
	{
		Name = "Training",
		Run = onPress(function()
			LobbyHud.toggleTraining()
		end),
	},
	{
		Name = "Touches",
		Run = onPress(function()
			LobbyHud.toggleHelp()
		end),
	},
}

local Controls = {}
local active = false

function Controls.start()
	active = true
	TouchButtons.setEnabled(true)
	for _, binding in BINDINGS do
		local inputs = { ClientSettings.inputOf(binding.Name) }
		if binding.Gamepad then
			table.insert(inputs, binding.Gamepad)
		end
		-- Ctrl sert aussi à s'accroupir, sauf si le joueur l'a donné à une autre action.
		if binding.Name == "Accroupi" and not isUsed("LeftControl") then
			table.insert(inputs, Enum.KeyCode.LeftControl)
		end
		-- Un cran au-dessus de la caméra de Roblox, qui utilise déjà I et O.
		local priority = Enum.ContextActionPriority.Default.Value
		if inputs[1].EnumType == Enum.KeyCode then
			priority += 1
		end
		ContextActionService:BindActionAtPriority(binding.Name, function(_, state, input)
			if state == Enum.UserInputState.Begin then
				binding.Run(true, input)
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				binding.Run(false, input)
			end
			return Enum.ContextActionResult.Sink
		end, false, priority, table.unpack(inputs))
	end
end

-- Coupe les touches et relâche celles qui étaient maintenues.
function Controls.stop()
	active = false
	TouchButtons.setEnabled(false)
	for _, binding in BINDINGS do
		ContextActionService:UnbindAction(binding.Name)
	end
	CombatController.cancelCharge()
	CombatController.setBlock(false)
	MovementController.setCrouch(false)
	MovementController.sprintHeld = false
	Scoreboard.hold(false)
end

function Controls.setup()
	for _, binding in BINDINGS do
		TouchButtons.connect(binding.Name, function(pressed: boolean, input: InputObject)
			if active or not pressed then
				binding.Run(pressed, input)
			end
		end)
	end
	Controls.start()
end

ClientSettings.onChanged(function()
	if active then
		Controls.stop()
		Controls.start()
	end
end)

return Controls
