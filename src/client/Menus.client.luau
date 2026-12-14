--!strict
-- Shop (E4-2) and Kite Book (E5-2) screens, plus the coin counter.
-- Display and requests only: every purchase or equip is decided by ShopService on the server.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shopRequest = remotes:WaitForChild("ShopRequest") :: RemoteFunction
local kiteEvents = remotes:WaitForChild("KiteEvents") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local shopGui = playerGui:WaitForChild("Shop") :: ScreenGui
local bookGui = playerGui:WaitForChild("KiteBook") :: ScreenGui
local capsuleGui = playerGui:WaitForChild("Capsule") :: ScreenGui
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))
local coinsLabel = hud:WaitForChild("Coins") :: TextLabel
local coinPopup = hud:WaitForChild("CoinPopup") :: TextLabel

--------------------------------------------------------------------------------
-- Player data (read from attributes the server sets)
--------------------------------------------------------------------------------

local function decode(attribute: string): { [string]: any }
	local raw = player:GetAttribute(attribute)
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(value) == "table" then value else {}
end

local function coins(): number
	local c = player:GetAttribute("Coins")
	return if typeof(c) == "number" then c else 0
end

local function kiteCount(id: string): number
	if id == Config.Kites.Starter then
		return math.huge
	end
	local n = decode("KiteCounts")[id]
	return if typeof(n) == "number" then n else 0
end

local function attributeString(name: string, default: string): string
	local v = player:GetAttribute(name)
	return if typeof(v) == "string" then v else default
end

--------------------------------------------------------------------------------
-- Shared panel helpers
--------------------------------------------------------------------------------

local function panelParts(gui: ScreenGui)
	local panel = gui:WaitForChild("Panel")
	return panel, panel:WaitForChild("Message") :: TextLabel, panel:WaitForChild("Close") :: TextButton
end

local function showMessage(label: TextLabel, text: string, good: boolean)
	label.Text = text
	label.TextColor3 = if good then Color3.fromRGB(130, 230, 130) else Color3.fromRGB(255, 140, 120)
end

local function request(action: string, kind: string, id: string, messageLabel: TextLabel)
	local ok, result = pcall(function()
		return shopRequest:InvokeServer(action, kind, id)
	end)
	if ok and typeof(result) == "table" then
		showMessage(messageLabel, tostring(result.message), result.ok == true)
	else
		showMessage(messageLabel, "Couldn't reach the shop, try again", false)
	end
end

