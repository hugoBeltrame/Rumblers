--!strict
-- Les titres : le texte coloré au-dessus de la tête des joueurs, seulement au lobby. Le serveur écrit le titre porté
-- dans l'attribut « Titre » du personnage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Place = require(script.Parent.Place)
local Skins = require(script.Parent.Skins)
local Ui = require(script.Parent.Ui)

local MAX_DISTANCE = 70
local CHECK_STEP = 0.25

type Shown = { Gui: BillboardGui, Character: Model, Id: string }

local Titles = {}

-- Le texte d'un titre, dégradé de sa première couleur à la deuxième.
function Titles.label(parent: Instance, item: Cosmetics.Item, position: UDim2, size: UDim2, dark: boolean?): TextLabel
	local label = Ui.title(parent, Ui.upper(item.Name), position, size, 20)
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 34
	limit.Parent = label
	local stroke = Ui.glowText(label, Ui.INK, 2.5)
	stroke.Transparency = 0
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = label
	local function paint()
		local colors = Skins.colors(item)
		local first, second = colors[1], colors[2]
		if dark then
			first, second = first:Lerp(Ui.GREY, 0.6), second:Lerp(Ui.GREY, 0.6)
		end
		gradient.Color = ColorSequence.new(first, second)
	end
	paint()
	if item.Arc then
		local connection = RunService.Heartbeat:Connect(paint)
		label.Destroying:Once(function()
			connection:Disconnect()
		end)
	end
	return label
end

local shown: { [Player]: Shown } = {}

local function remove(player: Player)
	local old = shown[player]
	if old then
		shown[player] = nil
		old.Gui:Destroy()
	end
end

local function update(player: Player, lobby: boolean)
	local character = player.Character
	local id = character and character:GetAttribute("Titre")
	local head = character and character:FindFirstChild("Head")
	-- « Equipe » : il est en match, même si on le voit d'ici.
	local item = if typeof(id) == "string" then Cosmetics.BY_ID[id] else nil
	if not lobby or not character or not head or not item or item.Kind ~= "Titre" or character:GetAttribute("Equipe") then
		remove(player)
		return
	end
	local old = shown[player]
	if old and old.Character == character and old.Id == id and old.Gui.Adornee == head then
		return
	end
	remove(player)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Titre"
	gui.Adornee = head :: BasePart
	gui.Size = UDim2.new(7, 0, 0.9, 0) -- en studs : il rétrécit avec la distance
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.7, 0) -- au-dessus du pseudo
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	Titles.label(gui, item, UDim2.new(), UDim2.fromScale(1, 1))
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	shown[player] = { Gui = gui, Character = character, Id = id :: string }
end

function Titles.start()
	Players.PlayerRemoving:Connect(remove)
	task.spawn(function()
		while true do
			local lobby = Place.inLobby()
			for _, player in Players:GetPlayers() do
				-- Le jeu est à la première personne : on voit le sien dans l'inventaire.
				if player ~= Players.LocalPlayer then
					update(player, lobby)
				end
			end
			task.wait(CHECK_STEP)
		end
	end)
end

return Titles
