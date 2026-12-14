--!strict
-- Shop and equipping, E4-2 / E5-2. Every purchase is checked on the server (E12-1):
-- the item must exist, be for sale, not already owned (strings), and the player must have the coins.
-- Remotes.ShopRequest (RemoteFunction): (action, kind, id) -> { ok: boolean, message: string }
--   action "Buy" | "Equip", kind "Kite" | "String".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))

local rng = Random.new()

-- Kites in each rarity tier, for capsule rolls.
local kitesByTier: { [string]: { string } } = {}
for _, id in Config.Kites.Order do
	local kite = Config.Kites.List[id]
	if not kite.PassOnly then -- E14-6 pass kites never drop from capsules
		kitesByTier[kite.Rarity] = kitesByTier[kite.Rarity] or {}
		table.insert(kitesByTier[kite.Rarity], id)
	end
end

local ShopService = {}

type Result = { ok: boolean, message: string, kiteId: string? }

local lastRequest: { [Player]: number } = {}

local function fail(message: string): Result
	return { ok = false, message = message }
end

-- E4-4: the shop kites, and today's sale price for one of them.
local function shopKites(): { string }
	local ids = {}
	for _, id in Config.Kites.Order do
		if Config.Kites.List[id].Price ~= nil and id ~= Config.Kites.Starter then
			table.insert(ids, id)
		end
	end
	return ids
end

local function priceOf(id: string, price: number): number
	if Progression.FeaturedKite(Progression.UtcDay(os.time()), shopKites()) == id then
		return Progression.SalePrice(price, Config.Shop.FeaturedDiscount)
	end
	return price
end

local function buyKite(player: Player, id: string): Result
	local kite = Config.Kites.List[id]
	if not kite then
		return fail("Unknown kite")
	end
	local price = kite.Price
	if price == nil or id == Config.Kites.Starter then
		return fail("This kite isn't sold in the shop")
	end
	price = priceOf(id, price)
	if not DataService.TrySpend(player, price, "Kite:" .. id) then
		return fail("Not enough coins")
	end
	DataService.AddKite(player, id)
	return { ok = true, message = "Bought " .. kite.DisplayName .. "!" }
end

local function buyString(player: Player, id: string): Result
	local dor = Config.Strings.List[id]
	if not dor or dor.NotForSale then
		return fail("This string isn't sold in the shop")
	end
	if DataService.OwnsString(player, id) then
		return fail("You already own this string")
	end
	if DataService.GetLevel(player) < dor.Level then
		return fail("Unlocks at level " .. dor.Level)
	end
	if not DataService.TrySpend(player, dor.Price, "String:" .. id) then
		return fail("Not enough coins")
	end
	DataService.AddString(player, id)
	DataService.EquipString(player, id)
	return { ok = true, message = "Bought and equipped " .. dor.DisplayName .. "!" }
end

-- E4-5 kite tails
local function buyTail(player: Player, id: string): Result
	local tail = Config.Tails.List[id]
	if not tail or tail.Price <= 0 then
		return fail("This tail isn't sold in the shop")
	end
	if DataService.OwnsTail(player, id) then
		return fail("You already own this tail")
	end
	if DataService.GetLevel(player) < tail.Level then
		return fail("Unlocks at level " .. tail.Level)
	end
	if not DataService.TrySpend(player, tail.Price, "Tail:" .. id) then
		return fail("Not enough coins")
	end
	DataService.AddTail(player, id)
	DataService.EquipTail(player, id)
	return { ok = true, message = "Bought and equipped " .. tail.DisplayName .. "!" }
end

-- E5-3: open a capsule. The roll happens here on the server, using the odds the client shows.
local function openCapsule(player: Player): Result
	if not DataService.TakeCapsule(player) then
		return fail("No capsules left. Finish daily quests to earn more!")
	end
	local tier = Progression.WeightedPick(Config.Capsules.Odds, Config.Rarities.Order, rng:NextNumber()) or "Common"
	local pool = kitesByTier[tier] or kitesByTier.Common
	local kiteId = pool[rng:NextInteger(1, #pool)]
	if kiteId == Config.Kites.Starter and #pool > 1 then
		-- The starter is unlimited already; give another kite of the same tier instead.
		repeat
			kiteId = pool[rng:NextInteger(1, #pool)]
		until kiteId ~= Config.Kites.Starter
	end
	DataService.AddKite(player, kiteId)
	Analytics.Custom(player, "Capsule_" .. tier)
	local kite = Config.Kites.List[kiteId]
	return { ok = true, message = kite.Rarity .. "! You got " .. kite.DisplayName .. "!", kiteId = kiteId }
end

local function onRequest(player: Player, action: unknown, kind: unknown, id: unknown): Result
	if typeof(action) ~= "string" or typeof(kind) ~= "string" or typeof(id) ~= "string" then
		return fail("Bad request")
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.Shop.RequestCooldown then
		return fail("Slow down")
	end
	lastRequest[player] = now
	if not DataService.IsLoaded(player) then
		return fail("Your data is still loading")
	end

	if action == "OpenCapsule" then
		return openCapsule(player)
	elseif action == "WatchAd" then
		return MonetizationService.ShowRewardedAd(player)
	elseif action == "Buy" then
		if kind == "Kite" then
			return buyKite(player, id)
		elseif kind == "String" then
			return buyString(player, id)
		elseif kind == "Tail" then
			return buyTail(player, id)
		end
	elseif action == "Equip" then
		if kind == "Kite" then
			local ok = DataService.EquipKite(player, id)
			return if ok then { ok = true, message = "Equipped! It flies on your next launch." } else fail("You don't own that kite")
		elseif kind == "String" then
			local ok = DataService.EquipString(player, id)
			return if ok then { ok = true, message = "String equipped! It's used on your next launch." } else fail("You don't own that string")
		elseif kind == "Tail" then
			local ok = DataService.EquipTail(player, id)
			return if ok then { ok = true, message = "Tail equipped! You'll see it on your next launch." } else fail("You don't own that tail")
		end
	end
	return fail("Bad request")
end

function ShopService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ShopRequest") :: RemoteFunction
	remote.OnServerInvoke = onRequest
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return ShopService
