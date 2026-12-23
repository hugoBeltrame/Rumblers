-- Tournage de la vidéo 9 (« ce jeu en 15 secondes »). À exécuter dans l ordre, en Play, avec l outil Roblox Studio.

-- ===== 1. SERVEUR : les maps et le personnage modèle =====
local names = { "Tours", "Colisee", "Pyramide", "Canyon", "Cube", "Labyrinthe", "Pont", "Diagonale" }
for k, n in names do
	local a = game.ServerStorage.Arenes[n]:Clone() a.Name = "Scene" .. k
	a:TranslateBy(Vector3.new(-6000, 0, 1200 * k)) a.Parent = workspace task.wait(0.2)
end
local d = Instance.new("HumanoidDescription")
local c = Color3.new(1, 1, 1)
d.HeadColor = c d.LeftArmColor = c d.RightArmColor = c d.LeftLegColor = c d.RightLegColor = c d.TorsoColor = c
local m = game.Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
m.Name = "ActeurModele"
for _, x in m:GetDescendants() do if x:IsA("Decal") or x:IsA("BodyColors") or x:IsA("LuaSourceContainer") then x:Destroy() end end
m.HumanoidRootPart.Anchored = true
if not m.Humanoid:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = m.Humanoid end
m.Parent = game.ReplicatedStorage
return m.HumanoidRootPart.Size.Y / 2 + m.Humanoid.HipHeight

-- ===== 2. CLIENT : acteurs, poses, effets, mots en 3D, caméra =====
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
K.menage() K.cherche()
local o = {} for k, l in K.lieux do table.insert(o, k .. " " .. tostring(l.p) .. " " .. l.score) end
return table.concat(o, "\n") .. "\n" .. tostring(workspace.CurrentCamera.ViewportSize)

-- ===== 3. CLIENT : les scènes de la vidéo 9 =====
local K = _G.K
K.H = 3.19
local B = 60 / 110 * 30
K.gants = { "boxe_rouge", "laiton_or", "cyber_rose", "tactique_ruche", "premium_emeraude", "punk_enfer", "premium_ange", "premium_galaxie" }
K.heros = {} for i = 1, 8 do K.heros[i] = K.acteur(K.BLEU, K.gants[i]) end
K.mechants = { K.acteur(K.JAUNE, "boxe_noire"), K.acteur(K.JAUNE, "boxe_noire") }
-- ecusson de rang geant
local Badge, Ranks = nil, require(game.ReplicatedStorage.Shared.Ranks)
for _, d in game.Players.LocalPlayer:WaitForChild("PlayerScripts"):GetDescendants() do if d.Name == "RankBadge" then Badge = require(d) end end
K.TIERS = { "BRONZE", "SILVER", "GOLD", "PLATINUM", "DIAMOND", "MASTER", "LEGEND", "DIVINE" }
function K.ecusson(i)
	local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.CastShadow = false p.Transparency = 1 p.Size = Vector3.new(10, 10, 0.1) p.CFrame = CFrame.new(-6000, -800, 0) p.Parent = K.fx
	local g = Instance.new("SurfaceGui") g.Face = Enum.NormalId.Back g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud g.PixelsPerStud = 50 g.LightInfluence = 0 g.Brightness = 1.5 g.Parent = p
	Badge.create(g, UDim2.fromOffset(0, 0), 500, (i - 1) * 300 + 250)
	return p
end
K.rangs = {} for i = 1, 8 do K.rangs[i] = K.ecusson(i) end
-- un vrai mur de la map, pour courir dessus
do
	local best, bs
	for _, p in workspace.Scene4:GetDescendants() do if p:IsA("BasePart") and p.CanCollide and p.Size.Y > 9 and p.Name ~= "Sol" then local s = math.max(p.Size.X, p.Size.Z) if not best or s < bs and s > 12 then best, bs = p, s end end end
	K.mur = best:Clone() K.mur.Size = Vector3.new(80, 18, 2) K.mur.Anchored = true K.mur.CFrame = CFrame.new(-6000, -900, 0) K.mur.Parent = workspace
