-- À coller dans la barre de commandes de Studio, après avoir importé un .glb de tools/blender (exporter.py ou supporters.py)
-- dans ServerStorage sous le nom « ModelesBruts ». Range chaque modèle dans ReplicatedStorage.Modeles, à la place de l'ancien.
local brut = game.ServerStorage.ModelesBruts
local dossier = game.ReplicatedStorage:FindFirstChild("Modeles") or Instance.new("Folder")
dossier.Name = "Modeles"
local neufs = {}
local repere
for _, d in brut:GetDescendants() do
	if d:IsA("MeshPart") and d.Name == "Repere" then repere = d end
end
-- L'import tourne tout d'un demi-tour : on remet l'avant vers -z.
local origine = repere.CFrame * CFrame.Angles(0, math.pi, 0)
local compte = 0
for _, d in brut:GetDescendants() do
	local nom, matiere = string.match(d.Name, "^(%w+)__([%w_]+)$")
	if d:IsA("MeshPart") and nom then
		local modele = neufs[nom]
		if not modele then
			local vieux = dossier:FindFirstChild(nom)
			if vieux then vieux:Destroy() end
			modele = Instance.new("Model")
			modele.Name = nom
			modele.Parent = dossier
			neufs[nom] = modele
		end
		local piece = d:Clone()
		piece:ClearAllChildren()
		piece.Name = matiere
		-- Les supporters et l'oiseau ont leurs couleurs dans une image, les autres sont peints par Cosmetics.
		local palette = string.match(nom, "^Supporter") or nom == "Oiseau"
		if not palette then
			piece.TextureID = ""
		end
		piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery, piece.Massless = true, false, false, false, true
		piece.CollisionFidelity = Enum.CollisionFidelity.Box
		piece.Material = Enum.Material.SmoothPlastic
		piece.CastShadow = not (string.find(matiere, "Neon") or string.find(matiere, "Lueur"))
		piece.CFrame = origine:ToObjectSpace(d.CFrame)
		piece.Parent = modele
		compte += 1
	end
end
for _, modele in neufs do
	modele.WorldPivot = CFrame.new()
end
dossier.Parent = game.ReplicatedStorage
brut:Destroy()
return compte .. " pièces, " .. #dossier:GetChildren() .. " modèles"
