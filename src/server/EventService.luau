--!strict
-- E9-2 Basant night: a weekly event (Config.Basant). While it runs:
--   * the server sets night lighting and puts a light on every flying kite (everyone sees the same),
--   * every cut and loot in this server fills a shared goal bar,
--   * when the bar fills, every player in the server gets the reward (once per player per week).
-- Clients read ReplicatedStorage attributes: Basant, BasantStarts, BasantEnds, BasantProgress, BasantGoal,
-- BasantDone. Fireworks are a client-only effect.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Progression = require(Shared:WaitForChild("Progression"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local B = Config.Basant

local EventService = {}

local active = false
local progress = 0
local done = false
local forcedEnds: number? = nil -- set by the debug event
local savedClock: number? = nil
local kiteEvents: RemoteEvent? = nil
local kitesConnection: RBXScriptConnection? = nil

local function window(now: number): (boolean, number, number)
	if forcedEnds then
		if now < forcedEnds then
			return true, forcedEnds - B.DebugDurationMinutes * 60, forcedEnds
		end
		forcedEnds = nil
	end
	return Progression.EventWindow(now, B.WeekDay, B.StartHourUtc, B.DurationMinutes)
end

local function publish()
	ReplicatedStorage:SetAttribute("Basant", active)
	ReplicatedStorage:SetAttribute("BasantProgress", progress)
	ReplicatedStorage:SetAttribute("BasantGoal", B.Goal)
	ReplicatedStorage:SetAttribute("BasantDone", done)
end

--------------------------------------------------------------------------------
-- Lit kites
--------------------------------------------------------------------------------

local function lightKite(kite: Instance)
	local part = if kite:IsA("BasePart") then kite else kite:FindFirstChildWhichIsA("BasePart", true)
	if not part or part:FindFirstChild("BasantLight") then
		return
	end
	local light = Instance.new("PointLight")
	light.Name = "BasantLight"
	light.Range = B.KiteLightRange
	light.Brightness = B.KiteLightBrightness
	light.Color = if part:IsA("BasePart") then part.Color:Lerp(Color3.new(1, 0.9, 0.6), 0.4) else Color3.new(1, 0.9, 0.6)
	light.Parent = part
end

local function setLights(on: boolean)
	local folder = workspace:FindFirstChild("Kites")
	if kitesConnection then
		kitesConnection:Disconnect()
		kitesConnection = nil
	end
	if not on then
		for _, name in { "Kites", "LooseKites" } do
			local f = workspace:FindFirstChild(name)
			for _, light in (if f then f:GetDescendants() else {}) do
				if light.Name == "BasantLight" then
					light:Destroy()
				end
			end
		end
		return
	end
	if not folder then
		return
	end
	for _, kite in folder:GetChildren() do
		lightKite(kite)
	end
	do
		kitesConnection = folder.ChildAdded:Connect(function(kite)
			task.defer(lightKite, kite) -- after KiteService has finished building it
		end)
	end
end

--------------------------------------------------------------------------------
-- Start, end, goal
--------------------------------------------------------------------------------

local function begin(starts: number, ends: number)
	active, progress, done = true, 0, false
	ReplicatedStorage:SetAttribute("BasantStarts", starts)
	ReplicatedStorage:SetAttribute("BasantEnds", ends)
	savedClock = Lighting.ClockTime
	Lighting.ClockTime = B.ClockTime
	setLights(true)
	publish()
end

local function finish()
	active = false
	if savedClock then
		Lighting.ClockTime = savedClock
		savedClock = nil
	end
	setLights(false)
	publish()
end

local function reward()
	done = true
	publish()
	local week = Progression.WeekId(os.time())
	for _, player in Players:GetPlayers() do
		if DataService.GrantEventReward(player, week, B.RewardCoins, B.RewardCapsules) then
			Analytics.Custom(player, "BasantGoal")
			if kiteEvents then
				kiteEvents:FireClient(player, "BasantGoal", B.RewardCoins, B.RewardCapsules)
			end
		elseif kiteEvents then
			kiteEvents:FireClient(player, "BasantGoal", 0, 0) -- already rewarded this week
		end
	end
end

local function onRecord(_player: Player, event: string)
	if not active or done then
		return
	end
	local points = if event == "Cut" then B.CutPoints elseif event == "Loot" then B.LootPoints else 0
	if points <= 0 then
		return
	end
	progress = math.min(B.Goal, progress + points)
	publish()
	if progress >= B.Goal then
		reward()
	end
end

function EventService.IsActive(): boolean
	return active
end

function EventService.Force()
	forcedEnds = os.time() + B.DebugDurationMinutes * 60
	if active then
		finish()
	end
end

function EventService.Start()
	kiteEvents = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent
	DataService.OnRecord = onRecord
	local debugFolder = ServerStorage:FindFirstChild("Debug")
	local forceEvent = debugFolder and debugFolder:FindFirstChild("ForceBasant")
	if forceEvent and forceEvent:IsA("BindableEvent") then
		forceEvent.Event:Connect(EventService.Force)
	end

	publish()
	task.spawn(function()
		while true do
			local now = os.time()
			local running, starts, ends = window(now)
			if running and not active then
				begin(starts, ends)
			elseif not running and active then
				finish()
			end
			if not running then
				-- Next start, for the HUD countdown.
				ReplicatedStorage:SetAttribute("BasantStarts", starts)
				ReplicatedStorage:SetAttribute("BasantEnds", ends)
			end
			task.wait(1)
		end
	end)
end

return EventService