end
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
K.ordre = { 1, 2, 3, 6, 5, 7, 8, 4 }
function K.v9(f)
	K.fov = 64
	for _, r in K.rangs do r.CFrame = CFrame.new(-6000, -800, 0) end
	K.mur.CFrame = CFrame.new(-6000, -900, 0) K.fissure(Vector3.zero, -1) K.cache(K.m1)
	local b = f / B
	if b < 2 then
		local h = K.heros[6] K.range({ [h] = true })
		local P = K.lieux[3].p
		local u = b / 2
		local ui = 0.8
		local cf = CFrame.lookAt(P + Vector3.new(0, K.H, 0), P + Vector3.new(0, K.H, 1))
		local d = if u < ui then lerp(17, 6.5, (u / ui) ^ 1.5) else lerp(6.5, 3.4, ease((u - ui) / 0.2))
		K.pose(h, cf, if u < 0.55 then { Idle = { u * 2 * S } } else { Idle = { 0 }, ChargedPunch = if u < ui then 0.3 * ((u - 0.55) / (ui - 0.55)) else 0.3 + (u - ui) * 0.4 })
		local t = P + Vector3.new(0, 4.1, 0)
		K.cam = K.secoue(CFrame.lookAt(t + Vector3.new(0.7, -1.2 + u, d), t), (u - ui) * 2 * S, 1.4)
		K.fov = lerp(60, 78, if u > ui then ease((u - ui) / 0.2) else 0)
	elseif b < 10 then
		local i = math.floor(b - 2 + 1e-4) + 1 local u = b - 2 - (i - 1)
		local sc, c = K.lieux[K.ordre[i]], K.coups[i]
		local h, m = K.heros[i], K.mechants[1] K.range({ [h] = true, [m] = true })
		local P = sc.p
		local az = lerp(64, 116, (b - 2) / 8)
		local ui, pos, col, suit = c[2](P, u, h, m)
		local C = suit or P
		local base = K.camCote(C, az, 11.5 - 0.8 * u, -0.6)
		K.ecris(K.m1, c[1], base, 19, 4.6, 12.5)
		K.eclat(pos, (u - ui) * S, col, 1)
		K.cam = K.secoue(base, (u - ui) * S)
		if suit then for q = 1, 10 do K.traits = K.traits or {} end end
	elseif b < 14 then
		local v = (b - 10) * 2 local i = math.floor(v + 1e-4) + 1 local u = v - (i - 1)
		local sc = K.lieux[i] local h = K.heros[8] K.range({ [h] = true })
		local P = sc.p + X * lerp(-3.5, 3.5, u)
		local t = (b - 10) * S
		K.pose(h, droite(P), { Run = { t } })
		local base = K.camCote(P, 52, 13, 2.2, 3.6)
		local Maps = require(game.ReplicatedStorage.Shared.Maps)
		K.ecris(K.m1, ({ "TOWERS", "COLOSSEUM", "PYRAMID", "CANYON", "CUBE", "LABYRINTH", "BRIDGE", "DIAGONAL" })[i], base, 24, 6.4, 17)
		K.cam, K.fov = base, 72
	elseif b < 18 then
		local v = (b - 14) * 2 local i = math.floor(v + 1e-4) + 1
		local h = K.heros[i] K.range({ [h] = true })
		local P = K.lieux[1].p
		local u = (b - 14) / 4
		K.pose(h, CFrame.lookAt(P + Vector3.new(0, K.H, 0), P + Vector3.new(0, K.H, 1)), { Idle = { u * 4 * S }, Inspect = 0.12 + 0.75 * u })
		local a = math.rad(lerp(118, 62, u)) local t = P + Vector3.new(0, 3.9, 0.9)
		K.cam = CFrame.lookAt(t + Vector3.new(math.cos(a) * 5.4, 0.5, math.sin(a) * 5.4), t) K.fov = 58 - 3 * (1 - (v - (i - 1)))
	elseif b < 22 then
		local v = (b - 18) * 2 local i = math.floor(v + 1e-4) + 1 local u = v - (i - 1)
		local h, m = K.heros[i], K.mechants[1] K.range({ [h] = true, [m] = true })
		local P = K.lieux[2].p
		local n = ({ "Punch1", "Punch2", "Punch3", "FrontKick", "Punch1", "Punch2", "Punch3", "Punch4" })[i]
		local ui = 0.35
		K.pose(h, droite(P + X * -2.2), { Idle = { 0.1 }, [n] = att(u, ui, 0.32) })
		K.pose(m, gauche(P + X * 1.9), if u < ui then { Idle = { 0.4 } } else { Idle = { 0.4 }, HitHeavy = (u - ui) * 0.6 })
		local base = K.camCote(P, lerp(75, 105, (b - 18) / 4), 12.5, -1.4, 4.4)
		local r = K.rangs[i] r.Size = Vector3.new(10, 10, 0.1)
		r.CFrame = base * CFrame.new(0, 3.3, -19 + 1.5 * math.exp(-u * 5))
		K.ecris(K.m1, K.TIERS[i], base, 18.5, 1.2, 11, Ranks.TIERS[i].Light) K.m1.p.CFrame = base * CFrame.new(0, -2.1, -14.2)
		K.eclat(P + Vector3.new(1, 4.2, 0), (u - ui) * S / 2, Ranks.TIERS[i].Color, 0.9)
		K.cam = K.secoue(base, (u - ui) * S / 2, 0.6)
	else
		local u = (b - 22) / 6
		local h, m = K.heros[8], K.mechants[1] K.range({ [h] = true, [m] = true })
		local P = K.lieux[8].p
		local w = if u < 0.12 then u / 0.12 * 0.36 else 0.36 + 0.5 * (u - 0.12) / 0.88
		K.coups[4][2](P, w, h, m)
		K.eclat(P + Vector3.new(0, 0.6, 0), (w - 0.36) * S, nil, 1.3)
		K.cam = K.secoue(K.camCote(P, 60 + 50 * u, 14, 2), (u - 0.12) * 6 * S, 1)
	end
