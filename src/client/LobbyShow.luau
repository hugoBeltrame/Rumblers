--!strict
-- La vie du décor du lobby : caisses qui tournent, pyramides de lasers des zones de match, vitrines du jour.

local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Progression = require(script.Parent.Progression)
local ShopMenu = require(script.Parent.ShopMenu)
local Shockwave = require(script.Parent.Shockwave)
local Skins = require(script.Parent.Skins)

local VIEW = 190 -- plus loin, rien ne bouge
local SPIN_TIME = 9
local HOVER = 0.35

type Spinner = { Model: Model, Base: CFrame, Phase: number, Turn: CFrame }
type Pyramid = {
	Pad: BasePart,
	Center: CFrame,
	Parts: { { Part: BasePart, Offset: CFrame, Size: Vector3 } },
	Angle: number,
	Glow: number, -- 0 : personne, 1 : quelqu'un sur la plateforme
}

local LobbyShow = {}
local spinners: { [Instance]: Spinner } = {}
local pyramids: { Pyramid } = {}

local function near(position: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < VIEW
end

local function addPyramid(model: Instance)
	local decor = model.Parent
	local pad = decor and decor:WaitForChild(model:GetAttribute("Plateforme") :: string, 10)
	if not pad or not pad:IsA("BasePart") then
		return
	end
	local center = CFrame.new(pad.Position)
	local pyramid: Pyramid = { Pad = pad, Center = center, Parts = {}, Angle = 0, Glow = 0 }
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(pyramid.Parts, { Part = part, Offset = center:ToObjectSpace(part.CFrame), Size = part.Size })
		end
	end
	table.insert(pyramids, pyramid)
end

-- Vide, la pyramide reste fine et immobile. Quand quelqu'un monte, les lasers grossissent et tournent ; juste avant le
-- départ, ils tournent très vite et palpitent.
local function updatePyramid(pyramid: Pyramid, now: number, dt: number)
	local occupied = pyramid.Pad:GetAttribute("Occupe") == true
	local starting = pyramid.Pad:GetAttribute("Depart") == true
	pyramid.Glow += ((if occupied then 1 else 0) - pyramid.Glow) * (1 - math.exp(-6 * dt))
	local quarter = math.pi / 2
	if occupied then
		pyramid.Angle = (pyramid.Angle + dt * (if starting then 7 else 1.6)) % quarter
	elseif pyramid.Angle > 0 then
		-- Revient se poser sur les obélisques.
		pyramid.Angle = (pyramid.Angle + dt * 1.6) % quarter
		if pyramid.Angle < dt * 2 then
			pyramid.Angle = 0
		end
	end
	local pulse = if starting then 0.5 + 0.5 * math.sin(now * 22) else 0
	local width = 1 + pyramid.Glow * 1.1 + pulse
	local turn = pyramid.Center * CFrame.Angles(0, pyramid.Angle, 0)
	for _, item in pyramid.Parts do
		item.Part.CFrame = turn * item.Offset
		if item.Part.Name == "Sommet" then
			item.Part.CFrame *= CFrame.Angles(now, now * 1.3, 0)
			item.Part.Size = item.Size * (1 + pyramid.Glow * 0.5 + pulse * 0.4)
		else
			item.Part.Size = Vector3.new(item.Size.X * width, item.Size.Y * width, item.Size.Z)
		end
	end
end

-- Les gants de la boutique du jour, sur leurs présentoirs.
local shown = ""
local function fillWindows()
	local state = Progression.state
	local key = if state then table.concat(state.Shop, ",") else ""
	if not state or key == shown then
		return
	end
	shown = key
	for _, spot in CollectionService:GetTagged("Vitrine") do
		local number = spot:GetAttribute("Numero") :: number
		local item = Cosmetics.BY_ID[state.Shop[number]]
		if not spot:IsA("BasePart") or not spot:IsDescendantOf(Workspace) or not item then
			continue
		end
		local old = spot:FindFirstChildOfClass("Model")
		if old then
			spinners[old] = nil
			old:Destroy()
		end
		local model: Model
		local turn = CFrame.identity
		if item.Kind == "Gants" then
			model = Skins.glove(item, "D")
			model:ScaleTo(2.3)
			turn = CFrame.Angles(math.rad(180), 0, 0) -- le poing vers le haut
		else
			model = Instance.new("Model")
			local orb = Shockwave.newPart(Vector3.one * 2, Vector3.zero, Skins.colors(item)[1])
			orb.Shape = Enum.PartType.Ball
			orb.Parent = model
			model.WorldPivot = CFrame.new()
		end
		spinners[model] = { Model = model, Base = spot.CFrame, Phase = number / 6, Turn = turn }
		model:PivotTo(spot.CFrame)
		model.Parent = spot
		local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ActionText = item.Name
		end
	end
end

function LobbyShow.start()
	local function addSpinner(instance: Instance)
		local model = instance :: Model
		spinners[model] = {
			Model = model,
			Base = model:GetPivot(),
			Phase = model:GetAttribute("Phase") :: number? or 0,
			Turn = CFrame.identity,
		}
	end
	for _, model in CollectionService:GetTagged("Tourne") do
		if model:IsDescendantOf(Workspace) then
			addSpinner(model)
		end
	end
	for _, model in CollectionService:GetTagged("PyramideLaser") do
		if model:IsDescendantOf(Workspace) then
			task.spawn(addPyramid, model)
		end
	end
	Progression.onChanged(fillWindows)
	fillWindows()

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local page = prompt:GetAttribute("Page")
		if typeof(page) == "string" then
			ShopMenu.openPage(page)
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		for _, spinner in spinners do
			if near(spinner.Base.Position) then
				local angle = (now / SPIN_TIME + spinner.Phase) * 2 * math.pi
				local lift = math.sin(angle * 2) * HOVER
				spinner.Model:PivotTo(spinner.Base * CFrame.new(0, lift, 0) * CFrame.Angles(0, angle, 0) * spinner.Turn)
			end
		end
		for _, pyramid in pyramids do
			if near(pyramid.Center.Position) then
				updatePyramid(pyramid, now, dt)
			end
		end
	end)
end

return LobbyShow
