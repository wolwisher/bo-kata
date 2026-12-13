--!strict
-- E10-1 game passes and E10-2 developer products. IDs come from Config.Monetization;
-- anything with Id = 0 is ignored. Passes are checked on join and when bought in-game.
-- Developer products are granted only inside MarketplaceService.ProcessReceipt, once each,
-- and confirmed only after the grant is saved (DataService.HandlePurchase).
-- Pass ownership is shown to clients as attributes: Pass_DoubleCoins, Pass_VIPRooftop, ...

local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local KiteService = require(script.Parent:WaitForChild("KiteService"))
local RooftopService = require(script.Parent:WaitForChild("RooftopService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local M = Config.Monetization

local MonetizationService = {}

local passNameById: { [number]: string } = {}
local productNameById: { [number]: string } = {}
for name, pass in M.Passes do
	if pass.Id ~= 0 then
		passNameById[pass.Id] = name
	end
end
for name, product in M.Products do
	if product.Id ~= 0 then
		productNameById[product.Id] = name
	end
end
if M.RewardedAd.ProductId ~= 0 then
	productNameById[M.RewardedAd.ProductId] = "RewardedAd"
end

local function grantPass(player: Player, name: string)
	if player:GetAttribute("Pass_" .. name) == true then
		return
	end
	player:SetAttribute("Pass_" .. name, true)
	if name == "VIPRooftop" then
		RooftopService.UpgradeToVIP(player)
	end
end

local function checkPasses(player: Player)
	for id, name in passNameById do
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		if ok and owns and player.Parent then
			grantPass(player, name)
		end
	end
end

-- What each developer product gives. Runs once per purchase (DataService.HandlePurchase).
local function productGrant(player: Player, name: string): () -> ()
	if name == "RewardedAd" then
		return function()
			DataService.GrantAdReward(player)
			Analytics.Custom(player, "RewardedAdWatched")
		end
	end
	local product = M.Products[name]
	return function()
		if product.Coins > 0 then
			DataService.AddCoins(player, product.Coins, "Purchase")
		end
		if name == "InstantRelaunch" then
			player:SetAttribute("TempString", M.OneRoundString)
			KiteService.ClearCooldown(player)
		end
		DataService.MarkFirst(player, "FirstPurchase")
		Analytics.Custom(player, "Product_" .. name, product.Robux)
	end
end

local function processReceipt(receipt): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local name = productNameById[receipt.ProductId]
	if not player or not name then
		-- Player not here (Roblox retries when they rejoin) or unknown product.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, granted = pcall(DataService.HandlePurchase, player, tostring(receipt.PurchaseId), productGrant(player, name))
	if ok and granted then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- E10-3: show a rewarded video ad. The capsule arrives through ProcessReceipt when Roblox confirms it.
local watching: { [Player]: boolean } = {}
function MonetizationService.ShowRewardedAd(player: Player): { ok: boolean, message: string, kiteId: string? }
	if M.RewardedAd.ProductId == 0 then
		return { ok = false, message = "Ads aren't set up yet" }
	end
	if DataService.AdsLeft(player) <= 0 then
		return { ok = false, message = "No more free capsules today. Come back tomorrow!" }
	end
	if watching[player] then
		return { ok = false, message = "An ad is already playing" }
	end
	local available = false
	pcall(function()
		local info = AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
		available = info.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
	end)
	if not available then
		return { ok = false, message = "No ad available right now. Try later." }
	end
	watching[player] = true
	local ok, result = pcall(function()
		local reward = AdService:CreateAdRewardFromDevProductId(M.RewardedAd.ProductId)
		return AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	watching[player] = nil
	if ok and result == Enum.ShowAdResult.ShowCompleted then
		return { ok = true, message = "Thanks for watching! Your capsule is on its way." }
	end
	return { ok = false, message = "The ad didn't finish, so no capsule this time." }
end

function MonetizationService.Start()
	Players.PlayerRemoving:Connect(function(player)
		watching[player] = nil
	end)
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local name = passNameById[passId]
		if purchased and name then
			grantPass(player, name)
			DataService.MarkFirst(player, "FirstPurchase")
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkPasses, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPasses, player)
	end
end

return MonetizationService