end
-- charge toutes les animations
for _, l in { K.heros, K.mechants } do for _, a in l do for _, n in { "Idle", "Punch1", "Punch2", "Punch3", "Punch4", "FrontKick", "GroundSlam", "GroundSlamLand", "DodgeBack", "BlockHold", "BlockHit", "ChargedPunch", "Countered", "Slide", "WallRunLeft", "Run", "Inspect", "HitHeavy", "HitLight", "Knockback", "KO" } do K.track(a, n) end end end
local d = os.clock() + 15
repeat task.wait(0.2) local ok = true for _, t in K.heros[1].tr do if t.Length == 0 then ok = false end end until ok or os.clock() > d
local o = {} for n, t in K.heros[1].tr do table.insert(o, n .. string.format("=%.2f", t.Length)) end
return tostring(Badge ~= nil) .. " mur " .. tostring(K.mur.Size) .. " " .. table.concat(o, " ")

-- ===== 4. CLIENT : textes nets, écussons =====
local K = _G.K
game.Lighting.Ambient = Color3.fromRGB(135, 135, 155)
K.light.Brightness = 0.7
-- deux lumieres de couleur, de chaque cote de la camera
K.teintes = {}
for i, c in { Color3.fromRGB(255, 70, 160), Color3.fromRGB(60, 150, 255) } do
	local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.Transparency = 1 p.Size = Vector3.one p.Parent = K.fx
	local l = Instance.new("PointLight") l.Range = 40 l.Brightness = 1.1 l.Color = c l.Shadows = false l.Parent = p
	K.teintes[i] = p
