-- POV plus lisible : seulement les deux combattants, regard tourné vers l'adversaire
function R.povOf(i, before, after)
	local s = R.shots[i]
	local n = { a = s.a, b = s.b, tc = s.tc, t0 = s.tc - before, t1 = s.tc + after, pov = s.a, fov = 80, slow = 0.6, only = { [s.a] = true, [s.b] = true } }
	return n
end
local old = R.frame
function R.frame(s, ts, j, n, seek)
	old(s, ts, j, n, seek)
	if s.pov and not s.draw then
		local t = ts[j]
		local eye = R.pos(s.a, "HumanoidRootPart", t) * CFrame.new(0, 1.7, 0.2)
		local m, k = Vector3.zero, 0
		for q = -0.16, 0.16, 0.04 do local p = R.pos(s.b, "UpperTorso", t + q) if p then m += p.Position k += 1 end end
		local look = CFrame.lookAt(eye.Position, m / math.max(1, k) + Vector3.new(0, 0.3, 0))
		local a = t - s.tc
		if a > 0 and a < 0.35 then local g = (1 - a / 0.35) ^ 2 look *= CFrame.Angles(math.rad(math.noise(j * 0.9, 1) * 6 * g), math.rad(math.noise(j * 0.9, 5) * 6 * g), math.rad(math.noise(j * 0.9, 9) * 9 * g)) end
		R.cam = look
	end
end
