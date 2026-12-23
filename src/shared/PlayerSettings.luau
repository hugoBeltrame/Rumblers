--!strict
-- Les réglages d'un joueur : valeurs par défaut, limites et touches. Rien de Roblox ici, pour pouvoir tester.
-- Le serveur passe tout ce qu'il reçoit par `sanitize` : on ne peut donc sauvegarder que des valeurs correctes.

export type Values = {
	Sensitivity: number,
	FieldOfView: number,
	Shake: number,
	Volume: number,
	Music: number,
	Lights: number,
	AutoSprint: boolean,
	Keys: { [string]: string }, -- action -> nom d'une touche (KeyCode) ou d'un bouton de souris
}

export type Range = { Name: string, Title: string, Default: number, Min: number, Max: number, Step: number }

local PlayerSettings = {}

PlayerSettings.Ranges = {
	{ Name = "Sensitivity", Title = "Sensibilité", Default = 1, Min = 0.1, Max = 4, Step = 0.1 },
	{ Name = "FieldOfView", Title = "Champ de vision", Default = 80, Min = 60, Max = 100, Step = 5 },
	{ Name = "Shake", Title = "Secousses (%)", Default = 100, Min = 0, Max = 100, Step = 10 },
	{ Name = "Volume", Title = "Volume (%)", Default = 100, Min = 0, Max = 100, Step = 10 },
	{ Name = "Music", Title = "Musique (%)", Default = 100, Min = 0, Max = 100, Step = 10 },
	{ Name = "Lights", Title = "Projecteurs et lasers (%)", Default = 100, Min = 0, Max = 100, Step = 10 },
} :: { Range }

-- Dans l'ordre d'affichage. Les noms sont ceux d'un clavier QWERTY, Roblox les traduit à l'écran.
PlayerSettings.Actions = {
	{ Name = "Poing", Key = "MouseButton1" },
	{ Name = "Garde", Key = "MouseButton2" },
	{ Name = "Kick", Key = "E" },
	{ Name = "Esquive", Key = "Q" },
	{ Name = "Accroupi", Key = "C" },
	{ Name = "Sprint", Key = "LeftShift" },
	{ Name = "Inspecter", Key = "F" },
	{ Name = "Groupe", Key = "G" },
	{ Name = "Jouer", Key = "J" },
	{ Name = "Inventaire", Key = "T" },
	{ Name = "Boutique", Key = "B" },
	{ Name = "Quetes", Key = "K" },
	{ Name = "Echanger", Key = "V" },
	{ Name = "Tableau", Key = "Tab" },
	{ Name = "Training", Key = "L" },
	{ Name = "Touches", Key = "H" },
}

local ALLOWED: { [string]: boolean } = {}
for letter in string.gmatch("B C E F G H I J K L M O Q R T U V X Z", "%a") do
	ALLOWED[letter] = true
end
-- Absentes exprès : W A S D et Espace (bouger), Y et N (invitations), P (réglages), Échap et / (Roblox).
-- stylua: ignore
for _, name in
	{
		"MouseButton1", "MouseButton2", "MouseButton3", "LeftShift", "LeftControl", "LeftAlt", "RightShift",
		"RightControl", "CapsLock", "Tab", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero",
	}
do
	ALLOWED[name] = true
end

function PlayerSettings.isAllowed(key: string): boolean
	return ALLOWED[key] == true
end

function PlayerSettings.default(): Values
	local values: any = { AutoSprint = true, Keys = {} }
	for _, range in PlayerSettings.Ranges do
		values[range.Name] = range.Default
	end
	for _, action in PlayerSettings.Actions do
		values.Keys[action.Name] = action.Key
	end
	return values
end

-- Arrondit au pas du réglage et reste entre les limites.
function PlayerSettings.clamp(range: Range, value: number): number
	local steps = math.round((value - range.Min) / range.Step)
	local rounded = math.round((range.Min + steps * range.Step) * 100) / 100
	return math.clamp(rounded, range.Min, range.Max)
end

function PlayerSettings.sanitize(raw: unknown): Values
	local values: any = PlayerSettings.default()
	if type(raw) ~= "table" then
		return values
	end
	local input = raw :: any
	for _, range in PlayerSettings.Ranges do
		local value = input[range.Name]
		-- value == value écarte NaN
		if type(value) == "number" and value == value then
			values[range.Name] = PlayerSettings.clamp(range, math.clamp(value, range.Min, range.Max))
		end
	end
	if type(input.AutoSprint) == "boolean" then
		values.AutoSprint = input.AutoSprint
	end
	if type(input.Keys) == "table" then
		local keys, used = {}, {}
		local new = {}
		for _, action in PlayerSettings.Actions do
			local key = input.Keys[action.Name]
			if key == nil then
				table.insert(new, action) -- action ajoutée au jeu depuis la dernière sauvegarde
				continue
			end
			if type(key) ~= "string" or not ALLOWED[key] or used[key] then
				return values -- touches incohérentes : on garde celles par défaut
			end
			keys[action.Name] = key
			used[key] = true
		end
		for _, action in new do
			local key = action.Key
			for free in ALLOWED do
				key = if used[key] then free else key
			end
			keys[action.Name] = key
			used[key] = true
		end
		values.Keys = keys
	end
	return values
end

-- Donne une touche à une action. Si une autre action l'utilisait, les deux échangent leurs touches.
function PlayerSettings.rebind(keys: { [string]: string }, action: string, key: string): boolean
	if not ALLOWED[key] or not keys[action] then
		return false
	end
	for other, used in keys do
		if used == key then
			keys[other] = keys[action]
		end
	end
	keys[action] = key
	return true
end

return PlayerSettings
