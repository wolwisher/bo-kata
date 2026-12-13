--!strict
-- Bo Kata! HUD (E1-3 wind arrow, status line, button labels).
-- Display only: reads attributes the server sets and never changes game state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local windPanel = hud:WaitForChild("Wind")
local arrow = windPanel:WaitForChild("Arrow") :: TextLabel
local windLabel = windPanel:WaitForChild("Label") :: TextLabel
local status = hud:WaitForChild("Status") :: TextLabel
local pullButton = hud:WaitForChild("Pull") :: TextButton
local launchButton = hud:WaitForChild("Launch") :: TextButton
local levelFrame = hud:WaitForChild("Level")
local levelLabel = levelFrame:WaitForChild("Label") :: TextLabel
local levelFill = levelFrame:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
local questFrame = hud:WaitForChild("Quests")
local questLabels = {
	questFrame:WaitForChild("Q1") :: TextLabel,
	questFrame:WaitForChild("Q2") :: TextLabel,
	questFrame:WaitForChild("Q3") :: TextLabel,
}
local HttpService = game:GetService("HttpService")

local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function kiteState(): string
	local s = player:GetAttribute("KiteState")
	return if typeof(s) == "string" then s else "Idle"
end

local function statusText(): string
	local state = kiteState()
	if state == "Flying" then
		local length = player:GetAttribute("KiteLineLength")
		local lengthText = if typeof(length) == "number" then tostring(length) else "—"
		if touchOnly then
			return "Line " .. lengthText .. " · hold PULL to climb, drag on it to steer"
		end
		return "Line " .. lengthText .. " · hold Mouse/F to climb · Z/C or drag to steer · E to land"
	elseif state == "NotInZone" then
		return "Go to the yellow pad on YOUR rooftop to launch"
	elseif state == "Cut" then
		return "Your kite was cut! Spare kite ready in a moment"
	elseif state == "Crashed" then
		return "Your kite crashed! Launch again from the pad"
	end
	if touchOnly then
		return "Stand on your rooftop's yellow pad and tap LAUNCH"
	end
	return "Stand on your rooftop's yellow pad and press E (or LAUNCH)"
end

local function refreshState()
	local state = kiteState()
	local flying = state == "Flying"
	launchButton.Text = if flying or state == "Crashed" then "LAND" else "LAUNCH"
	pullButton.TextTransparency = if flying then 0 else 0.5
	pullButton.BackgroundTransparency = if flying then 0 else 0.4
	status.Text = statusText()
end

player:GetAttributeChangedSignal("KiteState"):Connect(refreshState)
player:GetAttributeChangedSignal("KiteLineLength"):Connect(function()
	status.Text = statusText()
end)
refreshState()

-- E8-1: level and XP bar.
local function refreshLevel()
	local level = player:GetAttribute("Level")
	local xp = player:GetAttribute("XP")
	local need = player:GetAttribute("XPToNext")
	levelLabel.Text = "Lv " .. (if typeof(level) == "number" then tostring(level) else "1")
	local fraction = if typeof(xp) == "number" and typeof(need) == "number" and need > 0 then xp / need else 0
	levelFill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
end

-- E8-2: today's quests.
local function refreshQuests()
	local raw = player:GetAttribute("Quests")
	local ok, quests = pcall(function()
		return if typeof(raw) == "string" then HttpService:JSONDecode(raw) else {}
	end)
	if not ok or typeof(quests) ~= "table" then
		quests = {}
	end
	for i, label in questLabels do
		local q = quests[i]
		if q then
			local progress = math.floor(q.Progress)
			label.Text = (if q.Done then "✓ " else "") .. q.Text .. "  " .. progress .. "/" .. q.Goal
			label.TextColor3 = if q.Done then Color3.fromRGB(130, 230, 130) else Color3.new(1, 1, 1)
		else
			label.Text = ""
		end
	end
	questFrame.Visible = #quests > 0
end

for _, attribute in { "Level", "XP", "XPToNext" } do
	player:GetAttributeChangedSignal(attribute):Connect(refreshLevel)
end
player:GetAttributeChangedSignal("Quests"):Connect(refreshQuests)
refreshLevel()
refreshQuests()

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

RunService.RenderStepped:Connect(function()
	local dir = ReplicatedStorage:GetAttribute("WindDirection")
	local speed = ReplicatedStorage:GetAttribute("WindSpeed")
	local nextChange = ReplicatedStorage:GetAttribute("WindNextChange")
	if typeof(dir) ~= "Vector3" or typeof(speed) ~= "number" then
		return
	end

	-- Point the arrow where the wind blows, relative to the camera view.
	local camera = workspace.CurrentCamera
	if camera then
		local look = camera.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		if forward.Magnitude > 1e-3 then
			forward = forward.Unit
			local right = Vector3.new(-forward.Z, 0, forward.X)
			arrow.Rotation = math.deg(math.atan2(dir:Dot(right), dir:Dot(forward)))
		end
	end

	local changeText = ""
	if typeof(nextChange) == "number" then
		changeText = " · shifts in " .. formatTime(nextChange - workspace:GetServerTimeNow())
	end
	windLabel.Text = string.format("Wind %d%s", math.floor(speed + 0.5), changeText)
end)
