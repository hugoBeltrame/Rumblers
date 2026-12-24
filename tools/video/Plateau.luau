-- Tournage des vidéos 10 à 14 : tout se passe sur un plateau dans le vide (pas besoin des maps).
-- 1. Edit : mettre ce module dans ReplicatedStorage.TikKitTemp, régler l'écran « Tiktok » (voir LISEZMOI.md), lancer Play.
-- 2. Serveur : créer « ActeurModele » (Scenes15s.luau, bloc 1, sans les maps).
-- 3. Client : K = require(TikKitTemp) ; K.lumiere() ; K.prepare.v10() ; K.charge() ; K.essais("v10", { 1, 4 }) ; K.filme("v10", 0, 310, 2)
--    Pour v14, lancer K.enregistre() après K.charge().
-- 4. À la fin : supprimer TikKitTemp et l'écran « Tiktok ».
local K = {} _G.K = K
local RS = game:GetService("RunService") local CS = game:GetService("CaptureService") local LP = game.Players.LocalPlayer
local Ids = require(game.ReplicatedStorage.Shared.AnimationIds)
K.H = 3 -- hauteur de la racine
K.BLEU, K.JAUNE = Color3.fromRGB(35, 125, 255), Color3.fromRGB(255, 215, 35)
local loops = { Idle = 1, Walk = 1, Run = 1, WallRunLeft = 1, WallRunRight = 1, Slide = 1, Zipline = 1 }
function K.acteur(color, gants)
	local m = game.ReplicatedStorage.ActeurModele:Clone()
	m.Name = "Acteur"
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.Color = color p.CanCollide = false p.CanQuery = false if p:IsA("MeshPart") then pcall(function() p.TextureID = "" end) end end end
	m.HumanoidRootPart.Anchored = true m.HumanoidRootPart.Transparency = 1
	m.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None m.Humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	m:SetAttribute("Gants", gants)
	m:PivotTo(CFrame.new(-6000, -500, 0))
	m.Parent = workspace
	return { m = m, tr = {}, an = m.Humanoid.Animator, col = color }
end
function K.track(a, n)
	local t = a.tr[n]
	if not t then
		local x = Instance.new("Animation") x.AnimationId = "rbxassetid://" .. Ids[n]
		t = a.an:LoadAnimation(x) t.Looped = true a.tr[n] = t
		t.Priority = if loops[n] then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action2
	end
	return t
end
-- pose exacte : anims = { Nom = part de l'animation (0 a 1) } ou { Nom = {secondes} } pour une boucle
function K.pose(a, cf, anims)
	a.m.HumanoidRootPart.CFrame = cf
	for n, t in a.tr do if anims[n] == nil and t.IsPlaying then t:Stop(0) end end
	for n, v in anims do
		local t = K.track(a, n)
		if not t.IsPlaying then t:Play(0, 1, 0) end
		t:AdjustSpeed(0)
		local L = math.max(t.Length, 0.05)
		t.TimePosition = if type(v) == "table" then v[1] % L else math.clamp(v, 0, 0.985) * L
	end
end
function K.loin(a) a.m:PivotTo(CFrame.new(-6000, -500, 0)) end
-- effets
K.fx = Instance.new("Folder") K.fx.Name = "FxFilm" K.fx.Parent = workspace
local pool = {}
local function piece(i)
	if not pool[i] then
		local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CastShadow = false p.Material = Enum.Material.Neon p.Parent = K.fx
		local s = Instance.new("SpecialMesh") s.MeshType = Enum.MeshType.Sphere s.Parent = p
		pool[i] = p
	end
	return pool[i]
end
local used = 0
function K.fxDebut() used = 0 end
function K.fxFin() for i = used + 1, #pool do pool[i].CFrame = CFrame.new(-6000, -800, 0) end end
function K.eclat(pos, t, col, force) -- t en secondes depuis l'impact
	if t < 0 or t > 0.45 then return end
	local k = t / 0.45 force = force or 1
	local rnd = Random.new(7)
	for i = 1, 16 do
		used += 1
		local p = piece(used)
		local d = rnd:NextUnitVector()
		local r = (1 + 6 * (1 - (1 - k) ^ 3)) * rnd:NextNumber(0.6, 1.1) * force
		p.Color = if i % 2 == 0 then Color3.new(1, 1, 1) else (col or Color3.fromRGB(255, 235, 60))
		p.Size = Vector3.new(0.28, 0.28, 1.5 * (1 - k) + 0.05) * force
		p.CFrame = CFrame.lookAt(pos + d * r, pos + d * (r + 1)) p.Transparency = k * 0.4
	end
	used += 1
	local b = piece(used) b.Color = Color3.fromRGB(255, 250, 220) b.Size = Vector3.one * (1 + 5 * k) * force b.Transparency = 0.25 + 0.75 * math.min(1, k * 2.2) b.CFrame = CFrame.new(pos)
end
K.dalle = {}
function K.fissure(pos, t, col)
	for i = 1, 11 do
		local p = K.dalle[i]
		if not p then p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CastShadow = false p.Parent = K.fx K.dalle[i] = p end
		if t < 0 then p.CFrame = CFrame.new(-6000, -800, 0) continue end
		local k = math.min(1, t / 0.12)
		local a = i / 10 * 2 * math.pi + (i % 3) * 0.2
		if i <= 10 then
			local L = (5 + (i * 7 % 4)) * k
			p.Size = Vector3.new(0.35, 0.06, math.max(0.1, L)) p.Color = Color3.fromRGB(25, 25, 32) p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(pos + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -L / 2)
		else
			local r = 3 + 22 * (1 - (1 - math.min(1, t / 0.4)) ^ 2)
			p.Shape = Enum.PartType.Cylinder p.Size = Vector3.new(0.08, r, r) p.Material = Enum.Material.Neon p.Color = col or Color3.new(1, 1, 1) p.Transparency = math.min(1, 0.35 + t / 0.45)
			p.CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
end
-- mot en 3D, derriere les combattants
function K.mot()
	local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CastShadow = false p.Transparency = 1 p.Size = Vector3.new(24, 8, 0.1) p.Parent = K.fx
	local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud g.PixelsPerStud = 50 g.LightInfluence = 0 g.Brightness = 1.6 g.Parent = p
	local l = Instance.new("TextLabel") l.BackgroundTransparency = 1 l.Size = UDim2.fromScale(1, 1) l.TextScaled = true l.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy) l.TextColor3 = Color3.new(1, 1, 1) l.Parent = g
	return { p = p, l = l, g = g }
end
K.m1 = K.mot()
-- mot vu en face de la camera de base ; largeur en studs
function K.ecris(m, txt, cam, dist, haut, large, col)
	m.l.Text = txt m.l.TextColor3 = col or Color3.new(1, 1, 1)
	m.p.Size = Vector3.new(large, large * 0.6, 0.1)
	m.p.CFrame = cam * CFrame.new(0, 0, -dist) + Vector3.new(0, haut, 0)
