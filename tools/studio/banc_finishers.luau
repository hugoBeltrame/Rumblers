-- À coller dans un test, côté Client.
-- Joue un finisher en boucle à 5 endroits, décalés de 0,68 s : une seule capture montre toutes ses étapes.
-- Pour en changer : workspace:SetAttribute("Fin", "fin_requin")
local plr = game.Players.LocalPlayer
local char = plr.Character
local Finishers = require(plr.PlayerScripts.Client.Finishers)
local base = Vector3.new(0, 400, 0)
if workspace:FindFirstChild("BancEssai") then workspace.BancEssai:Destroy() end
for _, g in plr.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = false end end
local L = game:GetService("Lighting")
L.Ambient = Color3.fromRGB(150,150,165) L.OutdoorAmbient = Color3.fromRGB(150,150,165) L.ClockTime = 13 L.Brightness = 1.5
local F = Instance.new("Folder") F.Name = "BancEssai" F.Parent = workspace
local function slab(s, p, c) local f = Instance.new("Part") f.Size = s f.Position = p f.Anchored = true f.Color = c f.Material = Enum.Material.SmoothPlastic f.CastShadow = false f.Parent = F end
slab(Vector3.new(260, 2, 120), base - Vector3.new(0,1,0), Color3.fromRGB(60,64,110))
slab(Vector3.new(260, 120, 2), base + Vector3.new(0,58,-50), Color3.fromRGB(34,36,70))
char.Archivable = true
local tpl = char:Clone()
for _, d in tpl:GetDescendants() do
	if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false d.LocalTransparencyModifier = 0
	elseif d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then d:Destroy() end
end
local cf = tpl:GetBoundingBox()
tpl.PrimaryPart = nil tpl.WorldPivot = CFrame.new(cf.Position)
char.HumanoidRootPart.Anchored = true
char:PivotTo(CFrame.new(base + Vector3.new(0, 4, 40)))
for i = 1, 5 do
	local spot = base + Vector3.new((i - 3) * 27, 2.7, 0)
	local att = tpl:Clone() att:PivotTo(CFrame.new(spot + Vector3.new(-5, 0.3, 3))) att.Parent = F
	task.spawn(function()
		local t0 = os.clock() + i * 0.68 local n = 0
		while F.Parent do
			local at = t0 + n * 3.4 n += 1
			if at > os.clock() then
				task.wait(at - os.clock())
				Finishers.play(workspace:GetAttribute("Fin"), spot, nil, function()
					local b = tpl:Clone() b:PivotTo(CFrame.new(spot) * CFrame.Angles(math.rad(-50), 0, 0)) return b
				end)
			end
		end
	end)
end
game:GetService("RunService"):BindToRenderStep("Essai", 3000, function() local c = workspace.CurrentCamera c.CFrame = CFrame.lookAt(Vector3.new(0,418,84), Vector3.new(0,412,0)) c.FieldOfView = 58 end)
workspace:SetAttribute("Fin", "fin_beta")