local function clearRows(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

--------------------------------------------------------------------------------
-- Shop
--------------------------------------------------------------------------------

local shopPanel, shopMessage, shopClose = panelParts(shopGui)
local shopList = shopPanel:WaitForChild("List")
local shopTemplate = shopPanel:WaitForChild("Template") :: Frame

local function addShopRow(order: number, swatchColor: Color3, name: string, detail: string, actionText: string, enabled: boolean, onClick: () -> ())
	local row = shopTemplate:Clone()
	row.Name = "Row" .. order
	row.LayoutOrder = order
	row.Visible = true;
	(row:FindFirstChild("Swatch") :: Frame).BackgroundColor3 = swatchColor;
	(row:FindFirstChild("ItemName") :: TextLabel).Text = name;
	(row:FindFirstChild("Detail") :: TextLabel).Text = detail
	local action = row:FindFirstChild("Action") :: TextButton
	action.Text = actionText
	action.AutoButtonColor = enabled
	action.BackgroundColor3 = if enabled then Color3.fromRGB(255, 196, 0) else Color3.fromRGB(120, 125, 140)
	if enabled then
		action.Activated:Connect(onClick)
	end
	row.Parent = shopList
end

local function refreshShop()
	if not shopGui.Enabled then
		return
	end
	clearRows(shopList)
	local order = 0
	local ownedStrings = decode("StringsOwned")
	local equippedString = attributeString("StringId", Config.Strings.Default)
	for _, id in Config.Strings.Order do
		local dor = Config.Strings.List[id]
		order += 1
		local detail = string.format("String · Sharpness %.2f · Health %d", dor.Sharpness, dor.Health)
		if id == equippedString then
			addShopRow(order, dor.Color, dor.DisplayName, detail, "EQUIPPED", false, function() end)
		elseif not ownedStrings[id] and (tonumber(player:GetAttribute("Level")) or 1) < dor.Level then
			addShopRow(order, dor.Color, dor.DisplayName, detail, "Lv " .. dor.Level, false, function() end)
		elseif ownedStrings[id] then
			addShopRow(order, dor.Color, dor.DisplayName, detail, "EQUIP", true, function()
				request("Equip", "String", id, shopMessage)
			end)
		else
			addShopRow(order, dor.Color, dor.DisplayName, detail, dor.Price .. " coins", coins() >= dor.Price, function()
				request("Buy", "String", id, shopMessage)
			end)
		end
	end
	-- E4-5 kite tails
	local ownedTails = decode("TailsOwned")
	local equippedTail = player:GetAttribute("Tail")
	for _, id in Config.Tails.Order do
		local tail = Config.Tails.List[id]
		order += 1
		local swatch = tail.Colors[1] or Color3.fromRGB(220, 220, 220)
		local detail = "Kite tail" .. (if tail.Glow then " · glows" else "") .. (if #tail.Colors >= 2 then " · " .. #tail.Colors .. " colours" else "")
		if id == equippedTail or (equippedTail == nil and id == Config.Tails.Default) then
			addShopRow(order, swatch, tail.DisplayName, detail, "EQUIPPED", false, function() end)
		elseif ownedTails[id] or id == Config.Tails.Default then
			addShopRow(order, swatch, tail.DisplayName, detail, "EQUIP", true, function()
				request("Equip", "Tail", id, shopMessage)
			end)
		elseif (tonumber(player:GetAttribute("Level")) or 1) < tail.Level then
			addShopRow(order, swatch, tail.DisplayName, detail, "Lv " .. tail.Level, false, function() end)
		else
			addShopRow(order, swatch, tail.DisplayName, detail, tail.Price .. " coins", coins() >= tail.Price, function()
				request("Buy", "Tail", id, shopMessage)
			end)
		end
	end
	-- Robux items (E10): only those with a real Id in Config.Monetization are shown.
	local robuxColor = Color3.fromRGB(0, 176, 111)
	for _, name in Config.Monetization.PassOrder do
		local pass = Config.Monetization.Passes[name]
		if pass.Id ~= 0 then
			order += 1
			local owned = player:GetAttribute("Pass_" .. name) == true
			addShopRow(order, robuxColor, pass.DisplayName, pass.Description, if owned then "OWNED" else "R$ " .. pass.Robux, not owned, function()
				MarketplaceService:PromptGamePassPurchase(player, pass.Id)
			end)
		end
	end
	local festival = Config.Monetization.FestivalPass
	if festival.SubscriptionId ~= "" then
		order += 1
		local active = player:GetAttribute("Pass_Festival") == true
		addShopRow(order, Color3.fromRGB(255, 120, 40), festival.DisplayName, festival.Description,
			if active then "ACTIVE" else festival.PriceText, not active, function()
				MarketplaceService:PromptSubscriptionPurchase(player, festival.SubscriptionId)
			end)
	end
	for _, name in Config.Monetization.ProductOrder do
		local product = Config.Monetization.Products[name]
		if product.Id ~= 0 then
			order += 1
			local detail = if product.Coins > 0 then product.Coins .. " coins" else "Relaunch now with Storm Dor for one round"
			addShopRow(order, robuxColor, product.DisplayName, detail, "R$ " .. product.Robux, true, function()
				MarketplaceService:PromptProductPurchase(player, product.Id)
			end)
		end
	end

	-- E4-4 kite of the day (first among the kites, on sale)
	local shopIds = {}
	for _, id in Config.Kites.Order do
		if Config.Kites.List[id].Price ~= nil and id ~= Config.Kites.Starter then
			table.insert(shopIds, id)
		end
	end
	local featured = Progression.FeaturedKite(Progression.UtcDay(workspace:GetServerTimeNow()), shopIds)
	local kiteOrder = order
	order += #shopIds + 1
	for _, id in shopIds do
		local kite = Config.Kites.List[id]
		local price = kite.Price
		if price then
			local isFeatured = id == featured
			local rowOrder = if isFeatured then kiteOrder + 1 else order + 1
			if not isFeatured then
				order += 1
			end
			local owned = kiteCount(id)
			local detail = (if isFeatured then "⭐ Kite of the day! Was " .. price .. " · " else "")
				.. kite.Rarity .. " kite" .. (if owned > 0 then " · you have " .. owned else "")
			if isFeatured then
				price = Progression.SalePrice(price, Config.Shop.FeaturedDiscount)
			end
			addShopRow(rowOrder, kite.Color, kite.DisplayName, detail, price .. " coins", coins() >= price, function()
				request("Buy", "Kite", id, shopMessage)
			end)
		end
	end
end

--------------------------------------------------------------------------------
-- Kite Book
--------------------------------------------------------------------------------

local bookPanel, bookMessage, bookClose = panelParts(bookGui)
local bookGrid = bookPanel:WaitForChild("Grid")
local bookTemplate = bookPanel:WaitForChild("Template") :: TextButton
local bookTitle = bookPanel:WaitForChild("Title") :: TextLabel

local function refreshBook()
	if not bookGui.Enabled then
		return
	end
	clearRows(bookGrid)
	local equipped = attributeString("EquippedKite", Config.Kites.Starter)
	local collected = 0
	for index, id in Config.Kites.Order do
		local kite = Config.Kites.List[id]
		local tier = Config.Rarities.List[kite.Rarity]
		local count = kiteCount(id)
		local owned = count > 0
		if owned then
			collected += 1
		end
		local card = bookTemplate:Clone()
		card.Name = id
		card.LayoutOrder = index
		card.Visible = true
		local swatch = card:FindFirstChild("Swatch") :: Frame
		local nameLabel = card:FindFirstChild("ItemName") :: TextLabel
		local countLabel = card:FindFirstChild("Count") :: TextLabel;
		(card:FindFirstChild("RarityBar") :: Frame).BackgroundColor3 = tier.Color
		if owned then
			-- Owned: full colour. Locked: a dark silhouette with "???".
			swatch.BackgroundColor3 = kite.Color
			nameLabel.Text = kite.DisplayName
			if id == equipped then
				countLabel.Text = "EQUIPPED"
			elseif count == math.huge then
				countLabel.Text = kite.Rarity .. " · tap to equip"
			else
				countLabel.Text = kite.Rarity .. " · x" .. count
			end
			card.Activated:Connect(function()
				if player:GetAttribute("LocalGifting") == true then
					player:SetAttribute("LocalGiftKite", id) -- E7-3: Gift.client opens the player picker
				else
					request("Equip", "Kite", id, bookMessage)
				end
			end)
		else
			swatch.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
			nameLabel.Text = "???"
			countLabel.Text = if kite.PassOnly then "Patang Pass" else kite.Rarity
			card.AutoButtonColor = false
		end
		card.Parent = bookGrid
	end
	bookTitle.Text = string.format("Kite Book  %d/%d", collected, #Config.Kites.Order)
	-- E14-5 collection sets: progress per rarity (✓ = set reward paid)
	local sets = Progression.SetProgress(function(id: string): boolean
		return kiteCount(id) > 0
	end, Config.Kites.Order, function(id: string): string?
		local kite = Config.Kites.List[id]
		return if kite and not kite.PassOnly then kite.Rarity else nil -- E14-6 pass kites aren't in sets
	end)
	local parts = {}
	for _, rarity in Config.Rarities.Order do
		local p = sets[rarity]
		if p then
			table.insert(parts, if p.Have >= p.Total then rarity .. " ✓" else string.format("%s %d/%d", rarity, p.Have, p.Total))
		end
	end
	if bookMessage.Text == "" or bookMessage.Text:sub(1, 6) == "Sets: " then
		bookMessage.Text = "Sets: " .. table.concat(parts, " · ")
		bookMessage.TextColor3 = Color3.fromRGB(255, 217, 102)
	end
end

--------------------------------------------------------------------------------
-- Capsule (E5-3): odds are shown before opening; the roll happens on the server.
--------------------------------------------------------------------------------

local capsulePanel, capsuleMessage, capsuleClose = panelParts(capsuleGui)
local oddsList = capsulePanel:WaitForChild("Odds")
local oddsTemplate = capsulePanel:WaitForChild("Template") :: TextLabel
local capsuleCount = capsulePanel:WaitForChild("Count") :: TextLabel
local capsuleResult = capsulePanel:WaitForChild("Result") :: TextLabel
local openButton = capsulePanel:WaitForChild("Open") :: TextButton

do
	local percent = Progression.OddsPercent(Config.Capsules.Odds, Config.Rarities.Order)
	for index, tier in Config.Rarities.Order do
		local row = oddsTemplate:Clone()
		row.Name = tier
		row.LayoutOrder = index
		row.Visible = true
		row.Text = string.format("%s  %g%%", tier, math.floor(percent[tier] * 10 + 0.5) / 10)
		row.TextColor3 = Config.Rarities.List[tier].Color
		row.Parent = oddsList
	end
end

local function capsules(): number
	local n = player:GetAttribute("Capsules")
	return if typeof(n) == "number" then n else 0
end

local function refreshCapsule()
	capsuleCount.Text = "You have " .. capsules() .. " capsule" .. (if capsules() == 1 then "" else "s")
	openButton.AutoButtonColor = capsules() > 0
	openButton.BackgroundColor3 = if capsules() > 0 then Color3.fromRGB(255, 196, 0) else Color3.fromRGB(120, 125, 140)
end

local opening = false
openButton.Activated:Connect(function()
	if opening or capsules() < 1 then
		return
	end
	opening = true
	capsuleResult.Text = "Opening..."
	local ok, result = pcall(function()
		return shopRequest:InvokeServer("OpenCapsule", "", "")
	end)
	if ok and typeof(result) == "table" and result.ok then
		local kite = Config.Kites.List[result.kiteId]
		capsuleResult.Text = tostring(result.message)
		if kite then
			capsuleResult.TextColor3 = Config.Rarities.List[kite.Rarity].Color
		end
		capsuleMessage.Text = ""
	else
		capsuleResult.Text = ""
		showMessage(capsuleMessage, if ok and typeof(result) == "table" then tostring(result.message) else "Try again", false)
	end
	task.wait(Config.Capsules.OpenCooldown)
	opening = false
end)
capsuleClose.Activated:Connect(function()
	capsuleGui.Enabled = false
end)

-- E10-3: optional rewarded ad for a free capsule (only when the game has an ad product set up).
local adButton = capsulePanel:WaitForChild("WatchAd") :: TextButton
local function refreshAdButton()
	local left = player:GetAttribute("AdsLeft")
	local n = if typeof(left) == "number" then left else 0
	adButton.Visible = Config.Monetization.RewardedAd.ProductId ~= 0 and n > 0
	adButton.Text = "FREE (WATCH AD) " .. n .. " left"
end
local adBusy = false
adButton.Activated:Connect(function()
	if adBusy then
		return
	end
	adBusy = true
	capsuleResult.Text = ""
	local ok, result = pcall(function()
		return shopRequest:InvokeServer("WatchAd", "", "")
	end)
	if ok and typeof(result) == "table" then
		showMessage(capsuleMessage, tostring(result.message), result.ok == true)
	end
	adBusy = false
end)
player:GetAttributeChangedSignal("AdsLeft"):Connect(refreshAdButton)
refreshAdButton()
player:GetAttributeChangedSignal("Capsules"):Connect(refreshCapsule)
refreshCapsule()

--------------------------------------------------------------------------------
-- Opening, closing, live refresh
--------------------------------------------------------------------------------

local function open(gui: ScreenGui)
	shopGui.Enabled = gui == shopGui and not shopGui.Enabled
	bookGui.Enabled = gui == bookGui and not bookGui.Enabled
	capsuleGui.Enabled = gui == capsuleGui and not capsuleGui.Enabled
	for _, name in { "Duel", "Decor", "Gift" } do -- other menus (Duel.client, Decor.client, Gift.client) close too
		local other = playerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") then
			other.Enabled = false
		end
	end
	capsuleResult.Text = ""
	capsuleMessage.Text = ""
	shopMessage.Text = ""
	bookMessage.Text = ""
	refreshShop()
	refreshBook()
end

(hud:WaitForChild("ShopButton") :: TextButton).Activated:Connect(function()
	open(shopGui)
end);
(hud:WaitForChild("BookButton") :: TextButton).Activated:Connect(function()
	open(bookGui)
end);
(hud:WaitForChild("CapsuleButton") :: TextButton).Activated:Connect(function()
	open(capsuleGui)
end)
shopClose.Activated:Connect(function()
	shopGui.Enabled = false
end)
bookClose.Activated:Connect(function()
	bookGui.Enabled = false
end)

local function refreshCoins()
	coinsLabel.Text = "Coins " .. coins()
end

for _, attribute in { "Coins", "KiteCounts", "StringsOwned", "EquippedKite", "StringId", "Level", "Pass_DoubleCoins", "Pass_VIPRooftop", "TailsOwned", "Tail" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		refreshCoins()
		refreshShop()
		refreshBook()
	end)
end
refreshCoins()

-- "+25" popup when the server pays coins.
local popupToken = 0
kiteEvents.OnClientEvent:Connect(function(kind: string, amount: number)
	if kind ~= "Coins" or typeof(amount) ~= "number" then
		return
	end
	popupToken += 1
	local token = popupToken
	coinPopup.Text = "+" .. amount
	coinPopup.Visible = true
	coinPopup.TextTransparency = 0
	TweenService:Create(coinPopup, TweenInfo.new(1.2), { TextTransparency = 1 }):Play()
	task.delay(1.2, function()
		if popupToken == token then
			coinPopup.Visible = false
		end
	end)
end)
