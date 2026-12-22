--!strict
-- Relie les touches aux actions. Les touches du clavier par défaut sont dans src/shared/PlayerSettings.luau ;
-- ici, il y a la manette et les boutons du téléphone.

local ContextActionService = game:GetService("ContextActionService")

local ClientSettings = require(script.Parent.ClientSettings)
local CombatController = require(script.Parent.CombatController)
local MovementController = require(script.Parent.MovementController)
local PartyHud = require(script.Parent.PartyHud)

type Binding = {
	Name: string,
	Gamepad: Enum.KeyCode,
	TouchTitle: string?,
	TouchPosition: UDim2?,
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
		TouchTitle = "Poing",
		TouchPosition = UDim2.new(1, -170, 1, -90),
		Run = function(pressed)
			if pressed then
				CombatController.pressPunch()
			else
				CombatController.releasePunch()
			end
		end,
	},
	{
		Name = "Garde",
		Gamepad = Enum.KeyCode.ButtonL2,
		TouchTitle = "Garde",
		TouchPosition = UDim2.new(1, -240, 1, -90),
		Run = function(pressed)
			CombatController.setBlock(pressed)
		end,
	},
	{
		Name = "Kick",
		Gamepad = Enum.KeyCode.ButtonX,
		TouchTitle = "Kick",
		TouchPosition = UDim2.new(1, -170, 1, -160),
		Run = onPress(CombatController.kick),
	},
	{
		Name = "Frontkick",
		Gamepad = Enum.KeyCode.ButtonY,
		TouchTitle = "Front",
		TouchPosition = UDim2.new(1, -100, 1, -190),
		Run = onPress(CombatController.frontKick),
	},
	{
		Name = "Esquive",
		Gamepad = Enum.KeyCode.ButtonR1,
		TouchTitle = "Esquive",
		TouchPosition = UDim2.new(1, -240, 1, -160),
		Run = onPress(CombatController.dodge),
	},
	{
		Name = "Accroupi",
		Gamepad = Enum.KeyCode.ButtonB,
		TouchTitle = "Glisse",
		TouchPosition = UDim2.new(1, -170, 1, -230),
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
		Name = "Groupe",
		Gamepad = Enum.KeyCode.DPadUp,
		Run = onPress(function()
			PartyHud.toggle()
		end),
	},
}

local Controls = {}
local active = false

function Controls.start()
	active = true
	for _, binding in BINDINGS do
		local inputs = { ClientSettings.inputOf(binding.Name), binding.Gamepad }
		-- Ctrl sert aussi à s'accroupir, sauf si le joueur l'a donné à une autre action.
		if binding.Name == "Accroupi" and not isUsed("LeftControl") then
			table.insert(inputs, Enum.KeyCode.LeftControl)
		end
		ContextActionService:BindAction(binding.Name, function(_, state, input)
			if state == Enum.UserInputState.Begin then
				binding.Run(true, input)
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				binding.Run(false, input)
			end
			return Enum.ContextActionResult.Sink
		end, binding.TouchTitle ~= nil, table.unpack(inputs))
		if binding.TouchTitle and binding.TouchPosition then
			ContextActionService:SetTitle(binding.Name, binding.TouchTitle)
			ContextActionService:SetPosition(binding.Name, binding.TouchPosition)
		end
	end
end

-- Coupe les touches et relâche celles qui étaient maintenues.
function Controls.stop()
	active = false
	for _, binding in BINDINGS do
		ContextActionService:UnbindAction(binding.Name)
	end
	CombatController.cancelCharge()
	CombatController.setBlock(false)
	MovementController.setCrouch(false)
	MovementController.sprintHeld = false
end

ClientSettings.onChanged(function()
	if active then
		Controls.stop()
		Controls.start()
	end
end)

return Controls
