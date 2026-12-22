--!strict
-- LES TOUCHES SONT ICI (clavier/souris, manette et boutons sur téléphone).

local ContextActionService = game:GetService("ContextActionService")

local CombatController = require(script.Parent.CombatController)
local MovementController = require(script.Parent.MovementController)

type Binding = {
	Name: string,
	Inputs: { any },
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

local BINDINGS: { Binding } = {
	{
		Name = "Poing",
		Inputs = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 },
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
		Inputs = { Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2 },
		TouchTitle = "Garde",
		TouchPosition = UDim2.new(1, -240, 1, -90),
		Run = function(pressed)
			CombatController.setBlock(pressed)
		end,
	},
	{
		Name = "Kick",
		Inputs = { Enum.KeyCode.E, Enum.KeyCode.ButtonX },
		TouchTitle = "Kick",
		TouchPosition = UDim2.new(1, -170, 1, -160),
		Run = onPress(CombatController.kick),
	},
	{
		Name = "Frontkick",
		Inputs = { Enum.KeyCode.F, Enum.KeyCode.ButtonY },
		TouchTitle = "Front",
		TouchPosition = UDim2.new(1, -100, 1, -190),
		Run = onPress(CombatController.frontKick),
	},
	{
		Name = "Esquive",
		Inputs = { Enum.KeyCode.Q, Enum.KeyCode.ButtonR1 },
		TouchTitle = "Esquive",
		TouchPosition = UDim2.new(1, -240, 1, -160),
		Run = onPress(CombatController.dodge),
	},
	{
		Name = "Accroupi",
		Inputs = { Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB },
		TouchTitle = "Glisse",
		TouchPosition = UDim2.new(1, -170, 1, -230),
		Run = function(pressed)
			MovementController.setCrouch(pressed)
		end,
	},
	{
		-- Sur téléphone, le sprint est automatique.
		Name = "Sprint",
		Inputs = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 },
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
}

local Controls = {}

function Controls.start()
	for _, binding in BINDINGS do
		ContextActionService:BindAction(binding.Name, function(_, state, input)
			if state == Enum.UserInputState.Begin then
				binding.Run(true, input)
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				binding.Run(false, input)
			end
			return Enum.ContextActionResult.Sink
		end, binding.TouchTitle ~= nil, table.unpack(binding.Inputs))
		if binding.TouchTitle and binding.TouchPosition then
			ContextActionService:SetTitle(binding.Name, binding.TouchTitle)
			ContextActionService:SetPosition(binding.Name, binding.TouchPosition)
		end
	end
end

return Controls
