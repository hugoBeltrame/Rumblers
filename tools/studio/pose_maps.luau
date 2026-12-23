-- Construit dans Studio les maps rangées par livraison.js (ServerStorage.Livraison). À coller dans la barre de commandes.
-- Remplace les anciennes : l'entraînement dans Workspace, les arènes dans ServerStorage.Arenes.
local HttpService = game:GetService("HttpService")

local COLORS = { Color = true, Color3 = true, TextColor3 = true }
local count = 0

local function value(name, raw)
	if typeof(raw) ~= "table" then
		return raw
	elseif name == "FontFace" then
		return Font.new(raw.family, Enum.FontWeight[raw.weight], Enum.FontStyle[raw.style])
	elseif raw.UDim2 then
		return UDim2.new(raw.UDim2[1][1], raw.UDim2[1][2], raw.UDim2[2][1], raw.UDim2[2][2])
	elseif COLORS[name] then
		return Color3.new(raw[1], raw[2], raw[3])
	elseif #raw == 12 then
		return CFrame.new(table.unpack(raw))
	end
	return Vector3.new(raw[1], raw[2], raw[3])
end

local function build(node, parent)
	local item = Instance.new(node.className)
	item.Name = node.name or node.className
	local properties = node.properties or {}
	if properties.Shape then
		item.Shape = properties.Shape -- avant la taille
	end
	for name, raw in properties do
		if name == "Tags" then
			for _, tag in raw do
				item:AddTag(tag)
			end
		elseif name == "Attributes" then
			for key, typed in raw do
				local _, inner = next(typed)
				item:SetAttribute(key, inner)
			end
		else
			item[name] = value(name, raw)
		end
	end
	count += 1
	if count % 400 == 0 then
		task.wait()
	end
	for _, child in node.children or {} do
		build(child, item)
	end
	item.Parent = parent
	return item
end

for _, folder in game.ServerStorage.Livraison:GetChildren() do
	if folder:IsA("Folder") then
		local pieces = {}
		for index = 1, #folder:GetChildren() do
			pieces[index] = folder[tostring(index)].Value
		end
		local node = HttpService:JSONDecode(table.concat(pieces))
		node.name = folder.Name
		local parent = if folder.Name == "Entrainement"
			then workspace
			elseif folder.Name == "Tutoriel" then game.ServerStorage
			else game.ServerStorage.Arenes
		local old = parent:FindFirstChild(folder.Name)
		build(node, parent)
		if old then
			old:Destroy()
		end
	end
end
print(count .. " éléments posés")
