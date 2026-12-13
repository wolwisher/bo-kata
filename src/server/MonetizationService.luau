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

-- E10-4 Festival Pass: check the subscription, set Pass_Festival, and pay the daily gift.
local function checkFestival(player: Player)
	local id = M.FestivalPass.SubscriptionId
	if id == "" or not player.Parent then
		return
	end
	local ok, status = pcall(function()
		return MarketplaceService:GetUserSubscriptionStatusAsync(player, id)
	end)
	if not ok or typeof(status) ~= "table" or not player.Parent then
		return -- keep whatever we knew; try again on the next check
	end
	local active = status.IsSubscribed == true
	player:SetAttribute("Pass_Festival", active)
	if active and DataService.IsLoaded(player) and DataService.ClaimFestivalGift(player) then
		Analytics.Custom(player, "FestivalGift")
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local events = remotes and remotes:FindFirstChild("KiteEvents")
		if events and events:IsA("RemoteEvent") then
			events:FireClient(player, "FestivalGift", M.FestivalPass.DailyCoins, M.FestivalPass.DailyCapsules)
		end
	end
end

function MonetizationService.Start()
	Players.PlayerRemoving:Connect(function(player)
		watching[player] = nil
	end)
	if M.FestivalPass.SubscriptionId ~= "" then
		Players.UserSubscriptionStatusChanged:Connect(function(player: Player, subscriptionId: string)
			if subscriptionId == M.FestivalPass.SubscriptionId then
				checkFestival(player)
			end
		end)
		local function onJoin(player: Player)
			-- Wait for the profile so the gift can be paid.
			local deadline = os.clock() + 30
			while player.Parent and not DataService.IsLoaded(player) and os.clock() < deadline do
				task.wait(0.5)
			end
			checkFestival(player)
		end
		Players.PlayerAdded:Connect(onJoin)
		for _, player in Players:GetPlayers() do
			task.spawn(onJoin, player)
		end
		task.spawn(function()
			while true do
				task.wait(M.FestivalPass.RecheckSeconds)
				for _, player in Players:GetPlayers() do
					if player:GetAttribute("Pass_Festival") == true then
						task.spawn(checkFestival, player)
					end
				end
			end
		end)
	end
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