end
game:GetService("RunService"):BindToRenderStep("KTeintes", 100001, function()
	if K.cam then for i, p in K.teintes do p.CFrame = K.cam * CFrame.new(if i == 1 then -13 else 13, 5, -17) end end
end)
-- textes nets et grands
local function grand(m) m.l.TextScaled = false m.l.TextSize = 100 m.l.Size = UDim2.fromScale(0.2, 0.2) m.l.Position = UDim2.fromScale(0, 0) m.l.TextWrapped = false
	local s = Instance.new("UIScale") s.Scale = 5 s.Parent = m.l m.s = s
	local st = Instance.new("UIStroke") st.Thickness = 5 st.Color = Color3.fromRGB(12, 12, 22) st.Parent = m.l end
grand(K.m1)
local TS = game:GetService("TextService")
function K.ecris(m, txt, cam, dist, haut, large, col)
	m.l.Text = txt m.l.TextColor3 = col or Color3.new(1, 1, 1)
	m.p.Size = Vector3.new(large, large * 0.6, 0.1)
	local pr = Instance.new("GetTextBoundsParams") pr.Text = txt pr.Font = m.l.FontFace pr.Size = 100 pr.Width = 5000
	K.larg = K.larg or {} K.larg[txt] = K.larg[txt] or TS:GetTextBoundsAsync(pr).X
	local px = large * 50
	local sc = math.min(px * 0.96 / K.larg[txt], large * 0.42 * 50 / 100)
	m.s.Scale = sc m.l.AnchorPoint = Vector2.new(0.5, 0.5) m.l.Position = UDim2.fromScale(0.5, 0.5) m.l.Size = UDim2.fromScale(1 / sc, 1 / sc)
	m.p.CFrame = cam * CFrame.new(0, 0, -dist) + Vector3.new(0, haut, 0)
end
for i, r in K.rangs do
	local g = r.SurfaceGui g:ClearAllChildren()
	local Badge for _, d in game.Players.LocalPlayer.PlayerScripts:GetDescendants() do if d.Name == "RankBadge" then Badge = require(d) end end
	local f = Badge.create(g, UDim2.fromOffset(0, 0), 100, (i - 1) * 300 + 250)
	local s = Instance.new("UIScale") s.Scale = 5 s.Parent = f
	-- lignes qui se chevauchent un peu, sinon on voit des traits
end
-- lieux bien degages : devant (camera) et derriere (mot)
local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include
for k = 1, 8 do
	local L = K.lieux[k] rp.FilterDescendantsInstances = { L.ar }
	local best, bs = L.p, -1e9
	for x = -110, 110, 5 do for z = -110, 110, 5 do
		if math.abs(x) < L.sol.Size.X / 2 - 6 and math.abs(z) < L.sol.Size.Z / 2 - 6 then
			local c = Vector3.new(L.sol.Position.X + x, L.y, L.sol.Position.Z + z)
			local s = 0
			local up = workspace:Raycast(c + Vector3.new(0, 1, 0), Vector3.new(0, 14, 0), rp)
			if not up and not workspace:Raycast(c + Vector3.new(0, 14, 0), Vector3.new(0, -13.6, 0), rp) then
				for az = 45, 125, 20 do
					local a = math.rad(az) local d = Vector3.new(math.cos(a), 0, math.sin(a))
					for _, h in { 0.8, 3, 5 } do
						local r = workspace:Raycast(c + Vector3.new(0, h, 0), d * 17, rp) s += (if r then r.Distance / 17 else 1) * 3
					end
					for _, h in { 3, 8, 12 } do
						local r = workspace:Raycast(c + Vector3.new(0, h, 0), -d * 60, rp) local q = if r then r.Distance else 60
						s += (if q > 19 then 1.6 else q / 19) - (if q > 45 then 0.5 else 0)
					end
				end
				for _, sx in { -1, 1 } do for _, h in { 1, 4 } do local r = workspace:Raycast(c + Vector3.new(0, h, 0), Vector3.new(sx * 13, 0, 0), rp) s += (if r then r.Distance / 13 else 1) * 3 end end
			else s = -50 end
			if s > bs then best, bs = c, s end
		end
	end task.wait() end
	L.p, L.score = best, bs
