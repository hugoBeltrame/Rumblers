--!strict
-- Des pas discrets, à la place du bruit de course de Roblox. Un pas tous les quelques mètres parcourus au sol.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MovementController = require(script.Parent.MovementController)
local Sounds = require(script.Parent.Sounds)

local STRIDE = 9 -- distance entre deux pas
local MIN_SPEED = 5

local Footsteps = {}
local travelled: { [Player]: number } = {}

local function update(player: Player, dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return
	end
	local default = root:FindFirstChild("Running")
	if default and default:IsA("Sound") then
		default.Volume = 0
	end
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local mine = player == Players.LocalPlayer
	if speed < MIN_SPEED or humanoid.FloorMaterial == Enum.Material.Air or (mine and MovementController.mode == "Slide") then
		return
	end
	local distance = (travelled[player] or 0) + speed * dt
	if distance >= STRIDE then
		distance = 0
		if mine then
			Sounds.play("Step")
		else
			Sounds.playAt("Step", root.Position - Vector3.yAxis * 3)
		end
	end
	travelled[player] = distance
end

function Footsteps.start()
	Players.PlayerRemoving:Connect(function(player)
		travelled[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt)
		for _, player in Players:GetPlayers() do
			update(player, dt)
		end
	end)
end

return Footsteps
