--!strict
-- In-Studio self-test. Start a test (Play or Start Server), then in the server command bar run:
--     game.ServerStorage.Debug.RunSelfTest:Fire()
-- It checks the live game (map, services, data, events) and prints PASS / FAIL lines to the Output.
-- It changes nothing that saves, apart from briefly starting a storm round and a Basant night.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SelfTest = {}

local function run()
	local passed, failed = 0, 0
	local function check(name: string, ok: boolean, detail: string?)
		if ok then
			passed += 1
			print("[SelfTest] PASS " .. name)
		else
			failed += 1
			warn("[SelfTest] FAIL " .. name .. (if detail then " (" .. detail .. ")" else ""))
		end
	end

	-- Map
	local roofs = CollectionService:GetTagged(Config.Rooftop.Tag)
	check("20 rooftops tagged", #roofs == 20, tostring(#roofs))
	local pads = 0
	for _, zone in CollectionService:GetTagged(Config.Launch.ZoneTag) do
		if zone:GetAttribute("RooftopId") ~= nil then
			pads += 1
		end
	end
	check("a launch pad per rooftop", pads == #roofs, pads .. " pads")
	local city = workspace:FindFirstChild("City")
	local ring = city and city:FindFirstChild(Config.Duel.PadFolder)
	check("duel ring has 2 pads", ring ~= nil and ring:FindFirstChild("DuelPad1") ~= nil and ring:FindFirstChild("DuelPad2") ~= nil)
	local board = city and city:FindFirstChild(Config.Leaderboard.BoardName)
	check("weekly board has its SurfaceGui", board ~= nil and board:FindFirstChild("Board") ~= nil)
	check("zip lines tagged", #CollectionService:GetTagged(Config.ZipLine.Tag) == #roofs)

	-- Wind
	local speed = ReplicatedStorage:GetAttribute("WindSpeed")
	check("wind speed published", typeof(speed) == "number" and speed > 0, tostring(speed))
	check("wind direction published", typeof(ReplicatedStorage:GetAttribute("WindDirection")) == "Vector3")

	-- Players
	local players = Players:GetPlayers()
	check("at least one player in the test", #players > 0)
	for _, player in players do
		local tag = player.Name .. ": "
		check(tag .. "data loaded", player:GetAttribute("DataLoaded") == true)
		check(tag .. "has a rooftop", typeof(player:GetAttribute("RooftopId")) == "number")
		check(tag .. "has coins attribute", typeof(player:GetAttribute("Coins")) == "number")
		check(tag .. "has leaderstats", player:FindFirstChild("leaderstats") ~= nil)
		check(tag .. "has today's quests", typeof(player:GetAttribute("Quests")) == "string")
		local roofId = player:GetAttribute("RooftopId")
		for _, roof in roofs do
			if roof:GetAttribute("RooftopId") == roofId then
				check(tag .. "roof shows owner", roof:GetAttribute("OwnerUserId") == player.UserId)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and roof:IsA("BasePart") then
					local flat = Vector3.new(root.Position.X - roof.Position.X, 0, root.Position.Z - roof.Position.Z)
					check(tag .. "standing on own roof", flat.Magnitude < 16, string.format("%.0f studs away", flat.Magnitude))
				end
			end
		end
	end

	-- Events (storm, Basant)
	local debugFolder = ServerStorage:FindFirstChild("Debug")
	local storm = debugFolder and debugFolder:FindFirstChild("ForceStorm")
	if storm and storm:IsA("BindableEvent") then
		storm:Fire()
		task.wait(1)
		check("storm round starts", ReplicatedStorage:GetAttribute("Storm") == true)
	end
	local basant = debugFolder and debugFolder:FindFirstChild("ForceBasant")
	if basant and basant:IsA("BindableEvent") then
		basant:Fire()
		task.wait(2.5)
		check("Basant night starts", ReplicatedStorage:GetAttribute("Basant") == true)
		check("Basant makes it night", math.abs(Lighting.ClockTime - Config.Basant.ClockTime) < 0.01, tostring(Lighting.ClockTime))
	end

	print(string.format("[SelfTest] done: %d passed, %d failed", passed, failed))
end

function SelfTest.Start()
	local debugFolder = ServerStorage:FindFirstChild("Debug")
	local event = debugFolder and debugFolder:FindFirstChild("RunSelfTest")
	if event and event:IsA("BindableEvent") then
		event.Event:Connect(function()
			task.spawn(run)
		end)
	end
end

return SelfTest
