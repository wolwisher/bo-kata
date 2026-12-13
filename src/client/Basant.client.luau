--!strict
-- E9-2 Basant night on the client: the HUD timer and shared goal bar, and fireworks (a local effect only).
-- The server owns the event state (ReplicatedStorage attributes set by EventService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local B = Config.Basant

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local frame = hud:WaitForChild("Basant") :: Frame
local label = frame:WaitForChild("Label") :: TextLabel
local sub = frame:WaitForChild("Sub") :: TextLabel
local bar = frame:WaitForChild("Bar") :: Frame
local fill = bar:WaitForChild("Fill") :: Frame

local function num(name: string): number
	local v = ReplicatedStorage:GetAttribute(name)
	return if typeof(v) == "number" then v else 0
end

local function duration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
	if d > 0 then
		return string.format("%dd %dh", d, h)
	elseif h > 0 then
		return string.format("%dh %dm", h, m)
	end
	return string.format("%dm %02ds", m, seconds % 60)
end

local function refresh()
	local active = ReplicatedStorage:GetAttribute("Basant") == true
	local now = workspace:GetServerTimeNow()
	bar.Visible = active
	sub.Visible = not active
	if active then
		local goal = math.max(1, num("BasantGoal"))
		local progress = num("BasantProgress")
		local done = ReplicatedStorage:GetAttribute("BasantDone") == true
		label.Text = if done
			then "Basant: goal reached!"
			else string.format("Basant %d/%d  %s", progress, goal, duration(num("BasantEnds") - now))
		fill.Size = UDim2.fromScale(math.clamp(progress / goal, 0, 1), 1)
	else
		label.Text = "Basant night"
		local starts = num("BasantStarts")
		sub.Text = if starts > 0 then "starts in " .. duration(starts - now) else ""
	end
end

ReplicatedStorage:GetAttributeChangedSignal("BasantProgress"):Connect(refresh)
ReplicatedStorage:GetAttributeChangedSignal("Basant"):Connect(refresh)
task.spawn(function()
	while true do
		refresh()
		task.wait(1)
	end
end)

--------------------------------------------------------------------------------
-- Fireworks: a bright spark that bursts into a ring of coloured particles.
--------------------------------------------------------------------------------

local COLORS = {
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(255, 80, 120),
	Color3.fromRGB(80, 220, 255),
	Color3.fromRGB(140, 255, 120),
	Color3.fromRGB(255, 140, 40),
}

local function firework()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.Focus.Position
	local spread = B.FireworkSpread
	local target = Vector3.new(
		focus.X + (math.random() - 0.5) * spread,
		B.FireworkHeight[1] + math.random() * (B.FireworkHeight[2] - B.FireworkHeight[1]),
		focus.Z + (math.random() - 0.5) * spread
	)
	local color = COLORS[math.random(#COLORS)]

	local spark = Instance.new("Part")
	spark.Anchored = true
	spark.CanCollide = false
	spark.CanQuery = false
	spark.CanTouch = false
	spark.CastShadow = false
	spark.Material = Enum.Material.Neon
	spark.Color = color
	spark.Shape = Enum.PartType.Ball
	spark.Size = Vector3.new(0.6, 0.6, 0.6)
	spark.Position = Vector3.new(target.X, target.Y - 40, target.Z)
	spark.Parent = workspace

	local burst = Instance.new("ParticleEmitter")
	burst.Enabled = false
	burst.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	burst.LightEmission = 1
	burst.Size = NumberSequence.new(0.9, 0)
	burst.Speed = NumberRange.new(28, 36)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Lifetime = NumberRange.new(1, 1.6)
	burst.Drag = 2
	burst.Acceleration = Vector3.new(0, -12, 0)
	burst.Parent = spark

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 0
	light.Brightness = 4
	light.Parent = spark

	local rise = TweenService:Create(spark, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target })
	rise.Completed:Connect(function()
		spark.Transparency = 1
		burst:Emit(80)
		light.Range = 40
		TweenService:Create(light, TweenInfo.new(1.2), { Range = 0 }):Play()
		task.delay(2, function()
			spark:Destroy()
		end)
	end)
	rise:Play()
end

local nextFirework = 0
RunService.Heartbeat:Connect(function()
	if ReplicatedStorage:GetAttribute("Basant") ~= true then
		return
	end
	local t = os.clock()
	if t >= nextFirework then
		nextFirework = t + B.FireworkEverySeconds * (0.6 + math.random() * 0.8)
		firework()
	end
end)
