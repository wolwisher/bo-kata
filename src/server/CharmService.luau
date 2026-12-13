--!strict
-- E15-1 sky charms. While anyone is flying, a charm appears every Config.Charms.Every seconds beside a random
-- flying kite (so it is always in reach by steering). The first kite whose centre comes within Radius takes
-- it; the server checks every kite position (KiteService.GetLines), so clients can't fake a catch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Progression = require(Shared:WaitForChild("Progression"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local C = Config.Charms

local CharmService = {}

type Charm = { part: BasePart, kind: string, expires: number }

local charms: { Charm } = {}
local rng = Random.new()
local folder: Folder? = nil
local events: RemoteEvent? = nil

local function makePart(kind: string, position: Vector3): BasePart
	local def = C.Kinds[kind]
	local part = Instance.new("Part")
	part.Name = "Charm" .. kind
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(3, 3, 3)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = def.Color
	part.Transparency = 0.15
	part.Position = position
	local light = Instance.new("PointLight")
	light.Color = def.Color
	light.Range = 14
	light.Brightness = 2
	light.Parent = part
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(44, 44)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 400
	gui.LightInfluence = 0
	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	icon.Text = def.Icon
	icon.Parent = gui
	gui.Parent = part
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = def.Color
	sparkle.Parent = part
	part.Parent = folder
	return part
end

local function spawnOne()
	local lines = KiteService.GetLines()
	if #lines == 0 or #charms >= C.Max then
		return
	end
	local near = lines[rng:NextInteger(1, #lines)]
	local angle = rng:NextNumber(0, math.pi * 2)
	local distance = rng:NextNumber(C.Distance.Min, C.Distance.Max)
	local y = math.max(C.MinY, near.kite.Y + rng:NextNumber(C.Height.Min, C.Height.Max))
	local position = Vector3.new(near.kite.X + math.cos(angle) * distance, y, near.kite.Z + math.sin(angle) * distance)
	local kind = Progression.WeightedPick(C.Weights, C.Order, rng:NextNumber()) or "Coins"
	table.insert(charms, { part = makePart(kind, position), kind = kind, expires = os.clock() + C.Lifetime })
end

local function step()
	local now = os.clock()
	local lines = KiteService.GetLines()
	local i = 1
	while i <= #charms do
		local charm = charms[i]
		local taker: Player? = nil
		if now < charm.expires then
			local best = C.Radius
			for _, line in lines do
				local d = (line.kite - charm.part.Position).Magnitude
				if d <= best then
					best = d
					taker = line.player
				end
			end
		end
		if taker or now >= charm.expires then
			if taker then
				local def = C.Kinds[charm.kind]
				DataService.CatchCharm(taker, def.Coins, def.XP, def.Capsules)
				if events then
					events:FireAllClients("Charm", taker.UserId, charm.kind, charm.part.Position)
				end
			end
			charm.part:Destroy()
			table.remove(charms, i)
		else
			-- a gentle bob so it catches the eye
			charm.part.CFrame = CFrame.new(charm.part.Position + Vector3.new(0, math.sin(now * 2 + i) * 0.04, 0))
			i += 1
		end
	end
end

function CharmService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent
	local f = Instance.new("Folder")
	f.Name = "Charms"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		local nextSpawn = os.clock() + C.Every
		while true do
			task.wait(0.15)
			step()
			if os.clock() >= nextSpawn then
				nextSpawn = os.clock() + C.Every
				spawnOne()
			end
		end
	end)
end

return CharmService
