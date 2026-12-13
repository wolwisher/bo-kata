--!strict
-- E10-1 game passes and E10-2 developer products. IDs come from Config.Monetization;
-- anything with Id = 0 is ignored. Passes are checked on join and when bought in-game.
-- Developer products are granted only inside MarketplaceService.ProcessReceipt, once each,
-- and confirmed only after the grant is saved (DataService.HandlePurchase).
-- Pass ownership is shown to clients as attributes: Pass_DoubleCoins, Pass_VIPRooftop, ...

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

function MonetizationService.Start()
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
