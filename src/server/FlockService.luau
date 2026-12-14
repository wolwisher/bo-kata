--!strict
-- E15-3 pigeon flocks (kabootar). While anyone is flying, every Config.Flocks.Every seconds a V of pigeons
-- crosses the sky through a random flying kite's height. A kite whose centre comes within Radius of the flock
-- gets spooked: it wobbles for WobbleSeconds (KiteService.Spook). Each flock spooks a kite once. Steer clear,
-- or lure the flock into a rival's kite.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))

local F = Config.Flocks

local FlockService = {}

local rng = Random.new()
local folder: Folder? = nil
local events: RemoteEvent? = nil

local function bird(model: Model, offset: Vector3): Part
	local body = Instance.new("Part")
	body.Name = "Pigeon"
	body.Size = Vector3.new(1.2, 0.8, 2)
	body.Color = Color3.fromRGB(150, 155, 170)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CastShadow = false
	body:SetAttribute("Offset", offset)
	local wings = Instance.new("Part")
	wings.Name = "Wings"
	wings.Size = Vector3.new(4, 0.2, 1)
	wings.Color = Color3.fromRGB(120, 125, 140)
	wings.Anchored = true
	wings.CanCollide = false
	wings.CanQuery = false
	wings.CanTouch = false
	wings.CastShadow = false
	wings:SetAttribute("Offset", offset + Vector3.new(0, 0.3, 0))
	wings.Parent = model
	body.Parent = model
	return body
end

local function fly()
	local lines = KiteService.GetLines()
	if #lines == 0 or not folder then
		return
	end
	local target = lines[rng:NextInteger(1, #lines)].kite
	local angle = rng:NextNumber(0, 2 * math.pi)
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local y = math.max(F.MinY, target.Y + rng:NextNumber(-F.HeightJitter, F.HeightJitter))
	local start = Vector3.new(target.X, y, target.Z) - dir * F.Distance
	local model = Instance.new("Model")
	model.Name = "PigeonFlock"
	-- A V shape: a leader and pairs behind it.
	for i = 0, F.Birds - 1 do
		local row = math.ceil(i / 2)
		local side = if i == 0 then 0 elseif i % 2 == 1 then 1 else -1
		bird(model, Vector3.new(side * row * 3, rng:NextNumber(-0.6, 0.6), row * 3))
	end
	model.Parent = folder
	if events then
		events:FireAllClients("Flock")
	end
	local spooked: { [Player]: boolean } = {}
	local travelled, t = 0, 0
	local facing = CFrame.lookAt(Vector3.zero, dir)
	while travelled < F.Distance * 2 and model.Parent do
		local dt = task.wait(0.1)
		t += dt
		travelled += F.Speed * dt
		local centre = start + dir * travelled
		local flap = math.sin(t * 14) * 0.5
		local base = CFrame.new(centre) * facing
		for _, part in model:GetChildren() do
			local offset = part:GetAttribute("Offset")
			if part:IsA("BasePart") and typeof(offset) == "Vector3" then
				local cf = base * CFrame.new(offset)
				part.CFrame = if part.Name == "Wings" then cf * CFrame.Angles(0, 0, flap) else cf
			end
		end
		for _, line in KiteService.GetLines() do
			if not spooked[line.player] and (line.kite - centre).Magnitude <= F.Radius then
				spooked[line.player] = true
				KiteService.Spook(line.player, F.WobbleSeconds)
				if events then
					events:FireClient(line.player, "Spooked")
				end
			end
		end
	end
	model:Destroy()
end

function FlockService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent
	local f = Instance.new("Folder")
	f.Name = "Flocks"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		while true do
			task.wait(F.Every + rng:NextNumber(0, F.EveryJitter))
			xpcall(fly, function(err)
				warn("[Flock] " .. tostring(err) .. "\n" .. debug.traceback())
			end)
		end
	end)
end

return FlockService
