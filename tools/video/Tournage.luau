local RS = game:GetService("RunService")
local CS = game:GetService("CaptureService")
local R = {}
local names = {}
for n, id in require(game.ReplicatedStorage.Shared.AnimationIds) do names[tostring(id)] = n end
local LIMBS = { "HumanoidRootPart", "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local HAND = { "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm" }
local ATT = { Punch1 = 1, Punch2 = 1, Punch3 = 1, Punch4 = 1, FrontKick = 1, ChargedPunch = 1, GroundSlamLand = 1 }
local flat = Vector3.new(1, 0, 1)

function R.record(seconds)
	R.rigs, R.fx, R.times, R.log, R.on = {}, {}, {}, {}, true
	local t0 = os.clock()
	R.c1 = workspace.DescendantAdded:Connect(function(d) task.defer(function()
		if not R.on or not d:IsA("BasePart") or #R.fx > 9000 or d.Size.Magnitude > 120 then return end
		local a = d.Parent
		while a and a ~= workspace do if a:FindFirstChildOfClass("Humanoid") or a.Name == "Supporters" then return end a = a.Parent end
		if not a then return end
		local ok, c = pcall(function() return d:Clone() end)
		if ok and c then table.insert(R.fx, { part = d, clone = c, start = #R.times + 1, C = {}, S = {}, X = {} }) end
	end) end)
	R.c2 = RS.PreRender:Connect(function()
		local t = os.clock() - t0
		if t > seconds then R.stop() return end
		table.insert(R.times, t)
		for _, m in workspace:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Equipe") and not R.rigs[m] and m:FindFirstChild("RightFoot") then
				local r = { name = m.Name, team = m:GetAttribute("Equipe"), start = #R.times, limbs = {}, model = m, playing = {} }
				for _, n in LIMBS do local p = m:FindFirstChild(n) if p then r.limbs[n] = { part = p, C = {} } end end
				R.rigs[m] = r
			end
		end
		for m, r in R.rigs do
			if m.Parent then
				for _, l in r.limbs do table.insert(l.C, l.part.CFrame) end
				local h = m:FindFirstChildOfClass("Humanoid")
				local a = h and h:FindFirstChildOfClass("Animator")
				if a then
					local now = {}
					for _, tr in a:GetPlayingAnimationTracks() do
						local n = names[(tr.Animation and tr.Animation.AnimationId:match("%d+")) or ""]
						if n then now[n] = true if not r.playing[n] and n ~= "Idle" and n ~= "Run" then table.insert(R.log, { t = t, n = r.name, team = r.team, a = n }) end end
					end
					r.playing = now
				end
			end
		end
		for _, f in R.fx do
			if not f.dead then
				if f.part:IsDescendantOf(workspace) then
					table.insert(f.C, f.part.CFrame) table.insert(f.S, f.part.Size) table.insert(f.X, f.part.Transparency)
				else f.dead = true end
			end
		end
	end)
end
function R.stop() R.on = false R.c1:Disconnect() R.c2:Disconnect() end

function R.colors(c1, c2)
	for _, s in R.slots do for _, p in s.parts do p.Color = if s.team == 1 then c1 else c2 end end
end
function R.build()
	R.folder = Instance.new("Folder") R.folder.Name = "Replay" R.folder.Parent = workspace
	R.fxFolder = Instance.new("Folder") R.fxFolder.Parent = R.folder
	R.slots = {}
	local live = {}
	for m, r in R.rigs do if m.Parent then live[r.name] = m end end
	for name, m in live do
		local s = { parts = {}, gloves = {}, trails = {}, team = m:GetAttribute("Equipe") }
		local box = Instance.new("Model") box.Name = "R" .. name
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				local c = d:Clone()
				for _, x in c:GetDescendants() do
					if x:IsA("JointInstance") or x:IsA("Constraint") or x:IsA("WeldConstraint") or x:IsA("LuaSourceContainer") or x:IsA("Trail") or x:IsA("ParticleEmitter") or (d.Parent == m and (x:IsA("Decal") or x:IsA("SurfaceAppearance"))) then x:Destroy() end
				end
				c.Anchored = true c.CanCollide = false c.CanQuery = false c.CanTouch = false c.LocalTransparencyModifier = 0
				if d.Parent == m then
					s.parts[d.Name] = c c.Transparency = 0
					if c:IsA("MeshPart") then pcall(function() c.TextureID = "" end) end
					c.Parent = box
				else
					local best, bd = nil, 1e9
					for _, h in HAND do local p = m:FindFirstChild(h) if p then
						local dist = (p.Position - d.Position).Magnitude + (if (d.Name:find("Poignet") ~= nil) == (h:find("Arm") ~= nil) then 0 else 50)
						if dist < bd then best, bd = p, dist end end end
					if best and bd < 45 then table.insert(s.gloves, { part = c, limb = best.Name, off = best.CFrame:ToObjectSpace(d.CFrame) }) c.Parent = box else c:Destroy() end
				end
			end
		end
		for _, n in { "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
			local p = s.parts[n]
			if p then
				local ts = {}
				for i = 1, 5 do
					local at, w = ((i - 0.5) / 5 - 0.5) * 1.3, 0.06 + math.random() * 0.07
					local a, b = Instance.new("Attachment"), Instance.new("Attachment")
					a.Position = Vector3.new(at, 0, 0) b.Position = Vector3.new(at + w, 0, 0) a.Parent = p b.Parent = p
					local tr = Instance.new("Trail") tr.Attachment0 = a tr.Attachment1 = b tr.LightEmission = 1 tr.LightInfluence = 0 tr.FaceCamera = true
					tr.Color = ColorSequence.new(Color3.new(1, 1, 1)) tr.Transparency = NumberSequence.new(0.1, 1) tr.Lifetime = 2.6 tr.Enabled = false tr.Parent = p
					table.insert(ts, tr)
				end
				s.trails[n] = ts
			end
		end
		box.Parent = R.folder s.box = box R.slots[name] = s
	end
	for _, m in live do m.Parent = nil end
	for _, g in game.Players.LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g:Destroy() end end
	pcall(function() game.StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
	for _, e in game.Lighting:GetChildren() do if e:IsA("BlurEffect") then e:Destroy() end end
	game.Lighting.Ambient = Color3.fromRGB(80, 80, 95)
	local p = Instance.new("Part") p.Anchored = true p.CanCollide = false p.CanQuery = false p.Transparency = 1 p.Size = Vector3.one p.Parent = R.folder
	local l = Instance.new("PointLight") l.Range = 45 l.Brightness = 0.35 l.Color = Color3.new(1, 0.97, 0.92) l.Shadows = false l.Parent = p
	R.light = l
	RS:BindToRenderStep("TikCam", 100000, function()
		local c = workspace.CurrentCamera
		if R.cam then c.CameraType = Enum.CameraType.Scriptable c.CFrame = R.cam c.FieldOfView = R.fov or 64 p.CFrame = R.cam * CFrame.new(-6, 7, 0) end
	end)
	game.Players.LocalPlayer.PlayerGui.ScreenOrientation = Enum.ScreenOrientation.Portrait
	R.colors(Color3.fromRGB(35, 120, 255), Color3.fromRGB(255, 200, 20))
end
local function at(arr, i, f, num)
	local a = arr[i] if not a then return nil end
	local b = arr[i + 1]
	if not b or f <= 0 then return a end
	return if num then a + (b - a) * f else a:Lerp(b, f)
end
function R.index(t)
	local lo, hi = 1, #R.times
	while hi - lo > 1 do local mid = (lo + hi) // 2 if R.times[mid] <= t then lo = mid else hi = mid end end
	return lo, math.clamp((t - R.times[lo]) / math.max(1e-4, R.times[hi] - R.times[lo]), 0, 1)
end
function R.rigAt(name, t)
	local i = R.index(t)
	for _, r in R.rigs do if r.name == name and i >= r.start and i < r.start + #r.limbs.Head.C then return r end end
	return nil
end
function R.pos(name, limb, t)
	local i, f = R.index(t)
	local r = R.rigAt(name, t)
	return r and at(r.limbs[limb].C, i - r.start + 1, f)
end
function R.show(t, seek, only, pov)
	local i, f = R.index(t)
	for name, s in R.slots do
		local r = R.rigAt(name, t)
		if r and (not only or only[name]) then
			if s.box.Parent ~= R.folder then s.box.Parent = R.folder end
			for n, p in s.parts do
				local l = r.limbs[n]
				local k = i - r.start + 1
				local cf = l and at(l.C, k, f)
				if cf then
					p.CFrame = cf
					p.LocalTransparencyModifier = if name == pov and (n == "Head" or n:find("Torso") or n:find("UpperArm")) then 1 else 0
					local ts = s.trails[n]
					if ts then
						local T = r.limbs.UpperTorso.C
						local a, b = l.C[math.max(1, k - 1)], l.C[k + 1] or cf
						local ta, tb = T[math.max(1, k - 1)], T[k + 1] or T[k]
						local dt = math.max(0.01, (R.times[i + 1] or R.times[i]) - R.times[math.max(1, i - 1)])
						local v = ((b.Position - a.Position) - (tb.Position - ta.Position)).Magnitude / dt
						for _, tr in ts do if seek then tr.Enabled = false tr:Clear() else tr.Enabled = v > 26 and name ~= pov end end
					end
				end
			end
			for _, g in s.gloves do local p = s.parts[g.limb] if p then g.part.CFrame = p.CFrame * g.off end end
		elseif s.box.Parent then s.box.Parent = nil end
	end
	for _, x in R.fx do
		local k = i - x.start + 1
		local cf = k >= 1 and at(x.C, k, f)
		if cf then
			x.clone.Anchored = true x.clone.CFrame = cf x.clone.Size = at(x.S, k, f) x.clone.Transparency = at(x.X, k, f, true)
			if x.clone.Parent ~= R.fxFolder then x.clone.Parent = R.fxFolder end
		elseif x.clone.Parent then x.clone.Parent = nil end
	end
end
function R.hideAll()
	for _, s in R.slots do s.box.Parent = nil end
	for _, x in R.fx do x.clone.Parent = nil end
end
function R.mid(s, u)
	local m, n = Vector3.zero, 0
	for q = -0.3, 0.3, 0.06 do
		local t = math.clamp(s.t0 + (s.t1 - s.t0) * u + q, s.t0, s.t1)
		local x, y = R.pos(s.a, "UpperTorso", t), R.pos(s.b, "UpperTorso", t)
		x = x or y y = y or x
		if x then m += (x.Position + y.Position) / 2 n += 1 end
	end
	return m / math.max(n, 1)
end
function R.sep(s, u)
	local best, n = 0, 0
	for q = -0.12, 0.12, 0.04 do
		local t = math.clamp(s.t0 + (s.t1 - s.t0) * u + q, s.t0, s.t1)
		local x, y = R.pos(s.a, "UpperTorso", t), R.pos(s.b, "UpperTorso", t)
		if x and y then best += (x.Position - y.Position).Magnitude n += 1 end
	end
	return best / math.max(1, n)
end
function R.camFor(s, u)
	local m = R.mid(s, u)
	local d = math.clamp((R.sep(s, u) + 4.5) / 0.7, 9, 17) * (s.zoom or 1)
	local az = math.rad(s.az + s.orbit * (u - 0.5))
	return CFrame.lookAt(m + Vector3.new(math.cos(az) * d, s.h, math.sin(az) * d), m + Vector3.new(0, s.up or 0.2, 0))
end
function R.auto(s)
	local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include rp.FilterDescendantsInstances = { R.arena }
	local pa, pb = R.pos(s.a, "UpperTorso", s.tc), R.pos(s.b, "UpperTorso", s.tc)
	if not pa or not pb then return -99 end
	local axis = (pb.Position - pa.Position) * flat
	axis = if axis.Magnitude < 0.1 then Vector3.zAxis else axis.Unit
	local best, score = nil, -1e9
	for az = 0, 345, 15 do
		for _, h in { -1.2, 0.8, 3.5 } do
			s.az, s.h = az, h
			local sc = 0
			for _, u in { 0, 0.35, 0.7, 1 } do
				local cam, m = R.camFor(s, u).Position, R.mid(s, u)
				if workspace:Raycast(m + Vector3.new(0, 1, 0), (cam - m) * 1.15, rp) then sc -= 5 end
				if workspace:Raycast(cam, Vector3.new(0, -0.8, 0), rp) then sc -= 5 end
			end
			local d = Vector3.new(math.cos(math.rad(az)), 0, math.sin(math.rad(az)))
			sc += 4 * (1 - math.abs(d:Dot(axis))) + (if h == 3.5 then -1 elseif h < 0 then 0.6 else 0)
			if sc > score then best, score = { az, h }, sc end
		end
	end
	s.az, s.h = best[1], best[2]
	s.only = { [s.a] = true, [s.b] = true }
	for n in R.slots do
		if not s.only[n] then
			local ok = true
			for u = 0, 1, 0.1 do
				local p = R.pos(n, "UpperTorso", s.t0 + (s.t1 - s.t0) * u)
				if p then
					local c, m = R.camFor(s, u).Position, R.mid(s, u)
					local k = math.clamp((p.Position - c):Dot(m - c) / (m - c).Magnitude ^ 2, 0, 1)
					if (p.Position - c:Lerp(m, k)).Magnitude < 4.5 then ok = false end
				end
			end
			if ok then s.only[n] = true end
		end
	end
	return score
end
-- cherche tout seul les meilleurs moments
function R.find()
	local out = {}
	local base = { KO = 3, WallStun = 4, Knockback = 2.5, HitHeavy = 1.5 }
	for _, e in R.log do
		if base[e.a] then
			local v = R.pos(e.n, "UpperTorso", e.t)
			local best, bd, bt, ba = nil, 14, 0, ""
			for _, a in R.log do
				if ATT[a.a] and a.team ~= e.team and a.t <= e.t + 0.03 and a.t > e.t - (if e.a == "WallStun" then 0.7 else 0.4) then
					local p = R.pos(a.n, "UpperTorso", a.t)
					local d = p and v and (p.Position - v.Position).Magnitude or 99
					if d < bd then best, bd, bt, ba = a.n, d, a.t, a.a end
				end
			end
			if best then
				local s = { a = best, b = e.n, tc = e.t, t0 = e.t - 0.38, t1 = e.t + 0.45, orbit = if #out % 2 == 0 then 22 else -22, kind = e.a .. "/" .. ba }
				if R.pos(best, "UpperTorso", s.t0) and R.pos(best, "UpperTorso", s.t1) and R.pos(e.n, "UpperTorso", s.t0) then
					s.score = R.auto(s) + base[e.a] + (if ba == "GroundSlamLand" then 1 else 0) - math.max(0, R.sep(s, 0.4) - 7) * 0.5
					table.insert(out, s)
				end
			end
		end
	end
	table.sort(out, function(x, y) return x.score > y.score end)
	local keep = {}
	for _, s in out do
		local ok = s.score > 3
		for _, k in keep do if math.abs(k.tc - s.tc) < 0.45 and (k.a == s.a or k.b == s.b) then ok = false end end
		if ok then table.insert(keep, s) end
	end
	R.shots = keep
	return keep
end
function R.timeline(s, n)
	local ts, k, cost, total = {}, 200, {}, 0
	for i = 0, k do
		local t = s.t0 + (s.t1 - s.t0) * i / k
		total += 1 / (1 - (s.slow or 0.72) * math.exp(-((t - (s.tc or -99) - 0.04) / 0.1) ^ 2)) cost[i] = total
	end
	for j = 0, n - 1 do
		local want, i = cost[0] + (total - cost[0]) * j / (n - 1), 0
		while i < k and cost[i + 1] < want do i += 1 end
		ts[j] = s.t0 + (s.t1 - s.t0) * math.min(k, i + (if i < k then (want - cost[i]) / (cost[i + 1] - cost[i]) else 0)) / k
	end
	return ts
end
function R.snap()
	local id = nil
	CS:CaptureScreenshot(function(x) id = x end)
	local d = os.clock() + 8
	while not id and os.clock() < d do task.wait() end
	return id
end
function R.frame(s, ts, j, n, seek)
	if s.draw then s.draw(j / math.max(1, n - 1), j) return end
	local t = ts[j] local u = (t - s.t0) / (s.t1 - s.t0)
	R.show(t, seek, s.only, s.pov)
	local cam
	if s.pov then
		local h = R.pos(s.pov, "HumanoidRootPart", t)
		cam = h * CFrame.new(0, 1.5, -0.5) * CFrame.Angles(math.rad(-4), 0, 0)
	elseif s.cam then cam = s.cam(u) else cam = R.camFor(s, u) end
	local after = t - (s.tc or 1e9)
	if after > 0 and after < 0.35 then
		local k = (1 - after / 0.35) ^ 2
		cam *= CFrame.Angles(math.rad(math.noise(j * 0.9, 1) * 5 * k), math.rad(math.noise(j * 0.9, 5) * 5 * k), math.rad(math.noise(j * 0.9, 9) * 7 * k))
	end
	R.cam = cam R.fov = s.fov or 64
end
-- plan : { {plan, images}, ... }
function R.render(plan)
	R.done, R.fail, R.state = 0, 0, "tourne"
	task.spawn(function()
		local ok, e = pcall(function()
			for _, p in plan do
				local s, n = p[1], p[2]
				if s.setup then s.setup() end
				local ts = if s.draw then {} else R.timeline(s, n)
				R.frame(s, ts, 0, n, true) task.wait(0.3)
				for j = 0, n - 1 do
					R.frame(s, ts, j, n, false)
					task.wait() task.wait()
					if not R.snap() then R.fail += 1 end
					R.done += 1
				end
			end
		end)
		R.state = if ok then "fini" else tostring(e)
	end)
end
-- une image par plan, au moment du coup
function R.preview(list)
	for _, s in list do
		local t = s.tc + 0.06
		R.show(t, true, s.only, s.pov) R.cam = R.camFor(s, (t - s.t0) / (s.t1 - s.t0)) R.fov = s.fov or 64
		task.wait() task.wait() R.snap()
	end
end
function R.voiles() for _, x in R.fx do for i, z in x.S do if z.Magnitude > 14 then x.X[i] = math.max(x.X[i], 0.9) end end end end
function R.fin(t0, t1)
	local m, n = Vector3.zero, 0
	for name in R.slots do for t = t0, t1, 0.5 do local p = R.pos(name, "UpperTorso", t) if p then m += p.Position n += 1 end end end
	m /= n
	return { t0 = t0, t1 = t1, a = "x", b = "x", cam = function(u) local a = math.rad(20 + 50 * u) return CFrame.lookAt(m + Vector3.new(math.cos(a) * 34, 24 - 4 * u, math.sin(a) * 34), m) end }
end
return R
