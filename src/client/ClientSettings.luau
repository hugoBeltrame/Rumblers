--!strict
-- Les réglages actuels du joueur. Les autres scripts lisent `ClientSettings.values`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)

local PlayerSettingsEvent = ReplicatedStorage.Remotes.PlayerSettings

local KEY_NAMES: { [string]: string } = {
	MouseButton1 = "Clic gauche",
	MouseButton2 = "Clic droit",
	MouseButton3 = "Clic molette",
	LeftShift = "Maj",
	RightShift = "Maj droite",
	LeftControl = "Ctrl",
	RightControl = "Ctrl droite",
	LeftAlt = "Alt",
	CapsLock = "Verr. Maj",
}

local ClientSettings = {
	values = PlayerSettings.default(),
}

local listeners: { () -> () } = {}

function ClientSettings.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

function ClientSettings.apply()
	UserInputService.MouseDeltaSensitivity = ClientSettings.values.Sensitivity
	for _, listener in listeners do
		listener()
	end
end

-- Envoie les réglages au serveur, qui les vérifie et les sauvegarde.
function ClientSettings.save()
	PlayerSettingsEvent:FireServer(ClientSettings.values)
end

function ClientSettings.inputOf(action: string): any
	local key = ClientSettings.values.Keys[action]
	if string.find(key, "^MouseButton") then
		return (Enum.UserInputType :: any)[key]
	end
	return (Enum.KeyCode :: any)[key]
end

-- Le nom de la touche sur le vrai clavier du joueur : Q s'affiche « A » en AZERTY.
function ClientSettings.keyName(action: string): string
	local key = ClientSettings.values.Keys[action]
	if KEY_NAMES[key] then
		return KEY_NAMES[key]
	end
	local name = UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[key])
	return if name ~= "" then name else key
end

function ClientSettings.start()
	PlayerSettingsEvent.OnClientEvent:Connect(function(values: PlayerSettings.Values)
		ClientSettings.values = values
		ClientSettings.apply()
	end)
	ClientSettings.apply()
end

return ClientSettings
