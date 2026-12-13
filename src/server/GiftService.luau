--!strict
-- E7-3 (first step) kite gifts. GiftRequest(targetUserId, kiteId) -> { ok, message }. Everything is checked
-- here and in DataService.GiveKite: both players loaded, both at Config.Gifts.MinLevel, not the starter kite,
-- the giver owns a copy, today's limit and a short cooldown. Duel and decor state don't matter: a kite on a
-- Kite Stand that is given away just drops off the stand (DataService sanitizes decor on the next load).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local G = Config.Gifts

local GiftService = {}

local lastGift: { [Player]: number } = {}

local function result(ok: boolean, message: string)
	return { ok = ok, message = message }
end

local function handle(player: Player, targetId: any, kiteId: any)
	if typeof(targetId) ~= "number" or typeof(kiteId) ~= "string" then
		return result(false, "Try again")
	end
	local kite = Config.Kites.List[kiteId]
	local target = Players:GetPlayerByUserId(targetId)
	if not kite or kiteId == Config.Kites.Starter then
		return result(false, "That kite can't be gifted")
	end
	if not target or target == player or not DataService.IsLoaded(target) or not DataService.IsLoaded(player) then
		return result(false, "That player isn't here")
	end
	if DataService.GetLevel(player) < G.MinLevel then
		return result(false, "Reach level " .. G.MinLevel .. " to send gifts")
	end
	if DataService.GetLevel(target) < G.MinLevel then
		return result(false, target.DisplayName .. " needs level " .. G.MinLevel .. " to get gifts")
	end
	local now = os.clock()
	if lastGift[player] and now - lastGift[player] < G.Cooldown then
		return result(false, "Slow down a little")
	end
	if DataService.GiftsLeft(player) <= 0 then
		return result(false, "No gifts left today. Back tomorrow!")
	end
	if not DataService.OwnsKite(player, kiteId) then
		return result(false, "You don't have that kite")
	end
	if not DataService.GiveKite(player, target, kiteId) then
		return result(false, "Couldn't send it, try again")
	end
	lastGift[player] = now
	Analytics.Custom(player, "GiftSent")
	local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent
	events:FireClient(target, "Gift", player.UserId, kiteId)
	return result(true, "Sent " .. kite.DisplayName .. " to " .. target.DisplayName .. "!")
end

function GiftService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GiftRequest") :: RemoteFunction
	remote.OnServerInvoke = handle
	Players.PlayerRemoving:Connect(function(player)
		lastGift[player] = nil
	end)
end

return GiftService
