--!strict
-- E14-1 daily streak calendar. DataService pays the login reward and sets DailyPaid (a time) and LoginStreak;
-- this script then shows the week of 7 days: done days ticked, today highlighted with its reward, later days dim.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("Daily") :: ScreenGui
local panel = gui:WaitForChild("Panel") :: Frame
local title = panel:WaitForChild("Title") :: TextLabel
local message = panel:WaitForChild("Message") :: TextLabel
local tiles = panel:WaitForChild("Tiles") :: Frame
local close = panel:WaitForChild("Close") :: TextButton
local collect = panel:WaitForChild("Collect") :: TextButton

local DONE = Color3.fromRGB(40, 70, 55)
local TODAY = Color3.fromRGB(95, 75, 25)
local NEXT = Color3.fromRGB(41, 46, 66)

local shownAt = 0

local function hide()
	gui.Enabled = false
end

local function show()
	local streak = player:GetAttribute("LoginStreak")
	if typeof(streak) ~= "number" or streak < 1 then
		return
	end
	local week = Progression.DailyCalendar(streak, Config.Daily)
	for i, tile in week do
		local frame = tiles:FindFirstChild("Day" .. i) :: Frame?
		if frame then
			(frame:WaitForChild("DayName") :: TextLabel).Text = "Day " .. tile.Day;
			(frame:WaitForChild("Icon") :: TextLabel).Text = if tile.Capsules > 0 then "🎁" else "💰"
			local reward = frame:WaitForChild("Reward") :: TextLabel
			reward.Text = if tile.Capsules > 0 then string.format("%d +🎁", tile.Coins) else tostring(tile.Coins)
			local check = frame:WaitForChild("Check") :: TextLabel
			check.Text = if tile.State == "done" then "✓" elseif tile.State == "today" then "TODAY" else ""
			check.TextColor3 = if tile.State == "today" then Color3.fromRGB(255, 215, 90) else Color3.fromRGB(115, 230, 140)
			frame.BackgroundColor3 = if tile.State == "done" then DONE elseif tile.State == "today" then TODAY else NEXT
			frame.BackgroundTransparency = if tile.State == "next" then 0.35 else 0;
			(frame:WaitForChild("Stroke") :: UIStroke).Enabled = tile.State == "today"
		end
	end
	local coins, capsules = Progression.DailyReward(streak, Config.Daily)
	title.Text = string.format("Day %d streak!", streak)
	message.Text = if capsules > 0
		then string.format("+%d coins and %d capsule%s", coins, capsules, if capsules == 1 then "" else "s")
		else string.format("+%d coins", coins)
	gui.Enabled = true
	panel.Size = UDim2.new(0.8, 0, 0, 260)
	TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(0.94, 0, 0, 304) }):Play()
	local mine = os.clock()
	shownAt = mine
	task.delay(Config.Daily.ShowSeconds, function()
		if shownAt == mine then
			hide()
		end
	end)
end

close.Activated:Connect(hide)
collect.Activated:Connect(hide)

-- Wait for the tutorial to be over before the first popup, so new players aren't buried in panels.
local function showWhenFree()
	local waited = 0
	while player:GetAttribute("TutorialDone") ~= true and waited < 120 do
		task.wait(1)
		waited += 1
	end
	show()
end

player:GetAttributeChangedSignal("DailyPaid"):Connect(function()
	task.spawn(showWhenFree)
end)
if player:GetAttribute("DailyPaid") ~= nil then
	task.spawn(showWhenFree)
end
