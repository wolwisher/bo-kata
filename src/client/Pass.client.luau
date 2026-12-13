--!strict
-- E14-6 Patang Pass panel (🎫 on the HUD). Reads the Pass attribute ({ XP, Paid, Ends }, published by
-- DataService). Tiers are paid by the server the moment they are reached; this only shows progress.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))
local P = Config.Pass

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local gui = playerGui:WaitForChild("Pass") :: ScreenGui
local panel = gui:WaitForChild("Panel") :: Frame
local close = panel:WaitForChild("Close") :: TextButton
local message = panel:WaitForChild("Message") :: TextLabel
local tierLabel = panel:WaitForChild("Tier") :: TextLabel
local endsLabel = panel:WaitForChild("Ends") :: TextLabel
local fill = panel:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
local nextLabel = panel:WaitForChild("Next") :: TextLabel
local tiles = panel:WaitForChild("Tiles") :: Frame
local openButton = hud:WaitForChild("PassButton") :: TextButton

local function rewardText(index: number, short: boolean): string
	local tier = P.Tiers[index]
	if not tier then
		return ""
	end
	if tier.Kite then
		local kite = Config.Kites.List[tier.Kite]
		return if short then "🪁 NEW" else (if kite then kite.DisplayName else tier.Kite) .. " kite (only here!)"
	elseif tier.Capsules then
		return if short then tier.Capsules .. " 🎁" else tier.Capsules .. (if tier.Capsules == 1 then " capsule" else " capsules")
	end
	return if short then tostring(tier.Coins or 0) else (tier.Coins or 0) .. " coins"
end

local function state(): (number, number)
	local raw = player:GetAttribute("Pass")
	if typeof(raw) == "string" then
		local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(value) == "table" then
			return tonumber(value.XP) or 0, tonumber(value.Ends) or 0
		end
	end
	return 0, 0
end

local function refresh()
	if not gui.Enabled then
		return
	end
	local xp, ends = state()
	local reached, progress = Progression.SeasonTier(xp, P.TierXP, #P.Tiers)
	tierLabel.Text = string.format("Tier %d / %d", reached, #P.Tiers)
	fill.Size = UDim2.new(progress, 0, 1, 0)
	local left = ends - os.time()
	endsLabel.Text = if left > 86400 then string.format("Ends in %dd", math.floor(left / 86400))
		elseif left > 0 then string.format("Ends in %dh", math.ceil(left / 3600))
		else "New season soon"
	nextLabel.Text = if reached >= #P.Tiers then "All tiers done! See you next season."
		else string.format("Next: %s  (%d XP to go)", rewardText(reached + 1, false), math.ceil((1 - progress) * P.TierXP))
	message.Text = "Every bit of XP you earn fills the pass. Cut, loot and fly!"
	message.TextColor3 = Color3.fromRGB(255, 217, 102)
	local first = math.clamp(reached, 1, math.max(1, #P.Tiers - 4))
	for i = 1, 5 do
		local index = first + i - 1
		local tile = tiles:FindFirstChild("Tile" .. i) :: Frame?
		if tile then
			tile.Visible = P.Tiers[index] ~= nil
			local number = tile:WaitForChild("Number") :: TextLabel
			number.Text = if index <= reached then index .. " ✓" else tostring(index)
			local reward = tile:WaitForChild("Reward") :: TextLabel
			reward.Text = rewardText(index, true)
			tile.BackgroundColor3 = if index <= reached then Color3.fromRGB(40, 70, 55)
				elseif index == reached + 1 then Color3.fromRGB(45, 70, 105)
				else Color3.fromRGB(41, 46, 66)
		end
	end
end

openButton.Activated:Connect(function()
	gui.Enabled = not gui.Enabled
	refresh()
end)
close.Activated:Connect(function()
	gui.Enabled = false
end)
player:GetAttributeChangedSignal("Pass"):Connect(refresh)
