-- À coller dans la barre de commandes de Studio, après avoir importé le .glb de tools/blender/exporter.py
-- dans ServerStorage sous le nom « ModelesBruts ». Range chaque modèle dans ReplicatedStorage.Modeles.
local brut = game.ServerStorage.ModelesBruts
local vieux = game.ReplicatedStorage:FindFirstChild("Modeles")
if vieux then vieux:Destroy() end
local dossier = Instance.new("Folder")
dossier.Name = "Modeles"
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
		local modele = dossier:FindFirstChild(nom)
		if not modele then
			modele = Instance.new("Model")
			modele.Name = nom
			modele.Parent = dossier
		end
		local piece = d:Clone()
		piece:ClearAllChildren()
		piece.Name = matiere
		piece.TextureID = ""
		piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery, piece.Massless = true, false, false, false, true
		piece.CollisionFidelity = Enum.CollisionFidelity.Box
		piece.Material = Enum.Material.SmoothPlastic
		piece.CastShadow = not (string.find(matiere, "Neon") or string.find(matiere, "Lueur"))
		piece.CFrame = origine:ToObjectSpace(d.CFrame)
		piece.Parent = modele
		compte += 1
	end
end
for _, modele in dossier:GetChildren() do
	modele.WorldPivot = CFrame.new()
end
dossier.Parent = game.ReplicatedStorage
brut:Destroy()
return compte .. " pièces, " .. #dossier:GetChildren() .. " modèles"