end
function K.cache(m) m.p.CFrame = CFrame.new(-6000, -800, 0) end
-- lieux
K.lieux = {}
local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include
function K.cherche()
	for k = 1, 8 do
		local ar = workspace:FindFirstChild("Scene" .. k)
		local sol = ar.Sol rp.FilterDescendantsInstances = { ar }
		local y = sol.Position.Y + sol.Size.Y / 2
		local op = OverlapParams.new() op.FilterType = Enum.RaycastFilterType.Include op.FilterDescendantsInstances = { ar }
		local best, bs = nil, 1e9
		local wall
		for x = -90, 90, 6 do for z = -90, 90, 6 do
			if math.abs(x) < sol.Size.X / 2 - 8 and math.abs(z) < sol.Size.Z / 2 - 8 then
				local c = Vector3.new(sol.Position.X + x, y, sol.Position.Z + z)
				local parts = workspace:GetPartBoundsInBox(CFrame.new(c + Vector3.new(0, 6, 0)), Vector3.new(24, 11, 24), op)
				local n = 0 for _, p in parts do if p ~= sol then n += 1 end end
				local d = Vector2.new(x, z).Magnitude
				if n * 40 + d < bs then best, bs = c, n * 40 + d end
			end
		end task.wait() end
		K.lieux[k] = { p = best, score = bs, sol = sol, y = y, ar = ar }
	end
end
-- camera et rendu
K.fov = 64
local lp = Instance.new("Part") lp.Anchored = true lp.CanCollide = false lp.CanQuery = false lp.Transparency = 1 lp.Size = Vector3.one lp.Parent = K.fx
local li = Instance.new("PointLight") li.Range = 45 li.Brightness = 0.35 li.Color = Color3.new(1, 0.97, 0.92) li.Shadows = false li.Parent = lp K.light = li
RS:BindToRenderStep("KCam", 100000, function()
	if K.cam then local c = workspace.CurrentCamera c.CameraType = Enum.CameraType.Scriptable c.CFrame = K.cam c.FieldOfView = K.fov lp.CFrame = K.cam * CFrame.new(-6, 7, 0) end
end)
function K.menage()
	for _, g in LP.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g:Destroy() end end
	pcall(function() game.StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
	for _, e in game.Lighting:GetChildren() do if e:IsA("BlurEffect") then e:Destroy() end end
	game.Lighting.Ambient = Color3.fromRGB(80, 80, 95)
end
function K.secoue(cam, t, force) -- t secondes apres l'impact
	if t < 0 or t > 0.35 then return cam end
	local g = (1 - t / 0.35) ^ 2 * (force or 1)
	return cam * CFrame.Angles(math.rad(math.noise(t * 40, 1) * 5 * g), math.rad(math.noise(t * 40, 5) * 5 * g), math.rad(math.noise(t * 40, 9) * 7 * g))
end
function K.snap()
	local id CS:CaptureScreenshot(function(x) id = x end)
	local d = os.clock() + 8 while not id and os.clock() < d do task.wait() end return id
end
function K.dessine(f, frame) K.fxDebut() f(frame) K.fxFin() end
function K.filme(f, a, b, pas)
	K.done, K.fail, K.state = 0, 0, "tourne"
	task.spawn(function()
		local ok, e = pcall(function()
			for i = a, b, pas or 1 do
				K.dessine(f, i) task.wait() task.wait()
				if not K.snap() then K.fail += 1 end
				K.done += 1
			end
		end)
		K.state = if ok then "fini" else tostring(e)
	end)
end
K.H = 3.19
local function lerp(a, b, t) return a + (b - a) * t end
local function ease(t) t = math.clamp(t, 0, 1) return 1 - (1 - t) ^ 3 end
K.lerp, K.ease = lerp, ease
-- temps d'une attaque : rapide jusqu'au coup, puis ralenti
local function att(u, ui, hit) return if u < ui then hit * (u / ui) ^ 1.3 else hit + (0.95 - hit) * ((u - ui) / (1 - ui)) ^ 1.2 * 0.8 end
K.att = att
local X = Vector3.xAxis
local function droite(p) return CFrame.lookAt(p + Vector3.new(0, K.H, 0), p + Vector3.new(1, K.H, 0)) end
local function gauche(p) return CFrame.lookAt(p + Vector3.new(0, K.H, 0), p + Vector3.new(-1, K.H, 0)) end
K.droite, K.gauche = droite, gauche
function K.range(sauf)
	for _, l in { K.heros, K.mechants } do for _, a in l do if not sauf[a] then K.loin(a) end end end
end
function K.camCote(P, az, d, h, vise)
	local a = math.rad(az) local t = P + Vector3.new(0, vise or 3.1, 0)
	return CFrame.lookAt(t + Vector3.new(math.cos(a) * d, h or 0, math.sin(a) * d), t)
end
local S = 60 / 110
K.coups = {
	{ "PUNCH", function(P, u, h, m)
		local ui = 0.32
		K.pose(h, droite(P + X * (-2.1 + 0.6 * ease(u * 2))), { Idle = { 0.1 }, Punch1 = att(u, ui, 0.3) })
		K.pose(m, gauche(P + X * (1.7 + (if u > ui then 0.8 * ease((u - ui) * 2) else 0))), if u < ui then { Idle = { 0.4 } } else { Idle = { 0.4 }, HitHeavy = (u - ui) * 0.8 })
		return ui, P + Vector3.new(1.1, 4.3, 0)
	end },
	{ "COMBO", function(P, u, h, m)
		local v, n = (u * 2) % 1, if u < 0.5 then "Punch2" else "Punch4"
		local ui = 0.4
		K.pose(h, droite(P + X * (-2 + 0.8 * u)), { Idle = { 0.2 }, [n] = att(v, ui, 0.32) })
		local hit = v > ui
		K.pose(m, gauche(P + X * (1.8 + 1.2 * u)) + Vector3.new(0, if u > 0.7 then 1.6 * ease((u - 0.7) * 3) else 0, 0), if u < 0.2 then { Idle = { 0.4 } } elseif u < 0.7 then { Idle = { 0.4 }, HitLight = math.clamp(u - 0.2, 0, 0.5) * 1.5 } else { Knockback = (u - 0.7) })
		return if u < 0.5 then 0.2 else 0.7, P + Vector3.new(1.3, if u < 0.5 then 4.3 else 4.8, 0)
	end },
	{ "KICK", function(P, u, h, m)
		local ui = 0.34
		K.pose(h, droite(P + X * (-2.6 + 0.7 * ease(u * 2))), { Idle = { 0.1 }, FrontKick = att(u, ui, 0.33) })
		K.pose(m, gauche(P + X * (1.6 + (if u > ui then 4.5 * ease((u - ui) * 1.3) else 0))), if u < ui then { Idle = { 0.4 } } else { Knockback = (u - ui) * 0.8 })
		return ui, P + Vector3.new(1, 3.2, 0)
	end },
	{ "SLAM", function(P, u, h, m)
		local ui = 0.36
		if u < ui then K.pose(h, droite(P + X * lerp(-3, -0.4, u / ui) + Vector3.new(0, 9 * (1 - (u / ui) ^ 1.6), 0)), { GroundSlam = { 0.2 } }) K.pose(m, gauche(P + X * 1.6), { Idle = { 0.4 } })
		else K.pose(h, droite(P + X * -0.4), { Idle = { 0 }, GroundSlamLand = (u - ui) * 0.9 }) K.pose(m, gauche(P + X * (1.6 + 2.4 * ease((u - ui) * 1.5))), { KO = (u - ui) * 0.55 }) end
		K.fissure(P, (u - ui) * S, Color3.fromRGB(120, 220, 255))
		return ui, P + Vector3.new(0, 0.6, 0)
	end },
	{ "DODGE", function(P, u, h, m)
		K.pose(m, gauche(P + X * (2.2 - 1.6 * ease(u * 2))), { Idle = { 0.1 }, Punch3 = att(u, 0.35, 0.3) })
		K.pose(h, droite(P + X * (-0.8 - 2.6 * ease(u * 1.6))), { DodgeBack = u * 0.9 })
		return 9, P
	end },
	{ "BLOCK", function(P, u, h, m)
		local ui = 0.34
		K.pose(h, droite(P + X * (-1.6 - (if u > ui then 0.5 * ease((u - ui) * 3) else 0))), if u < ui then { Idle = { 0 }, BlockHold = { 0.2 } } else { Idle = { 0 }, BlockHit = (u - ui) * 0.9 })
		K.pose(m, gauche(P + X * (1.6 + (if u > ui then 0.9 * ease((u - ui) * 2) else 0))), if u < ui then { Idle = { 0.1 }, ChargedPunch = att(u, ui, 0.28) } else { Countered = (u - ui) * 0.5 })
		return ui, P + Vector3.new(-0.5, 4.2, 0), Color3.fromRGB(90, 200, 255)
	end },
	{ "SLIDE", function(P, u, h, m)
		K.pose(h, droite(P + X * (-9 + 18 * u)), { Slide = { u * S } }) K.loin(m)
		return 9, P, nil, P + X * (-8.6 + 18 * u)
	end },
	{ "WALL RUN", function(P, u, h, m)
		K.mur.CFrame = CFrame.new(P + Vector3.new(0, 9, -1.9))
		K.pose(h, droite(P + Vector3.new(-9 + 18 * u, 3 + 1.2 * math.sin(u * math.pi), 0)), { WallRunLeft = { u * S } }) K.loin(m)
		return 9, P, nil, P + Vector3.new(-8.6 + 18 * u, 3, 0)
	end },
}

-- ===== Plateau : un décor dans le vide, sans map =====
local V3, CFN, RGB = Vector3.new, CFrame.new, Color3.fromRGB
K.O = V3(-6000, 400, 0)
K.acteurs, K.fonctions, K.extra = {}, {}, {}
local PIX = { RGB(255, 60, 200), RGB(40, 230, 255), RGB(255, 240, 60) }
function K.bloc(size, pos, color, neon, parent)
	local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.Size = size p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic p.CastShadow = not neon
	p.CFrame = if typeof(pos) == "CFrame" then pos else CFN(pos) p.Parent = parent or K.decor return p
end
function K.image(id, size, cf)
	local p = K.bloc(V3(size, size, 0.1), cf, Color3.new(1, 1, 1)) p.Transparency = 1 p.CastShadow = false
	local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud g.PixelsPerStud = 50 g.LightInfluence = 0 g.Brightness = 1.4 g.Parent = p
	local i = Instance.new("ImageLabel") i.BackgroundTransparency = 1 i.Size = UDim2.fromScale(1, 1) i.Image = "rbxassetid://" .. id i.Parent = g
	return p
end
-- un mot fixe dans le décor, vu depuis +Z
function K.enseigne(txt, large, pos, col)
	local p = K.bloc(V3(large, large * 0.4, 0.1), pos, Color3.new(1, 1, 1)) p.Transparency = 1 p.CastShadow = false
	local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize g.CanvasSize = Vector2.new(1000, 400) g.LightInfluence = 0 g.Brightness = 1.6 g.Parent = p
	local l = Instance.new("TextLabel") l.BackgroundTransparency = 1 l.Size = UDim2.fromScale(1, 1) l.TextScaled = true l.Text = txt l.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy) l.TextColor3 = col or Color3.new(1, 1, 1) l.Parent = g
	local st = Instance.new("UIStroke") st.Thickness = 12 st.Color = RGB(12, 12, 22) st.Parent = l
	return p
