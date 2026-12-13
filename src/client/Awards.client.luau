--!strict
-- E14-2 achievements panel: 🏆 on the HUD. Rows come from Config.Achievements; progress comes from the
-- Stats and LoginStreak attributes and claimed ones from Achievements (all published by DataService).
-- Rewards are paid by the server the moment a goal is reached; this panel only shows them.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))
local A = Config.Achievements

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local gui = playerGui:WaitForChild("Awards") :: ScreenGui
local panel = gui:WaitForChild("Panel") :: Frame
local list = panel:WaitForChild("List") :: ScrollingFrame
local template = panel:WaitForChild("Template") :: Frame
local message = panel:WaitForChild("Message") :: TextLabel
local close = panel:WaitForChild("Close") :: TextButton
local openButton = hud:WaitForChild("AwardsButton") :: TextButton
local titleRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TitleRequest") :: RemoteEvent

local function decode(name: string): { [string]: any }
	local raw = player:GetAttribute(name)
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(value) == "table" then value else {}
end

local rows: { [string]: Frame } = {}
for i, id in A.Order do
	local row = template:Clone()
	row.Name = "Row_" .. id
	row.LayoutOrder = i
	row.Visible = true
	row.Parent = list
	rows[id] = row
	-- E14-3: wear this achievement as a title on your rooftop sign (tap again to take it off)
	local wear = row:WaitForChild("Wear") :: TextButton
	wear.Activated:Connect(function()
		titleRemote:FireServer(if player:GetAttribute("TitleId") == id then "" else id)
	end)
end

local function refresh()
	if not gui.Enabled then
		return
	end
	local stats: { [string]: number } = {}
	for key, v in decode("Stats") do
		if typeof(v) == "number" then
			stats[key] = v
		end
	end
	local streak = player:GetAttribute("LoginStreak")
	stats.LoginStreak = if typeof(streak) == "number" then streak else 0
	local claimed = decode("Achievements")
	local done = 0
	for _, id in A.Order do
		local def = A.List[id]
		local row = rows[id]
		if def and row then
			local got = claimed[id] == true
			if got then
				done += 1
			end
			local progress = if got then 1 else Progression.AchievementProgress(stats, def)
			local nameLabel = row:WaitForChild("ItemName") :: TextLabel
			nameLabel.Text = def.Name
			local have = math.min(stats[def.Stat] or 0, def.Goal)
			local shown = if def.Stat == "FlightSeconds"
				then string.format("%d / %d min", math.floor(have / 60), math.floor(def.Goal / 60))
				else string.format("%d / %d", math.floor(have), def.Goal)
			local detail = row:WaitForChild("Detail") :: TextLabel
			detail.Text = def.Text .. "  ·  " .. (if got then "Done!" else shown)
			local fill = row:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
			fill.Size = UDim2.new(progress, 0, 1, 0)
			local reward = row:WaitForChild("Reward") :: TextLabel
			reward.Text = if got
				then "✓"
				else ("+" .. def.Coins .. (if def.Capsules > 0 then " +🎁" else ""))
			reward.TextColor3 = if got then Color3.fromRGB(115, 230, 140) else Color3.fromRGB(255, 215, 100)
			reward.Visible = not got
			local wear = row:WaitForChild("Wear") :: TextButton
			local worn = player:GetAttribute("TitleId") == id
			wear.Visible = got
			wear.Text = if worn then "WORN ✓" else "WEAR"
			wear.BackgroundColor3 = if worn then Color3.fromRGB(115, 230, 140) else Color3.fromRGB(255, 196, 0)
			row.BackgroundTransparency = if got then 0 else 0.15
			row.BackgroundColor3 = if got then Color3.fromRGB(40, 70, 55) else Color3.fromRGB(41, 46, 66)
		end
	end
	local title = player:GetAttribute("Title")
	message.Text = string.format("%d of %d unlocked", done, #A.Order)
		.. (if typeof(title) == "string" and title ~= "" then "  ·  Title: " .. title else "  ·  Unlock one to wear its title")
end

openButton.Activated:Connect(function()
	gui.Enabled = not gui.Enabled
	refresh()
end)
close.Activated:Connect(function()
	gui.Enabled = false
end)
for _, name in { "Stats", "Achievements", "LoginStreak", "TitleId" } do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
