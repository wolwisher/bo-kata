--!strict
-- E3-3: ride zip lines from rooftops down to the street. Movement of your own character is
-- client-side in Roblox anyway; nothing here affects rewards or fights.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Z = Config.ZipLine

local player = Players.LocalPlayer
local riding = false

local function ride(startPos: Vector3, endPos: Vector3)
	if riding then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		return
	end
	riding = true
	humanoid.PlatformStand = true

	local path = endPos - startPos
	local length = path.Magnitude
	local direction = path / length
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local facing = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	local hang = Vector3.new(0, -3, 0) -- hang below the cable
	local travelled = 0

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		if humanoid.Health <= 0 or not root:IsDescendantOf(workspace) then
			connection:Disconnect()
			riding = false
			return
		end
		travelled = math.min(length, travelled + Z.Speed * dt)
		local position = startPos + direction * travelled + hang
		root.CFrame = CFrame.lookAt(position, position + facing)
		root.AssemblyLinearVelocity = direction * Z.Speed
		if travelled >= length then
			connection:Disconnect()
			root.CFrame = CFrame.lookAt(endPos + Vector3.new(0, -Z.DropAtEnd, 0), endPos + Vector3.new(0, -Z.DropAtEnd, 0) + facing)
			root.AssemblyLinearVelocity = facing * 10
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			riding = false
		end
	end)
end

local function hook(post: Instance)
	local prompt = post:FindFirstChildOfClass("ProximityPrompt")
	local startPos = post:GetAttribute("Start")
	local endPos = post:GetAttribute("End")
	if not prompt or typeof(startPos) ~= "Vector3" or typeof(endPos) ~= "Vector3" then
		return
	end
	prompt.Triggered:Connect(function(who: Player)
		if who == player then
			ride(startPos, endPos)
		end
	end)
end

for _, post in CollectionService:GetTagged(Z.Tag) do
	hook(post)
end
CollectionService:GetInstanceAddedSignal(Z.Tag):Connect(hook)

player.CharacterAdded:Connect(function()
	riding = false
end)
