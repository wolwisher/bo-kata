--!strict
-- Server-authoritative wind (E1-3). Picks a new direction and speed every 2–4 minutes,
-- blends to it smoothly, and adds small gusts and a height gradient.
-- Clients only see the result through attributes on ReplicatedStorage (for the UI);
-- no client value ever feeds back into the physics.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local W = Config.Wind

local WindService = {}

local rng = Random.new()
local noiseSeed = rng:NextNumber(0, 1000)

-- Angles are radians around Y; direction = (cos a, 0, sin a) is where the wind blows TO.
local fromAngle = 0
local toAngle = 0
local fromSpeed = W.StartSpeed
local toSpeed = W.StartSpeed
local transitionStart = 0
local nextChangeAt = 0

local currentAngle = 0
local currentSpeed = W.StartSpeed
local stormUntil = 0
local S = Config.Storm
local lastReplicate = -math.huge
local started = false

local function shortestAngleDelta(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function changeInterval(): number
	local override = Config.Debug.StudioWindIntervalOverride
	if override and RunService:IsStudio() then
		return override
	end
	return rng:NextNumber(W.MinChangeInterval, W.MaxChangeInterval)
end

local function scheduleChange(now: number, newAngle: number, newSpeed: number)
	fromAngle = currentAngle
	fromSpeed = currentSpeed
	toAngle = newAngle
	toSpeed = newSpeed
	transitionStart = now
	nextChangeAt = now + changeInterval()

	ReplicatedStorage:SetAttribute("WindTargetDirection", Vector3.new(math.cos(newAngle), 0, math.sin(newAngle)))
	ReplicatedStorage:SetAttribute("WindTargetSpeed", newSpeed)
	ReplicatedStorage:SetAttribute("WindNextChange", workspace:GetServerTimeNow() + (nextChangeAt - now))

	if Config.Debug.LogWindChanges then
		print(
			string.format(
				"[Wind] New wind: %.1f studs/s toward %d°, next change in %ds",
				newSpeed,
				math.floor(math.deg(newAngle) % 360 + 0.5),
				math.floor(nextChangeAt - now + 0.5)
			)
		)
	end
end

-- E9-1: an Aandhi storm. Clients read the "Storm" attribute on ReplicatedStorage.
local function startStorm(now: number)
	stormUntil = now + S.Duration
	ReplicatedStorage:SetAttribute("Storm", true)
	ReplicatedStorage:SetAttribute("StormEnds", workspace:GetServerTimeNow() + S.Duration)
	if Config.Debug.LogWindChanges then
		print(string.format("[Wind] Aandhi storm for %ds!", S.Duration))
	end
end

local function pickNewWind(now: number)
	local maxDelta = math.rad(W.MaxDirectionChangeDeg)
	local newAngle = (currentAngle + rng:NextNumber(-maxDelta, maxDelta)) % (2 * math.pi)
	local newSpeed = rng:NextNumber(W.MinSpeed, W.MaxSpeed)
	scheduleChange(now, newAngle, newSpeed)
	if now >= stormUntil and rng:NextNumber() < S.ChancePerWindChange then
		startStorm(now)
	end
end

function WindService.IsStorm(): boolean
	return os.clock() < stormUntil
end

function WindService.ForceStorm()
	startStorm(os.clock())
end

local function step()
	local now = os.clock()
	if now >= nextChangeAt then
		pickNewWind(now)
	end
	if stormUntil > 0 and now >= stormUntil then
		stormUntil = 0
		ReplicatedStorage:SetAttribute("Storm", false)
	end

	local t = smoothstep((now - transitionStart) / W.TransitionTime)
	currentAngle = fromAngle + shortestAngleDelta(fromAngle, toAngle) * t
	currentSpeed = fromSpeed + (toSpeed - fromSpeed) * t

	if now - lastReplicate >= W.ReplicateInterval then
		lastReplicate = now
		ReplicatedStorage:SetAttribute("WindDirection", WindService.GetDirection())
		ReplicatedStorage:SetAttribute("WindSpeed", currentSpeed)
	end
end

-- Unit vector the wind blows toward (horizontal).
function WindService.GetDirection(): Vector3
	return Vector3.new(math.cos(currentAngle), 0, math.sin(currentAngle))
end

-- Base speed with no gusts or height effect.
function WindService.GetBaseSpeed(): number
	return currentSpeed
end

-- Full wind velocity at a world position: base wind, gusts, and height gradient.
function WindService.GetWindAt(position: Vector3): Vector3
	local storm = WindService.IsStorm()
	local gustAmplitude = W.GustAmplitude * (if storm then S.GustMultiplier else 1)
	local gust = 1 + gustAmplitude * math.noise(os.clock() * W.GustFrequency, noiseSeed)
	local heightAbove = math.max(0, position.Y - W.ReferenceHeight)
	local heightMul = math.min(W.MaxHeightMultiplier, 1 + W.HeightGainPer100Studs * heightAbove / 100)
	local stormMul = if storm then S.SpeedMultiplier else 1
	return WindService.GetDirection() * (currentSpeed * gust * heightMul * stormMul)
end

-- Start a new wind change now (used by the Studio debug event).
function WindService.ForceChange()
	pickNewWind(os.clock())
end

function WindService.Start()
	if started then
		return
	end
	started = true

	local now = os.clock()
	currentAngle = rng:NextNumber(0, 2 * math.pi)
	currentSpeed = W.StartSpeed
	scheduleChange(now, currentAngle, W.StartSpeed)
	ReplicatedStorage:SetAttribute("WindDirection", WindService.GetDirection())
	ReplicatedStorage:SetAttribute("WindSpeed", currentSpeed)

	RunService.Heartbeat:Connect(step)

	local debugFolder = ServerStorage:FindFirstChild("Debug")
	local forceEvent = debugFolder and debugFolder:FindFirstChild("ForceWindChange")
	if forceEvent and forceEvent:IsA("BindableEvent") then
		forceEvent.Event:Connect(WindService.ForceChange)
	end
	local stormEvent = debugFolder and debugFolder:FindFirstChild("ForceStorm")
	if stormEvent and stormEvent:IsA("BindableEvent") then
		stormEvent.Event:Connect(WindService.ForceStorm)
	end
	ReplicatedStorage:SetAttribute("Storm", false)
end

return WindService
