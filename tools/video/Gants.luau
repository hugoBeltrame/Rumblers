local R = _G.R
R.folder.Gants:Destroy()
game.Lighting.Ambient = Color3.fromRGB(80, 80, 95)
local Cos = require(game.ReplicatedStorage.Shared.Cosmetics)
local Models = require(game.ReplicatedStorage.Shared.Models)
local C = { Commun = Color3.fromRGB(150, 165, 190), Rare = Color3.fromRGB(40, 130, 255), Epique = Color3.fromRGB(160, 60, 255), Legendaire = Color3.fromRGB(255, 150, 20), Mythique = Color3.fromRGB(255, 45, 130) }
local sg = Instance.new("ScreenGui") sg.Name = "TikGants" sg.IgnoreGuiInset = true sg.DisplayOrder = 1000 sg.Enabled = false sg.ScreenInsets = Enum.ScreenInsets.None sg.Parent = game.Players.LocalPlayer.PlayerGui
R.gui = sg
local bg = Instance.new("Frame") bg.Size = UDim2.fromScale(1, 1) bg.BorderSizePixel = 0 bg.BackgroundColor3 = Color3.new(1, 1, 1) bg.Parent = sg
local gr = Instance.new("UIGradient") gr.Rotation = 90 gr.Parent = bg
local rays = Instance.new("Frame") rays.AnchorPoint = Vector2.new(0.5, 0.5) rays.Position = UDim2.fromScale(0.5, 0.45) rays.Size = UDim2.fromOffset(0, 0) rays.BackgroundTransparency = 1 rays.Parent = sg
for i = 0, 11 do
	local f = Instance.new("Frame") f.AnchorPoint = Vector2.new(0.5, 0.5) f.Size = UDim2.fromOffset(110, 3200) f.Position = UDim2.fromScale(0.5, 0.5) f.BorderSizePixel = 0 f.BackgroundTransparency = 0.86 f.BackgroundColor3 = Color3.new(1, 1, 1) f.Rotation = i * 15 f.Parent = rays
end
local vf = Instance.new("ViewportFrame") vf.Size = UDim2.fromScale(1, 1) vf.BackgroundTransparency = 1 vf.Ambient = Color3.fromRGB(165, 168, 200) vf.LightColor = Color3.new(1, 1, 1) vf.LightDirection = Vector3.new(-1, -1.4, -1) vf.Parent = sg
local cam = Instance.new("Camera") cam.FieldOfView = 40 cam.Parent = vf vf.CurrentCamera = cam
local gl, center, dist
function R.gantL(k)
	local item = Cos.BY_ID[R.ids[k]]
	return { draw = function(u, j)
		sg.Enabled = true
		if not gl or gl.Name ~= item.Id then
			if gl then gl:Destroy() end
			gl = Models.glove(item, "D") gl.Name = item.Id gl:PivotTo(CFrame.identity) gl.Parent = vf
			local box, e = gl:GetBoundingBox() center = CFrame.identity:ToObjectSpace(box).Position dist = e.Magnitude / 2 / math.tan(math.rad(20)) * 1.25
			local c = C[item.Rarity]
			gr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c:Lerp(Color3.new(), 0.75)), ColorSequenceKeypoint.new(0.45, c), ColorSequenceKeypoint.new(1, c:Lerp(Color3.new(), 0.8)) })
		end
		if item.Arc then for i, p in gl:GetChildren() do if p:IsA("BasePart") and (p.Material == Enum.Material.Neon or p.Name == "Gemme") then p.Color = Color3.fromHSV((u * 0.5 + i * 0.13) % 1, 0.75, 1) end end end
		local e = 1 - math.exp(-j / 2.5)
		local rot = CFrame.Angles(math.rad(12), math.rad(-110 + 70 * e + 25 * u), 0) * CFrame.Angles(math.rad(180), 0, 0)
		gl:PivotTo(rot * CFrame.new(-center))
		rays.Rotation = k * 40 + 20 * u
		cam.CFrame = CFrame.lookAt(Vector3.new(0, -dist * 0.06, dist * (0.7 + 0.3 * e)), Vector3.new(0, -dist * 0.06, 0))
	end }
end
for k = 1, 12 do R.gantL(k).draw(0.5, 8) task.wait(0.15) R.snap() end
sg.Enabled = false
return "ok"