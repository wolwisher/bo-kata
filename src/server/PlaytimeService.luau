--!strict
-- Playtime gifts: free coins after 5, 10, 20, 30, 45 and 60 minutes in one visit. Paid on the server
-- (no claim remote to abuse). The client shows a countdown chip from two player attributes:
--   PlaytimeNextAt    server time (workspace:GetServerTimeNow()) when the next gift arrives (nil when done)
--   PlaytimeNextCoins coins in that gift

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local PlaytimeService = {}

local G = Config.PlaytimeGifts
local joined: { [Player]: number } = {}
local nextIndex: { [Player]: number } = {}

local function publish(player: Player)
	local i = nextIndex[player]
	local gift = i and G.Steps[i]
	if gift then
		player:SetAttribute("PlaytimeNextAt", joined[player] + gift.Minutes * 60)
		player:SetAttribute("PlaytimeNextCoins", gift.Coins)
	else
		player:SetAttribute("PlaytimeNextAt", nil)
		player:SetAttribute("PlaytimeNextCoins", nil)
	end
end

local function onJoin(player: Player)
	joined[player] = workspace:GetServerTimeNow()
	nextIndex[player] = 1
	publish(player)
end

function PlaytimeService.Start()
	Players.PlayerAdded:Connect(onJoin)
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		joined[player] = nil
		nextIndex[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			local now = workspace:GetServerTimeNow()
			for player, start in joined do
				local i = nextIndex[player]
				local gift = i and G.Steps[i]
				if gift and now - start >= gift.Minutes * 60 and DataService.IsLoaded(player) then
					DataService.AddCoins(player, gift.Coins, "playtime")
					nextIndex[player] = i + 1
					player:SetAttribute("PlaytimeGiftClaimed", gift.Coins) -- the client shows a toast
					publish(player)
				end
			end
		end
	end)
end

return PlaytimeService