end
do
	local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CastShadow = false p.Size = V3(1100, 1100, 1) p.Color = Color3.new() p.Parent = K.fx
	local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize g.CanvasSize = Vector2.new(200, 200) g.LightInfluence = 0 g.Brightness = 1 g.Parent = p
	local f = Instance.new("Frame") f.Size = UDim2.fromScale(1, 1) f.BorderSizePixel = 0 f.BackgroundColor3 = Color3.new(1, 1, 1) f.Parent = g
	local u = Instance.new("UIGradient") u.Rotation = 90 u.Parent = f
	K.toile, K.degrade = p, u
end
function K.fond(a, b) K.degrade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(0.36, a), ColorSequenceKeypoint.new(0.64, b), ColorSequenceKeypoint.new(1, b) }) end
-- petits cubes lumineux qui flottent, pour la profondeur
function K.poussiere(n, centre, boite, cols)
	local r = Random.new(3)
	for i = 1, n do
		local q = V3(r:NextNumber(-0.5, 0.5) * boite.X, r:NextNumber(-0.5, 0.5) * boite.Y, r:NextNumber(-0.5, 0.5) * boite.Z)
		K.bloc(Vector3.one * r:NextNumber(0.3, 1.3), CFN(centre + q) * CFrame.Angles(i, i * 2, 0), cols[i % #cols + 1], true)
	end
end
function K.raz()
	for _, a in K.acteurs do a.m:Destroy() end K.acteurs = {}
	if K.decor then K.decor:Destroy() end
	K.decor = Instance.new("Folder") K.decor.Name = "Decor" K.decor.Parent = workspace
	K.fissure(V3(), -1) K.fxDebut() K.fxFin() K.pixFin(0) K.fov = 64
end
local ANIMS = { "Idle", "Punch1", "Punch2", "Punch3", "Punch4", "FrontKick", "GroundSlam", "GroundSlamLand", "DodgeBack", "BlockHold", "BlockHit", "ChargedPunch", "Countered", "Run", "Inspect", "HitHeavy", "HitLight", "Knockback", "KO", "DoubleJump" }
function K.joueur(col, gants) local a = K.acteur(col, gants) table.insert(K.acteurs, a) return a end
function K.charge()
	for _, a in K.acteurs do for _, n in ANIMS do K.track(a, n) end end
	local d = os.clock() + 12
	repeat task.wait(0.2) local ok = true for _, a in K.acteurs do for _, t in a.tr do if t.Length == 0 then ok = false end end end until ok or os.clock() > d
end
-- cubes de l'effet « Pixels »
local pix, nPix = {}, 0
function K.pixDebut() nPix = 0 end
function K.pixFin(n) for i = (n or nPix) + 1, #pix do pix[i].CFrame = CFN(-6000, -800, 0) end end
function K.pixels(pos, t, force, n, duree) -- t en secondes depuis l'impact
	duree = duree or 0.6
	if t < 0 or t > duree then return end
	local k, r = t / duree, Random.new(11)
	for i = 1, n or 26 do
		nPix += 1
		local p = pix[nPix]
		if not p then p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CastShadow = false p.Material = Enum.Material.Neon p.Parent = K.fx pix[nPix] = p end
		local d = r:NextUnitVector() local dist = (0.6 + 5 * (1 - (1 - k) ^ 3)) * r:NextNumber(0.4, 1.15) * force
		p.Color = PIX[i % 3 + 1] p.Size = Vector3.one * math.max(0.03, r:NextNumber(0.3, 0.62) * (1 - k ^ 2)) * force ^ 0.5
		p.CFrame = CFN(pos + d * dist - V3(0, 5 * t * t * force, 0)) * CFrame.Angles(i + t * 5, i * 2, t * 4)
	end
end
-- part d'une attaque : départ, impact, fin
function K.coup(u, d, i, f) return if u < i then 0.3 * (math.clamp((u - d) / (i - d), 0, 1)) ^ 1.3 else 0.3 + 0.6 * math.min(1, (u - i) / (f - i)) end
local function lisse(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
K.lisse = lisse
local function vers(p, d) return CFrame.lookAt(p + V3(0, K.H, 0), p + V3(0, K.H, 0) + d) end
local Z = Vector3.zAxis
local S = 60 / 110 -- secondes par temps
K.B = S * 30
local LOGOS = { "92128920192407", "77338011911182", "124134550184334", "93642617587918", "124515357839314", "135623045597504", "128375205527551", "86048603203530" }
K.TIER = { RGB(200, 115, 60), RGB(165, 180, 210), RGB(250, 180, 40), RGB(60, 210, 200), RGB(70, 150, 255), RGB(180, 80, 255), RGB(255, 60, 70), RGB(255, 240, 190) }

-- ===== Vidéo 10 : la tour des rangs, en un seul plan =====
local FH = 14
K.prepare = {}
function K.prepare.v10()
	K.raz() K.fond(RGB(30, 12, 80), RGB(255, 90, 150))
	K.h, K.m = {}, {}
	local g = { "boxe_rouge", "laiton_acier", "laiton_or", "tactique_ruche", "cyber_rose", "punk_toxique", "punk_enfer", "premium_galaxie" }
	for i = 1, 8 do
		K.h[i], K.m[i] = K.joueur(K.BLEU, g[i]), K.joueur(K.JAUNE, "boxe_noire")
		local y, c = (i - 1) * FH, K.TIER[i]
		K.bloc(V3(26, 1.4, 13), K.O + V3(0, y - 0.7, 0), c:Lerp(RGB(30, 28, 60), 0.62))
		K.bloc(V3(26.2, 0.45, 0.4), K.O + V3(0, y - 0.35, 6.5), c, true)
		K.bloc(V3(26, FH, 1), K.O + V3(0, y + FH / 2 - 1, -7), c:Lerp(RGB(20, 18, 50), 0.72))
		for _, x in { -1, 1 } do K.bloc(V3(0.5, FH, 0.5), K.O + V3(x * 7.2, y + FH / 2 - 1, -6.2), c, true) end
		K.image(LOGOS[i], 9.5, K.O + V3(0, y + 7.4, -6))
	end
	K.poussiere(140, K.O + V3(0, 50, -10), V3(90, 150, 60), K.TIER)
end
local FRAPPES = { "Punch1", "FrontKick", "Punch4", "Punch2", "FrontKick", "Punch3", "Punch4", "ChargedPunch" }
function K.fonctions.v10(b)
	local v = math.max(0, b - 3) / 2 local i = math.min(8, math.floor(v + 1e-4) + 1) local u = if b < 3 then -1 else v - (i - 1)
	for j = 1, 8 do
		local F = K.O + V3(0, (j - 1) * FH, 0)
		if j ~= i then K.loin(K.h[j]) end
		if j > i and j < i + 3 then K.pose(K.m[j], K.gauche(F + X * 1.7), { Idle = { b * S } }) elseif j ~= i then K.loin(K.m[j]) end
	end
	local F = K.O + V3(0, (i - 1) * FH, 0)
	local h, m, ui = K.h[i], K.m[i], 0.25
	local monte = if i < 8 then lisse((u - 0.52) / 0.44) else 0
	if u < 0 then
		K.pose(h, K.droite(F + X * -2), { Idle = { b * S } }) K.pose(m, K.gauche(F + X * 1.7), { Idle = { b * S + 0.3 } })
	else
		if monte > 0 then
			local q = F + V3(-2 + 0, FH * monte + 2.5 * math.sin(monte * math.pi), 9.5 * math.sin(monte * math.pi))
			if monte > 0.5 then K.loin(h) h = K.h[i + 1] end
			K.pose(h, K.droite(q), { DoubleJump = (u - 0.52) / 0.6 })
			if monte > 0.5 then K.eclat(q + V3(0, 3, 0), (u - 0.74) * 2 * S, K.TIER[i + 1], 0.9) end
		else K.pose(h, K.droite(F + X * -2), { Idle = { b * S }, [FRAPPES[i]] = K.coup(u, 0, ui, 0.6) }) end
		if u < ui then K.pose(m, K.gauche(F + X * 1.7), { Idle = { b * S + 0.3 } })
		else
			local t = (u - ui) * 2 * S
			K.pose(m, K.gauche(F + V3(1.7 + 26 * t, 13 * t - 22 * t * t, 5 * t)) * CFrame.Angles(t * 7, 0, t * 5), { Knockback = 0.35 })
			if t > 1.3 then K.loin(m) end
		end
		K.eclat(F + V3(1.2, 4.2, 0.6), (u - ui) * 2 * S, K.TIER[i], if i == 8 then 1.8 else 1.1)
	end
	local y = (i - 1) * FH + FH * monte
	local t = K.O + V3(0.4, y + 5.4, 0)
	local a = math.rad(90 + 13 * math.sin(math.max(0, b - 3) * 0.42))
	local d = if b < 3 then 23 - 2 * b / 3 else 21
	if i == 8 and u > 0.4 then d += 9 * lisse((u - 0.4) / 0.6) end
	K.cam = K.secoue(CFrame.lookAt(t + V3(math.cos(a) * d, 1.5, math.sin(a) * d), t), (u - ui) * 2 * S, 0.8)
end

-- ===== Vidéo 11 : un seul coup de poing, douze adversaires =====
local N, PAS = 12, 6
local T = { 1.6 }
for k = 1, N do T[k + 1] = T[k] + 0.95 - 0.052 * (k - 1) end
K.T = T
function K.prepare.v11()
	K.raz() K.fond(RGB(10, 20, 70), RGB(60, 210, 255))
	K.h = { K.joueur(K.BLEU, "beta_gants") } K.m = {}
	for k = 1, N + 1 do K.m[k] = K.joueur(K.JAUNE, "boxe_noire") end
	K.m[N + 1].m:ScaleTo(2.7)
	K.bloc(V3(150, 1.4, 11), K.O + V3(50, -0.7, 0), RGB(48, 44, 110))
	for _, z in { -5.5, 5.5 } do K.bloc(V3(150, 0.5, 0.5), K.O + V3(50, 0.05, z), PIX[1], true) end
	for k = 0, 25 do K.bloc(V3(0.18, 0.06, 11), K.O + V3(k * 6 - 25, 0.02, 0), RGB(90, 84, 190), true) end
	K.poussiere(150, K.O + V3(50, 6, -34), V3(190, 60, 40), PIX)
end
local function avance(c)
	local xk = function(k) return 4 + (k - 1) * PAS end
	if c <= T[1] then return xk(1) - 2 * (1 - c / T[1]) end
	for k = 1, N do if c < T[k + 1] then return xk(k) + PAS * (c - T[k]) / (T[k + 1] - T[k]) end end
	return xk(N + 1)
end
function K.fonctions.v11(b)
	local h = K.h[1]
	if b < 3 then
		for _, m in K.m do K.loin(m) end
		local P, u = K.O + V3(-12, 0, 0), b / 3
		K.pose(h, vers(P, Z), { Idle = { b * S }, Inspect = 0.1 + 0.8 * u })
		local a, t = math.rad(K.lerp(112, 70, u)), P + V3(0, 3.7, 0.9)
		K.cam, K.fov = CFrame.lookAt(t + V3(math.cos(a) * 6.3, 0.6, math.sin(a) * 6.3), t), 60
		return
	end
	local c = b - 3
	K.pose(h, K.droite(K.O + V3(1.1 + 0.7 * K.ease(c - T[1]), 0, 0)), { Idle = { b * S }, ChargedPunch = K.coup(c, 0.2, T[1], T[1] + 2) })
	for k = 1, N do
		local m, x, side = K.m[k], 4 + (k - 1) * PAS, if k % 2 == 0 then -1 else 1
		local q = c - T[k]
		if q < 0 then K.pose(m, K.gauche(K.O + X * x), { Idle = { b * S + k * 0.37 } })
		else
			local dt = T[k + 1] - T[k]
			if q < dt then
				local e = q / dt
				K.pose(m, K.gauche(K.O + V3(x + (PAS - 1.6) * e, 1.3 * math.sin(e * math.pi), 0)) * CFrame.Angles(-0.5 * e, 0, 0), { Knockback = 0.1 + 0.3 * e })
			else
				local t = (q - dt) * S
				K.pose(m, K.gauche(K.O + V3(x + PAS - 1.6 + 5 * t, 15 * t - 24 * t * t, side * 17 * t)) * CFrame.Angles(t * 8, t * 3, t * 6 * side), { Knockback = 0.4 })
				if t > 1.4 then K.loin(m) end
			end
		end
		K.eclat(K.O + V3(x - 0.7, 4, 0), q * S, PIX[k % 3 + 1], 1.1)
		if q > 0 then K.pixels(K.O + V3(x - 0.7, 4, 0), q * S, 0.9, 10) end
	end
	-- le géant : touché, il tient... puis il tombe comme une planche
	local G, q, xg = K.m[N + 1], c - T[N + 1], 4 + N * PAS + 2
	local theta = if q < 0 then 0 elseif q < 1.7 then math.rad(9 * math.sin(q * 5.5) * q / 1.7) else math.rad(90) * math.clamp((q - 1.7) / 0.75, 0, 1) ^ 2.2
	K.pose(G, CFN(K.O + V3(xg, 0.4 * math.sin(math.min(theta, 1.57)) * 2, 0)) * CFrame.Angles(0, 0, -theta) * CFN(0, K.H * 2.7, 0) * CFrame.Angles(0, math.rad(90), 0), if q < 0 then { Idle = { b * S } } else { Idle = { 0.1 } })
	if q > 0 then K.eclat(K.O + V3(xg - 2, 7, 0), q * S, PIX[1], 1.6) end
	local chute = (q - 2.45) * S
	if chute > 0 then K.fissure(K.O + V3(xg + 8, 0, 0), chute, PIX[2]) K.pixels(K.O + V3(xg + 8, 1, 0), chute, 3.4, 60, 1.1) else K.fissure(V3(), -1) end
	local x = avance(c)
	local recul = lisse((c - T[N]) / 1.3)
	local a, d = math.rad(K.lerp(112, 78, lisse(c / 9))), 14 + 11 * recul
	local t = K.O + V3(x + 1 + 4 * recul, 3.6 + 3.6 * recul, 0)
	K.cam = CFrame.lookAt(t + V3(math.cos(a) * d, 1.6, math.sin(a) * d), t)
	local der = 0 for k = 1, N + 1 do if c >= T[k] then der = T[k] end end
	if der > 0 then K.cam = K.secoue(K.cam, (c - der) * S, if der == T[N + 1] then 1.2 else 0.45) end
	if chute > 0 then K.cam = K.secoue(K.cam, chute, 2.2) end
	-- on recule avant d'arriver au géant
	local place = lisse((c - T[N] + 2) / 2) * (1 - recul)
	K.cam *= CFN(0, 0.4 + 2 * place, 2.5 + 8 * place)
	K.fov = 66
end

-- ===== Vidéo 12 : le temps s'arrête, la caméra traverse le combat =====
local PAIRES = { { 1, 0.32, "NO GUNS" }, { 3, 0.34, "JUST FISTS" }, { 6, 0.34, "8 MAPS" }, { 2, 0.7, "45 GLOVES" }, { 4, 0.36, "RANKED" }, { 3, 0.34, "FREE" } }
local GAP = 17
function K.prepare.v12()
	K.raz() K.fond(RGB(60, 10, 90), RGB(255, 120, 90))
	K.h, K.m = {}, {}
	local g = { "boxe_rouge", "cyber_rose", "tactique_ruche", "laiton_or", "punk_enfer", "premium_galaxie" }
	for i = 1, 6 do K.h[i], K.m[i] = K.joueur(K.BLEU, g[i]), K.joueur(K.JAUNE, "boxe_noire") end
	K.h[7] = K.joueur(K.BLEU, "beta_gants")
	K.bloc(V3(26, 1.4, 170), K.O + V3(0, -0.7, -50), RGB(70, 40, 110))
	for _, x in { -13, 13 } do K.bloc(V3(0.5, 0.5, 170), K.O + V3(x, 0.05, -50), RGB(255, 200, 60), true) end
	for k = 0, 9 do K.bloc(V3(26, 0.06, 0.2), K.O + V3(0, 0.02, 20 - k * 17), RGB(190, 90, 220), true) end
	for i, p in PAIRES do
		local side = if i % 2 == 1 then 1 else -1
		K.enseigne(p[3], 9, K.O + V3(side * 3, 9.2, -GAP * i - 3), if i == 6 then RGB(255, 225, 60) else nil)
	end
	K.titre = K.enseigne("BETA TESTER", 6.4, K.O + V3(0, 7.6, 14), RGB(90, 235, 255))
	K.poussiere(160, K.O + V3(0, 10, -60), V3(80, 40, 200), { RGB(255, 200, 60), RGB(255, 90, 180), RGB(120, 90, 255) })
	-- rien devant les mots ni sur le passage de la caméra
	for _, p in K.decor:GetChildren() do
		local r = p.Position - K.O
		if p.Size.X < 1.4 and p.Size.X == p.Size.Y and p.Size.Y == p.Size.Z and math.abs(r.X) < 12 and r.Y < 15 then p.CFrame += V3(if r.X > 0 then 14 else -14, 0, 0) end
	end
end
function K.fonctions.v12(b)
	local h = K.h[7]
	if b < 3 then
		for i = 1, 6 do K.loin(K.h[i]) K.loin(K.m[i]) end
		K.pose(h, vers(K.O + V3(0, 0, 14), Z), { Idle = { b * S }, ChargedPunch = if b < 1 then 0.05 else K.coup(b, 1, 2, 3.6) })
		K.titre.CFrame = CFN(K.O + V3(0, 7.7 + 0.15 * math.sin(b * 3), 14))
		K.eclat(K.O + V3(0.6, 4, 17), (b - 2) * S, RGB(90, 235, 255), 0.7)
		local t = K.O + V3(0, 5, 14) local a = math.rad(90 + 12 * (b / 3 - 0.5))
		K.cam = K.secoue(CFrame.lookAt(t + V3(math.cos(a) * 12, -0.4, math.sin(a) * 12), t), (b - 2) * S, 0.8)
		return
	end
	K.loin(h) K.titre.CFrame = CFN(-6000, -800, 0)
	for i, p in PAIRES do
		local side, ui = if i % 2 == 1 then 1 else -1, p[2]
		local u = if b < 4 then ui * (b - 3) else ui + 0.05 + math.max(0, b - 14) * 0.3
		local P = K.O + V3(side * 3.6, 0, -GAP * i)
		if p[1] ~= 4 then K.dalleGarde = true end
		local _, pos, col = K.coups[p[1]][2](P, u, K.h[i], K.m[i])
		K.eclat(pos or P, if b < 4 then -1 else 0.09 + math.max(0, b - 14) * S, col, 1.1)
	end
	local s = 0.35 + 5.9 * lisse((b - 3.6) / 10.6) * 0.4 + 5.9 * math.clamp((b - 3.6) / 10.6, 0, 1) * 0.6
	local z = -GAP * s
	local t = K.O + V3(-math.cos(math.pi * s) * 3.1, 5.2, z)
	local e = K.O + V3(4.6 * math.cos(math.pi * (s - 0.853)), 3.6 + 1.4 * math.sin(s * 2.1), z + 14.5) -- passe à côté de chaque paire
	local cam = CFrame.lookAt(e, t) * CFrame.Angles(0, 0, math.rad(5) * math.sin(math.pi * s))
	if b > 14 then K.cam = K.secoue(cam, (b - 14) * S, 1.5) else K.cam = K.secoue(cam, (b - 4) * S, 1.2) end
	K.fov = 74
end

-- ===== Vidéo 13 : débutant en haut, pro en bas =====
function K.prepare.v13()
	K.raz() K.fond(RGB(20, 16, 50), RGB(20, 16, 50))
	K.h = { K.joueur(K.BLEU, "boxe_rouge"), K.joueur(K.BLEU, "beta_gants") } K.m = { K.joueur(K.JAUNE, "boxe_noire"), K.joueur(K.JAUNE, "boxe_noire") }
	for e, c in { { RGB(150, 146, 140), RGB(112, 108, 104), RGB(235, 235, 235) }, { RGB(70, 40, 150), RGB(40, 24, 104), PIX[1] } } do
		local y = if e == 1 then 15 else 0
		K.bloc(V3(40, 1.2, 13), K.O + V3(0, y - 0.6, 0), c[1]) K.bloc(V3(40, 0.5, 0.4), K.O + V3(0, y - 0.3, 6.6), c[3], true)
		K.bloc(V3(40, 14, 1), K.O + V3(0, y + 6.8, -7), c[2])
	end
	for k = -3, 3 do K.bloc(V3(0.3, 13.6, 0.3), K.O + V3(k * 5, 6.8, -6.4), PIX[(k + 3) % 3 + 1], true) end
	K.bloc(V3(40, 6, 1), K.O + V3(0, -4.2, 6), RGB(30, 18, 80))
end
local function envol(m, P, t, sens) -- part dans le décor
	K.pose(m, (if sens > 0 then K.gauche else K.droite)(P + V3(sens * 24 * t, math.max(0, 8 * t - 14 * t * t), 0)) * CFrame.Angles(-t * 5, 0, 0), { Knockback = 0.35 })
	if t > 0.7 then K.loin(m) end
end
function K.fonctions.v13(b)
	local n, p, mn, mp = K.h[1], K.h[2], K.m[1], K.m[2]
	local A, C = K.O + V3(0, 15, 0), K.O
	K.fissure(V3(), -1)
	if b < 3 then
		K.loin(n) K.loin(mn)
		local v = b / 1.5 local i, u = math.floor(v), v % 1
		K.pose(p, K.droite(C + X * -1.8), { Idle = { b * S }, [if i == 0 then "Punch1" else "Punch4"] = K.coup(u, 0, 0.35, 0.9) })
		K.pose(mp, K.gauche(C + X * (1.7 + (if u > 0.35 then 0.7 * K.ease((u - 0.35) * 3) else 0))), if u < 0.35 then { Idle = { 0.4 } } else { Idle = { 0.4 }, HitHeavy = (u - 0.35) * 0.9 })
		local q = (u - 0.35) * 1.5 * S
		K.pixels(C + V3(1, 4.3, 0.6), q, 1.1, 40, 0.5) K.eclat(C + V3(1, 4.3, 0.4), q, PIX[1], 0.8)
		local t = C + V3(0.2, 4.4, 0)
		K.cam, K.fov = K.secoue(CFrame.lookAt(t + V3(1.5 - b, 0.2, 11.5), t), q, 1), 58
		return
	end
	local r, u = math.floor((b - 3) / 3 + 1e-4) + 1, ((b - 3) / 3) % 1
	local L = 3 * S
	local shake = -1
	if r == 1 then
		local f = if u < 0.45 then "Punch1" else "Punch2" local w = if u < 0.45 then u else u - 0.42
		K.pose(n, K.droite(A + X * -2), { Idle = { b * S }, [f] = K.coup(w, 0.05, 0.25, 0.42) })
		K.pose(mn, K.gauche(A + X * 1.7), if w < 0.25 then { Idle = { 0 }, BlockHold = { b * S } } else { Idle = { 0 }, BlockHit = (w - 0.25) * 2 })
		K.eclat(A + V3(0.7, 4.2, 0.4), (w - 0.25) * L, RGB(150, 210, 255), 0.35)
		local g = if u < 0.22 then { "Punch1", 0, 0.12, 0.22 } elseif u < 0.42 then { "Punch2", 0.22, 0.32, 0.42 } else { "Punch4", 0.42, 0.58, 0.95 }
		K.pose(p, K.droite(C + X * (-2.4 + 1.2 * math.min(u / 0.55, 1))), { Idle = { b * S }, [g[1]] = K.coup(u, g[2], g[3], g[4]) })
		if u < 0.58 then K.pose(mp, K.gauche(C + X * (1.5 + 1.2 * u)), if u < 0.12 then { Idle = { 0.4 } } else { Idle = { 0.4 }, HitLight = ((u - 0.12) % 0.2) * 3 }) else envol(mp, C + X * 2.3, (u - 0.58) * L, 1) end
		for _, t in { 0.12, 0.32, 0.58 } do K.pixels(C + V3(1.2, 4.3, 0.6), (u - t) * L, if t > 0.5 then 1.7 else 0.9, if t > 0.5 then 46 else 18, 0.5) K.eclat(C + V3(1.2, 4.3, 0.4), (u - t) * L, PIX[2], 0.9) end
		shake = (u - 0.58) * L
	elseif r == 2 then
		K.pose(mn, K.gauche(A + X * 1.8), { Idle = { b * S }, ChargedPunch = K.coup(u, 0.02, 0.38, 0.9) })
		if u < 0.38 then K.pose(n, K.droite(A + X * -1.6), { Idle = { b * S } }) else envol(n, A + X * -1.6, (u - 0.38) * L, -1) end
		K.eclat(A + V3(-0.9, 4.4, 0.4), (u - 0.38) * L, nil, 1)
		K.pose(mp, if u < 0.62 then K.gauche(C + X * (2 - 1.2 * K.ease(u * 2.5))) else K.gauche(C), { Idle = { 0 }, Punch3 = K.coup(u, 0.02, 0.28, 0.6) })
		if u > 0.62 then envol(mp, C + X * 0.9, (u - 0.62) * L, 1) end
		K.pose(p, K.droite(C + X * (if u < 0.45 then -1 - 2.4 * K.ease(u * 3) else -3.4 + 2 * K.ease((u - 0.45) * 5))), if u < 0.42 then { Idle = { 0 }, DodgeBack = u * 2 } else { Idle = { 0 }, FrontKick = K.coup(u, 0.42, 0.62, 0.95) })
		K.pixels(C + V3(0.7, 3.4, 0.6), (u - 0.62) * L, 1.6, 46, 0.5) K.eclat(C + V3(0.7, 3.4, 0.4), (u - 0.62) * L, PIX[3], 1)
		shake = (u - 0.62) * L
	elseif r == 3 then
		local k = math.min(1, u / 0.35)
		if u < 0.35 then K.pose(n, K.droite(A + V3(-3 + 1.6 * k, 7 * (1 - k ^ 1.7), 0)), { GroundSlam = { 0.2 } })
		elseif u < 0.72 then K.pose(n, K.droite(A + X * -1.4), { Idle = { 0 }, GroundSlamLand = math.min(0.35, (u - 0.35)) })
		else envol(n, A + X * -1.4, (u - 0.72) * L, -1) end
		K.pose(mn, K.gauche(A + X * (if u < 0.5 then 1 + 3 * K.ease(u * 3) else 4 - 3.4 * K.ease((u - 0.5) * 5))), if u < 0.5 then { Idle = { b * S } } else { Idle = { 0 }, FrontKick = K.coup(u, 0.5, 0.72, 1) })
		K.eclat(A + V3(-0.6, 3.4, 0.4), (u - 0.72) * L, nil, 0.9)
		if u < 0.35 then K.pose(p, K.droite(C + V3(-3.4 + 2.6 * k, 7.5 * (1 - k ^ 1.7), 0)), { GroundSlam = { 0.2 } }) K.pose(mp, K.gauche(C + X * 1.4), { Idle = { 0.4 } })
		else K.pose(p, K.droite(C + X * -0.8), { Idle = { 0 }, GroundSlamLand = (u - 0.35) * 0.9 }) K.pose(mp, K.gauche(C + X * (1.4 + 2.4 * K.ease((u - 0.35) * 2))), { KO = (u - 0.35) * 0.9 }) end
		K.fissure(C + X * -0.8, (u - 0.35) * L, PIX[2]) K.pixels(C + V3(-0.8, 0.8, 0), (u - 0.35) * L, 2.1, 60, 0.7)
		shake = (u - 0.35) * L
	else
		K.pose(n, K.gauche(A + X * -2.4), { KO = 0.97 })
		K.pose(mn, vers(A + X * 2.6, Z), { Idle = { b * S }, Inspect = 0.1 + 0.8 * u })
		if u < 0.5 then K.pose(p, K.droite(C + X * -1.8), { Idle = { b * S }, ChargedPunch = K.coup(u, 0, 0.34, 0.8) }) else K.pose(p, vers(C + X * -1.2, Z), { Idle = { b * S }, Inspect = 0.1 + 0.9 * (u - 0.5) }) end
		if u < 0.36 then K.pose(mp, K.gauche(C + X * 1.7), { Idle = { 0.4 } }) else K.loin(mp) end
		K.pixels(C + V3(1.8, 3.4, 0), (u - 0.35) * L, 2, 150, 1.1) K.eclat(C + V3(1.2, 4.2, 0.4), (u - 0.34) * L, PIX[1], 1.3)
		shake = (u - 0.34) * L
	end
	local t = K.O + V3(0, 11.5, 0)
	K.cam, K.fov = K.secoue(CFN(t + V3(0, 0, 31.5)), shake, 0.45), 51
end

-- ===== Vidéo 14 : choisis ton finisher. Chaque finisher est enregistré en vrai, puis rejoué image par image =====
K.FIN = { { "fin_beta", 0.1, 2.5 }, { "fin_trounoir", 0.15, 2.9 }, { "fin_requin", 0.15, 2.3 }, { "fin_ovni", 0.1, 2.9 }, { "fin_meteore", 0.05, 2 }, { "fin_poing", 0.1, 2.3 } }
local FONDS = { { RGB(20, 14, 50), RGB(120, 40, 160) }, { RGB(14, 6, 40), RGB(110, 20, 150) }, { RGB(8, 40, 100), RGB(30, 170, 230) }, { RGB(6, 40, 60), RGB(40, 170, 150) }, { RGB(60, 10, 20), RGB(255, 120, 40) }, { RGB(90, 60, 130), RGB(255, 210, 110) } }
function K.prepare.v14()
	K.raz()
	K.h, K.m = { K.joueur(K.BLEU, "beta_gants") }, { K.joueur(K.JAUNE, "boxe_noire") }
	K.bloc(V3(70, 1.4, 60), K.O + V3(0, -0.7, -8), RGB(62, 52, 120))
	for k = -5, 5 do K.bloc(V3(0.15, 0.05, 60), K.O + V3(k * 6, 0.01, -8), RGB(110, 90, 200), true) K.bloc(V3(70, 0.05, 0.15), K.O + V3(0, 0.01, -8 + k * 5.5), RGB(110, 90, 200), true) end
	K.poussiere(90, K.O + V3(0, 16, -40), V3(110, 50, 30), PIX)
end
function K.enregistre()
	local Fin = require(LP.PlayerScripts.Client.Finishers)
	K.rejeu = Instance.new("Folder") K.rejeu.Parent = K.decor
	K.pistes = {}
	local spot = K.O + V3(1.6, 2.7, 0)
	K.pose(K.m[1], K.gauche(K.O + X * 1.6), { KO = 0.12 }) task.wait(0.3)
	local tpl = K.m[1].m:Clone()
	for _, d in tpl:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true elseif d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") then d:Destroy() end end
	tpl.HumanoidRootPart:Destroy() tpl.PrimaryPart = nil tpl.WorldPivot = CFN(spot)
	K.loin(K.m[1])
	for i, f in K.FIN do
		local fx, on, t0, times = {}, true, os.clock(), {}
		local c1 = workspace.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") and not d:IsDescendantOf(K.decor) and not d:IsDescendantOf(K.fx) and (d.Position - spot).Magnitude < 160 then
				local ok, c = pcall(function() return d:Clone() end)
				if ok and c then for _, x in c:GetDescendants() do if x:IsA("BasePart") or x:IsA("JointInstance") or x:IsA("LuaSourceContainer") then x:Destroy() end end
					c.Anchored = true table.insert(fx, { p = d, c = c, start = #times + 1, C = {}, S = {}, X = {}, K = {} }) end
			end
		end)
		local c2 = RS.PreRender:Connect(function()
			table.insert(times, os.clock() - t0)
			for _, x in fx do if not x.fin then if x.p:IsDescendantOf(workspace) then table.insert(x.C, x.p.CFrame) table.insert(x.S, x.p.Size) table.insert(x.X, math.max(x.p.Transparency, x.p.LocalTransparencyModifier)) table.insert(x.K, x.p.Color) else x.fin = true end end end
		end)
		Fin.play(f[1], spot, nil, function() local b = tpl:Clone() return b end)
		task.wait(3.6) c1:Disconnect() c2:Disconnect()
		K.pistes[i] = { fx = fx, times = times }
		task.wait(0.4)
	end
	local o = {} for i, p in K.pistes do table.insert(o, K.FIN[i][1] .. " " .. #p.fx .. " pieces " .. #p.times .. " images") end
	return table.concat(o, "\n")
end
function K.rejoue(i, t)
	for j, p in K.pistes do
		if j ~= i then for _, x in p.fx do if x.c.Parent then x.c.Parent = nil end end end
	end
	local p = K.pistes[i] local n = 1
	while n < #p.times and p.times[n] < t do n += 1 end
	for _, x in p.fx do
		local k = n - x.start + 1
		if k >= 1 and x.C[k] then x.c.CFrame = x.C[k] x.c.Size = x.S[k] x.c.Transparency = x.X[k] x.c.Color = x.K[k] if not x.c.Parent then x.c.Parent = K.rejeu end
		elseif x.c.Parent then x.c.Parent = nil end
	end
end
function K.fonctions.v14(b)
	local i = math.min(6, math.floor(b / 3 + 1e-4) + 1) local u = b / 3 - (i - 1)
	K.fond(FONDS[i][1], FONDS[i][2])
	local f, h, m = K.FIN[i], K.h[1], K.m[1]
	local ui = 0.12
	K.pose(h, K.droite(K.O + X * -2.2), if u < 0.45 then { Idle = { 0 }, [FRAPPES[i]] = K.coup(u, 0, ui, 0.42) } else { Idle = { b * S } })
	if u < ui then K.rejoue(i, -1) K.pose(m, K.gauche(K.O + X * 1.6), { Idle = { 0.4 } })
	else K.loin(m) K.rejoue(i, K.lerp(f[2], f[3], (u - ui) / (1 - ui))) end
	K.eclat(K.O + V3(1, 4.2, 0.4), (u - ui) * 3 * S, nil, 0.8)
	local t = K.O + V3(0.4, 7.6, 0) local a = math.rad(K.lerp(100, 80, u)) local d = 23 - 1.5 * u
	K.cam, K.fov = K.secoue(CFrame.lookAt(t + V3(math.cos(a) * d, -1.4, math.sin(a) * d), t), (u - ui) * 3 * S, 0.7), 62
end

-- ===== Tournage =====
function K.lumiere()
	local L = game.Lighting
	L.ClockTime = 13.2 L.Brightness = 2.1 L.Ambient = RGB(150, 145, 175) L.OutdoorAmbient = RGB(150, 145, 175) L.FogEnd = 1e6
	K.light.Brightness = 0.1
	local ch = LP.Character ch.HumanoidRootPart.Anchored = true
	for _, d in ch:GetDescendants() do if d:IsA("BasePart") then d.Transparency = 1 d.CastShadow = false elseif d:IsA("Decal") then d.Transparency = 1 end end
	RS:BindToRenderStep("KToile", 100002, function() if K.cam then K.toile.CFrame = CFN((K.cam * CFN(0, 0, -420)).Position) * K.cam.Rotation end end)
end
function K.dessine(nom, b)
	K.fxDebut() K.pixDebut() K.fonctions[nom](b) K.fxFin() K.pixFin()
	local p = (K.cam * CFN(0, 0, -14)).Position
	if not K.der or (p - K.der).Magnitude > 22 then K.der = p LP.Character:PivotTo(CFN(p - V3(0, 6, 0))) return true end
end
-- images : numéros à 30 par seconde ; pas = 2 pour filmer une image sur deux
function K.filme(nom, a, b, pas)
	K.done, K.fail, K.state = 0, 0, "tourne"
	task.spawn(function()
		local ok, e = pcall(function()
			for i = a, b, pas or 1 do
				K.dessine(nom, i / K.B) task.wait() task.wait()
				if not K.snap() then K.fail += 1 end
				K.done += 1
			end
		end)
		K.state = if ok then "fini" else tostring(e)
	end)
end
function K.essais(nom, l) for _, b in l do if K.dessine(nom, b) then task.wait(1) end task.wait(0.15) K.snap() end end
K.menage()
return K
