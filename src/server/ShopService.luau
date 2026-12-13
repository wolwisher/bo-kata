--!strict
-- Shop and equipping, E4-2 / E5-2. Every purchase is checked on the server (E12-1):
-- the item must exist, be for sale, not already owned (strings), and the player must have the coins.
-- Remotes.ShopRequest (RemoteFunction): (action, kind, id) -> { ok: boolean, message: string }
--   action "Buy" | "Equip", kind "Kite" | "String".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local ShopService = {}

type Result = { ok: boolean, message: string }

local lastRequest: { [Player]: number } = {}

local function fail(message: string): Result
	return { ok = false, message = message }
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

	if action == "Buy" then
		if kind == "Kite" then
			return buyKite(player, id)
		elseif kind == "String" then
			return buyString(player, id)
		end
	elseif action == "Equip" then
		if kind == "Kite" then
			local ok = DataService.EquipKite(player, id)
			return if ok then { ok = true, message = "Equipped! It flies on your next launch." } else fail("You don't own that kite")
		elseif kind == "String" then
			local ok = DataService.EquipString(player, id)
			return if ok then { ok = true, message = "String equipped! It's used on your next launch." } else fail("You don't own that string")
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
