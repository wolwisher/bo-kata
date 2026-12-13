--!strict
-- Player data, E4-3: ProfileStore session per player, saved on leave and every
-- Config.Data.AutoSaveSeconds (2 min). All changes go through this module (E12-1: no coins or
-- kites change on the client). Clients see data only as player attributes:
--   Coins, KiteCounts (JSON {id: count}), StringsOwned (JSON {id: true}), EquippedKite, StringId,
--   DataLoaded.
-- In Studio without DataStore access, ProfileStore uses its in-memory mock automatically.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ProfileStore = require(script.Parent:WaitForChild("Vendor"):WaitForChild("ProfileStore"))

local DataService = {}

export type Data = {
	Coins: number,
	KiteCounts: { [string]: number },
	StringsOwned: { [string]: boolean },
	EquippedKite: string,
	EquippedString: string,
	Stats: { Cuts: number, Loots: number, FlightSeconds: number },
}

local TEMPLATE: Data = {
	Coins = Config.Economy.StartingCoins,
	KiteCounts = {},
	StringsOwned = { [Config.Strings.Default] = true },
	EquippedKite = Config.Kites.Starter,
	EquippedString = Config.Strings.Default,
	Stats = { Cuts = 0, Loots = 0, FlightSeconds = 0 },
}

local store: any -- ProfileStore's generic types don't fit strict mode cleanly
local profiles: { [Player]: any } = {}
local kiteEvents: RemoteEvent? = nil

local function dataOf(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data :: Data else nil
end

local function publish(player: Player)
	local data = dataOf(player)
	if not data or not player.Parent then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("KiteCounts", HttpService:JSONEncode(data.KiteCounts))
	player:SetAttribute("StringsOwned", HttpService:JSONEncode(data.StringsOwned))
	player:SetAttribute("EquippedKite", data.EquippedKite)
	player:SetAttribute("StringId", data.EquippedString)
end

-- Fix anything a config change could have broken (removed kites/strings, bad numbers).
local function sanitize(data: Data)
	for id, count in data.KiteCounts do
		if not Config.Kites.List[id] or typeof(count) ~= "number" or count <= 0 then
			data.KiteCounts[id] = nil
		end
	end
	for id in data.StringsOwned do
		if not Config.Strings.List[id] then
			data.StringsOwned[id] = nil
		end
	end
	data.StringsOwned[Config.Strings.Default] = true
	if not DataService.OwnsKiteIn(data, data.EquippedKite) then
		data.EquippedKite = Config.Kites.Starter
	end
	if not data.StringsOwned[data.EquippedString] then
		data.EquippedString = Config.Strings.Default
	end
	if typeof(data.Coins) ~= "number" or data.Coins ~= data.Coins or data.Coins < 0 then
		data.Coins = 0
	end
	data.Coins = math.floor(data.Coins)
end

--------------------------------------------------------------------------------
-- Queries
--------------------------------------------------------------------------------

function DataService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function DataService.OwnsKiteIn(data: Data, kiteId: string): boolean
	return kiteId == Config.Kites.Starter or (data.KiteCounts[kiteId] or 0) > 0
end

function DataService.OwnsKite(player: Player, kiteId: string): boolean
	local data = dataOf(player)
	if not data then
		return kiteId == Config.Kites.Starter
	end
	return DataService.OwnsKiteIn(data, kiteId)
end

function DataService.OwnsString(player: Player, stringId: string): boolean
	local data = dataOf(player)
	if not data then
		return stringId == Config.Strings.Default
	end
	return data.StringsOwned[stringId] == true
end

function DataService.GetEquippedKite(player: Player): string
	local data = dataOf(player)
	return if data then data.EquippedKite else Config.Kites.Starter
end

function DataService.GetCoins(player: Player): number
	local data = dataOf(player)
	return if data then data.Coins else 0
end

--------------------------------------------------------------------------------
-- Changes (server only)
--------------------------------------------------------------------------------

function DataService.AddCoins(player: Player, amount: number, reason: string)
	local data = dataOf(player)
	if not data or amount == 0 then
		return
	end
	data.Coins = math.max(0, data.Coins + math.floor(amount))
	publish(player)
	if kiteEvents and amount > 0 then
		kiteEvents:FireClient(player, "Coins", amount, reason)
	end
end

-- Spend coins if the player has enough. Returns true if spent.
function DataService.TrySpend(player: Player, amount: number): boolean
	local data = dataOf(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	publish(player)
	return true
end

function DataService.AddKite(player: Player, kiteId: string)
	local data = dataOf(player)
	if not data or not Config.Kites.List[kiteId] or kiteId == Config.Kites.Starter then
		return
	end
	data.KiteCounts[kiteId] = (data.KiteCounts[kiteId] or 0) + 1
	publish(player)
end

-- Remove one copy (the starter kite is unlimited). Unequips it if that was the last copy.
function DataService.RemoveKite(player: Player, kiteId: string)
	local data = dataOf(player)
	if not data or kiteId == Config.Kites.Starter then
		return
	end
	local count = (data.KiteCounts[kiteId] or 0) - 1
	if count > 0 then
		data.KiteCounts[kiteId] = count
	else
		data.KiteCounts[kiteId] = nil
	end
	if count <= 0 and data.EquippedKite == kiteId then
		data.EquippedKite = Config.Kites.Starter
	end
	publish(player)
end

function DataService.AddString(player: Player, stringId: string)
	local data = dataOf(player)
	if not data or not Config.Strings.List[stringId] then
		return
	end
	data.StringsOwned[stringId] = true
	publish(player)
end

function DataService.EquipKite(player: Player, kiteId: string): boolean
	local data = dataOf(player)
	if not data or not DataService.OwnsKiteIn(data, kiteId) then
		return false
	end
	data.EquippedKite = kiteId
	publish(player)
	return true
end

function DataService.EquipString(player: Player, stringId: string): boolean
	local data = dataOf(player)
	if not data or not data.StringsOwned[stringId] then
		return false
	end
	data.EquippedString = stringId
	publish(player)
	return true
end

function DataService.AddStat(player: Player, stat: "Cuts" | "Loots" | "FlightSeconds", amount: number)
	local data = dataOf(player)
	if not data then
		return
	end
	local stats = data.Stats :: { [string]: number }
	stats[stat] = (stats[stat] or 0) + amount
end

--------------------------------------------------------------------------------
-- Sessions
--------------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(Config.Data.KeyPrefix .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		-- Could not load (DataStore trouble, or the player left). Never play on unsaved data.
		if player.Parent == Players then
			player:Kick("Your data could not be loaded. Please rejoin.")
		end
		return
	end
	profile:AddUserId(player.UserId) -- GDPR
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	sanitize(profile.Data :: Data)
	profiles[player] = profile
	publish(player)
	player:SetAttribute("DataLoaded", true)
end

function DataService.Start()
	ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Config.Data.AutoSaveSeconds)
	store = ProfileStore.New(Config.Data.StoreName, TEMPLATE)
	kiteEvents = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession() -- saves
		end
	end)
end

return DataService