end
local o = {} for k, l in K.lieux do table.insert(o, k .. ":" .. string.format("%.1f", l.score)) end
local B = 60 / 110 * 30
local l = { 0.5, 1.75, 2.45, 3.3, 3.8, 4.5, 5.2, 5.5, 6.5, 7.5, 8.5, 9.3, 9.5, 9.8, 10.2, 10.7, 11.2, 11.7, 12.2, 12.7, 13.2, 13.7, 14.2, 15.2, 16.2, 17.7, 18.3, 19.3, 20.3, 21.8, 22.8, 25 }
for _, b in l do K.dessine(K.v9, b * B) task.wait(0.12) K.snap() end
return table.concat(o, " ")

-- ===== 5. CLIENT : choisit un endroit dégagé sur chaque map =====
local K = _G.K
K.light.Brightness = 1.6 K.light.Range = 40
for i, p in K.teintes do p.PointLight.Brightness = 3.5 p.PointLight.Range = 32 end
game:GetService("RunService"):UnbindFromRenderStep("KTeintes")
game:GetService("RunService"):BindToRenderStep("KTeintes", 100001, function()
	if K.cam then for i, p in K.teintes do p.CFrame = K.cam * CFrame.new(if i == 1 then -12 else 12, 4, -20) end end
end)
local op = OverlapParams.new() op.FilterType = Enum.RaycastFilterType.Include op.MaxParts = 500
local o = {}
local function zone(c) return CFrame.new(c + Vector3.new(0, 7.3, -1.5)), Vector3.new(23, 13.6, 37) end
for k = 1, 8 do
	local L = K.lieux[k] op.FilterDescendantsInstances = { L.ar }
	local best, bs = nil, 1e9
	for x = -80, 80, 8 do for z = -80, 80, 8 do
		if math.abs(x) < L.sol.Size.X / 2 - 14 and math.abs(z) < L.sol.Size.Z / 2 - 20 then
			local c = Vector3.new(L.sol.Position.X + x, L.y, L.sol.Position.Z + z)
			local cf, s = zone(c) local n = 0
			for _, p in workspace:GetPartBoundsInBox(cf, s, op) do if p ~= L.sol then n += 1 + math.min(6, p.Size.X * p.Size.Y * p.Size.Z / 800) end end
			n += Vector2.new(x, z).Magnitude * 0.02
			if n < bs then best, bs = c, n end
		end
	end task.wait() end
	L.p = best
	local cf, s = zone(best) local r = 0
	for _, p in workspace:GetPartBoundsInBox(cf, s, op) do if p ~= L.sol then p.Parent = nil r += 1 end end
	table.insert(o, k .. ": " .. string.format("%.1f", bs) .. " retire " .. r)
end
local B = 60 / 110 * 30
K.essai = { 0.5, 1.75, 2.45, 3.3, 3.8, 4.5, 5.2, 5.5, 6.5, 7.5, 8.5, 9.3, 9.5, 9.8, 10.2, 10.7, 11.2, 11.7, 12.2, 12.7, 13.2, 13.7, 14.2, 15.2, 16.2, 17.7, 18.3, 19.3, 20.3, 21.8, 22.8, 25 }
for _, b in K.essai do K.dessine(K.v9, b * B) task.wait(0.12) K.snap() end
return table.concat(o, ", ")

