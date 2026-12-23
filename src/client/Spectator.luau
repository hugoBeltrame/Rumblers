--!strict
-- Le mode spectateur : après un K.O., on voit par les yeux d'un allié encore en vie, et on peut changer d'allié.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimationIds = require(ReplicatedStorage.Shared.AnimationIds)
local Config = require(ReplicatedStorage.Shared.Config)
local CameraController = require(script.Parent.CameraController)
local ClientSettings = require(script.Parent.ClientSettings)
local EndScreen = require(script.Parent.EndScreen)
local EnemyBars = require(script.Parent.EnemyBars)
local LocalFighter = require(script.Parent.LocalFighter)
local Place = require(script.Parent.Place)
local Ui = require(script.Parent.Ui)

local KNOCKOUT_VIEW = 1.5 -- on voit d'abord son propre K.O.
local SEND_STEP = 0.1
local SEND_ANGLE = 2 -- degrés
local REFRESH_STEP = 0.5
local EYE_FORWARD = 0.5
local RUN = tostring(AnimationIds.Run)
local HIDDEN = { Head = true, UpperTorso = true, LowerTorso = true }

local Spectator = {}
local target: Model? = nil
local downSince: number? = nil
local height, turn = 1.5, CFrame.identity -- hauteur des yeux et direction, adoucies
local drop = 0
local refreshAt = 0
local view = CFrame.identity

local function isUp(model: Model): boolean
	return model:IsDescendantOf(Workspace) and model:GetAttribute("KO") ~= true
end

-- Les alliés encore debout, toujours dans le même ordre.
local function allies(): { Model }
	local mine = Players.LocalPlayer.Character
	local team = mine and mine:GetAttribute("Equipe")
	local list: { Model } = {}
	for _, model in Workspace:GetChildren() do
		if
			team
			and model:IsA("Model")
			and model ~= mine
			and model:GetAttribute("Equipe") == team
			and model:FindFirstChild("HumanoidRootPart")
			and isUp(model)
		then
			table.insert(list, model)
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

-- Cache la tête et le torse de l'allié regardé, comme pour notre propre personnage.
local function hide(model: Model, hidden: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local covers = HIDDEN[part.Name] or part:FindFirstAncestorOfClass("Accessory") ~= nil
			part.LocalTransparencyModifier = if hidden and covers then 1 else 0
		end
	end
end

local function watch(model: Model?)
	if target and target.Parent then
		hide(target, false)
	end
	target = model
	EnemyBars.watched = model
	refreshAt = 0
	drop = 0
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		height, turn = 1.5, root.CFrame.Rotation
	end
end

-- L'allié suivant (1) ou précédent (-1)
function Spectator.change(step: number)
	local list = allies()
	if CameraController.spectating and #list > 0 then
		local index = table.find(list, target :: any) or 0
		local wanted = list[(index - 1 + step) % #list + 1]
		if wanted ~= target then
			watch(wanted)
		end
	end
end

function Spectator.humanoid(): Humanoid?
	return if CameraController.spectating and target then target:FindFirstChildOfClass("Humanoid") else nil
end

-- Faux quand l'allié regardé vient de tomber à son tour
function Spectator.watching(): boolean
	return target ~= nil and isUp(target)
end

local function stop()
	watch(nil)
	CameraController.spectating = false
end

-- Le bras plié passerait devant le gant, comme sur notre propre vue (voir CameraController).
local function hideFoldedArms(model: Model)
	for _, side in { "Left", "Right" } do
		local upper = model:FindFirstChild(side .. "UpperArm")
		local lower = model:FindFirstChild(side .. "LowerArm")
		if upper and lower and upper:IsA("BasePart") and lower:IsA("BasePart") then
			local folded = upper.CFrame.UpVector:Dot(lower.CFrame.UpVector) < 0.9
			upper.LocalTransparencyModifier = if folded then 1 else 0
		end
	end
end

local function update(dt: number)
	local down = Place.inMatch and LocalFighter.isKnockedOut() and not EndScreen.visible
	if not down then
		downSince = nil
		if CameraController.spectating then
			stop()
		end
		return
	end
	local since = downSince or os.clock()
	downSince = since
	if os.clock() - since < KNOCKOUT_VIEW then
		return
	end
	if not Spectator.watching() then
		local list = allies()
		if #list > 0 then
			watch(list[1])
			CameraController.spectating = true
		end
	end

	local camera = Workspace.CurrentCamera
	if not camera or not CameraController.spectating then
		return
	end
	-- Notre propre personnage est par terre : Roblox le cache en première personne, mais on le voit d'ici.
	local mine = LocalFighter.current
	if mine then
		for _, part in mine.Character:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 0
			end
		end
	end
	local root = target and target:FindFirstChild("HumanoidRootPart")
	local head = target and target:FindFirstChild("Head")
	if not target or not root or not head or not root:IsA("BasePart") or not head:IsA("BasePart") then
		camera.CFrame = view -- l'allié vient de quitter le jeu
		return
	end
	if Spectator.watching() then
		if os.clock() >= refreshAt then
			refreshAt = os.clock() + REFRESH_STEP
			hide(target, true) -- les gants et les accessoires arrivent parfois plus tard
		end
		hideFoldedArms(target)
		local smooth = 1 - math.exp(-16 * dt)
		local angle: number = target:GetAttribute("Regard") :: any or 0
		turn = turn:Lerp(root.CFrame.Rotation * CFrame.Angles(math.rad(angle), 0, 0), smooth)
		height += (math.clamp(head.Position.Y - root.Position.Y, 0, 1.6) - height) * smooth
		view = CFrame.new(root.Position + Vector3.new(0, height, 0)) * turn * CFrame.new(0, 0, -EYE_FORWARD)
	else
		-- Le dernier allié vient de tomber : la vue reste où elle est jusqu'à la manche suivante.
		hide(target, false)
		view = CFrame.new(root.Position + Vector3.new(0, 1.5, 0)) * turn * CFrame.new(0, 0, 7)
	end
	camera.CFrame = view
	camera.Focus = view * CFrame.new(0, 0, -1)
	camera.FieldOfView = ClientSettings.values.FieldOfView
end

-- Baisse les bras de l'allié pendant sa course, comme sur sa propre vue : sinon ils cachent l'écran.
local function lowerArms(dt: number)
	local waist = target and target:FindFirstChild("Waist", true)
	local humanoid = Spectator.humanoid()
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not waist or not animator or not (waist:IsA("AnimationConstraint") or waist:IsA("Motor6D")) then
		return
	end
	local running = false
	for _, track in animator:GetPlayingAnimationTracks() do
		local animation = track.Animation
		running = running or (animation ~= nil and string.match(animation.AnimationId, "%d+$") == RUN and track.WeightTarget > 0.5)
	end
	drop += ((if running then Config.Camera.RunArmsDrop else 0) - drop) * (1 - math.exp(-18 * dt))
	local joint = waist :: AnimationConstraint
	joint.Transform = CFrame.new(0, -drop, 0) * joint.Transform
end

-- Annonce si on regarde vers le haut ou vers le bas, pour ceux qui voient par nos yeux.
local sentAt, sentAngle = 0, 0
local function sendLook()
	if not Place.inMatch or CameraController.spectating or os.clock() - sentAt < SEND_STEP then
		return
	end
	local angle = math.deg(math.asin(math.clamp(CameraController.look().Y, -1, 1)))
	if math.abs(angle - sentAngle) >= SEND_ANGLE then
		sentAt, sentAngle = os.clock(), angle
		ReplicatedStorage.Remotes.Regard:FireServer(angle)
	end
end

local function createPanel(gui: ScreenGui)
	local panel = Ui.panel(gui, UDim2.new(0.5, 0, 1, -84), UDim2.fromOffset(300, 62), Ui.BLUE)
	panel.Name = "Spectateur"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	Ui.autoScale(panel)
	local small = Ui.label(panel, "TU REGARDES", UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 18), 13)
	small.TextColor3 = Ui.SKY
	small.TextXAlignment = Enum.TextXAlignment.Center
	local name = Ui.title(panel, "", UDim2.fromOffset(8, 24), UDim2.new(1, -16, 0, 32), 22)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local arrows = {}
	for _, side in { { Text = "<", X = -68, Step = -1, Key = "Garde" }, { Text = ">", X = 306, Step = 1, Key = "Poing" } } do
		local item = Ui.button(panel, "", UDim2.fromOffset(side.X, 0), UDim2.fromOffset(62, 62), Ui.PINK, function()
			Spectator.change(side.Step)
		end)
		local arrow = Ui.title(item, side.Text, UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 34), 28)
		local key = Ui.label(item, "", UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 18), 11)
		key.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(arrows, { Item = item, Arrow = arrow, Key = key, Action = side.Key })
	end
	RunService.RenderStepped:Connect(function()
		panel.Visible = CameraController.spectating and Spectator.watching()
		local model = target
		if not panel.Visible or not model then
			return
		end
		local player = Players:GetPlayerFromCharacter(model)
		name.Text = Ui.upper(if player then player.DisplayName else model.Name)
		local several = #allies() > 1
		local keyboard = Ui.isKeyboard()
		for _, side in arrows do
			side.Item.Visible = several
			side.Key.Text = if keyboard then ClientSettings.keyName(side.Action) else ""
			side.Arrow.Position = UDim2.fromOffset(0, if keyboard then 4 else 14)
		end
	end)
end

function Spectator.start(gui: ScreenGui)
	createPanel(gui)
	RunService.PreSimulation:Connect(lowerArms)
	-- Après CameraController, qui laisse alors la caméra tranquille
	RunService:BindToRenderStep("RumblersSpectator", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		update(dt)
		sendLook()
	end)
end

return Spectator