-- ===== 6. CLIENT : enlève ce qui gêne ; la lumière suit le personnage du joueur, pas la caméra : il faut le déplacer avec le plan =====
local K = _G.K local B = 60 / 110 * 30
local n, noms = 0, {}
for k, L in K.lieux do
	for _, p in L.ar:GetDescendants() do
		if p:IsA("BasePart") and p ~= L.sol and p.Parent then
			local r = p.Position - L.p
			local c, s = p.CFrame, p.Size
			local ex = (math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z) / 2
			local ey = (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
			local ez = (math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z) / 2
			local inside = math.abs(r.X) - ex < 13 and r.Z - ez < 17 and r.Z + ez > -19 and r.Y + ey > 0.02 and r.Y - ey < 30
			if inside and ex < 45 and ez < 45 then p.Parent = nil n += 1 noms[p.Name] = (noms[p.Name] or 0) + 1 end
		end
	end
end
local ch = game.Players.LocalPlayer.Character
ch.HumanoidRootPart.Anchored = true
K.light.Brightness = 0.28
for i, p in K.teintes do p.PointLight.Brightness = 0.9 end
local last = Vector3.new(0, 1e6, 0)
function K.dessine(f, frame)
	K.fxDebut() f(frame) K.fxFin()
	local pos = (K.cam * CFrame.new(0, 0, -12)).Position
	K.saut = (pos - last).Magnitude > 22
	if K.saut then last = pos ch:PivotTo(CFrame.new(pos.X, pos.Y - 14, pos.Z)) end
	return K.saut
end
function K.filme(f, a, b, pas)
	K.done, K.fail, K.state = 0, 0, "tourne"
	task.spawn(function()
		local ok, e = pcall(function()
			for i = a, b, pas or 1 do
				if K.dessine(f, i) then task.wait(1.6) else task.wait() task.wait() end
				if not K.snap() then K.fail += 1 end
				K.done += 1
			end
		end)
		K.state = if ok then "fini" else tostring(e)
	end)
end
for _, b in K.essai do if K.dessine(K.v9, b * B) then task.wait(1.5) end task.wait(0.1) K.snap() end
local t = {} for a, c in noms do table.insert(t, a .. "x" .. c) end
return n .. " " .. table.concat(t, " ")

-- ===== 7. CLIENT : tournage, 3,4 s d attente après chaque changement de lieu pour que la lumière arrive =====
local K = _G.K local B = 60 / 110 * 30
K.light.Brightness = 0.1
for i, p in K.teintes do p.PointLight.Brightness = 0.75 end
local v = K.v9
local Ranks = require(game.ReplicatedStorage.Shared.Ranks)
function K.v9b(f)
	v(f)
	local b = f / B
	if b >= 18 and b < 22 then
		local i = math.floor((b - 18) * 2 + 1e-4) + 1
		local base = K.camCote(K.lieux[2].p, K.lerp(75, 105, (b - 18) / 4), 12.5, -1.4, 4.4)
		K.ecris(K.m1, K.TIERS[i], base, 9, 0, 8.4, Ranks.TIERS[i].Light) K.m1.p.CFrame = base * CFrame.new(0, -3.5, -9)
	end
end
function K.filme(f, a, b, pas)
	K.done, K.fail, K.state = 0, 0, "tourne"
	task.spawn(function()
		local ok, e = pcall(function()
			for i = a, b, pas or 1 do
				if K.dessine(f, i) then task.wait(3.4) else task.wait() task.wait() end
				if not K.snap() then K.fail += 1 end
				K.done += 1
			end
		end)
		K.state = if ok then "fini" else tostring(e)
	end)
end
for _, b in { 2.5, 5.5, 10.2, 18.3, 21.7, 25 } do K.dessine(K.v9b, b * B) task.wait(3.4) K.snap() end
return "ok"

-- ===== 8. CLIENT : lance le tournage =====
local K = _G.K local B = 60 / 110 * 30
local v = K.v9
local Ranks = require(game.ReplicatedStorage.Shared.Ranks)
function K.v9b(f)
	v(f)
	if K.dalle[11] and K.dalle[11].Transparency < 1 then K.dalle[11].Transparency = math.min(1, K.dalle[11].Transparency + 0.3) end
	local b = f / B
	if b >= 18 and b < 22 then
		local i = math.floor((b - 18) * 2 + 1e-4) + 1
		local base = K.camCote(K.lieux[2].p, K.lerp(75, 105, (b - 18) / 4), 12.5, -1.4, 4.4)
		K.ecris(K.m1, K.TIERS[i], base, 9, 0, 5.7, Ranks.TIERS[i].Light) K.m1.p.CFrame = base * CFrame.new(0, -1.9, -9)
	end
end
K.filme(K.v9b, 0, 458) return "ok"
