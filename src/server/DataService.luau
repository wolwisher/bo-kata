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
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"))
local DecorGrid = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DecorGrid"))
local ProfileStore = require(script.Parent:WaitForChild("Vendor"):WaitForChild("ProfileStore"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local DataService = {}

export type Data = {
	Coins: number,
	KiteCounts: { [string]: number },
	StringsOwned: { [string]: boolean },
	EquippedKite: string,
	EquippedString: string,
	Stats: { [string]: number }, -- Cuts, Loots, FlightSeconds, Launches, Pechs
	Level: number,
	XP: number,
	Quests: { Day: number, List: { QuestState } },
	TutorialDone: boolean,
	Firsts: { [string]: boolean },
	PurchaseIds: { string },
	Capsules: number,
	BasantWeek: number, -- E9-2: week of the last Basant reward
	Ads: { Day: number, Count: number }, -- E10-3 rewarded ads watched today
	DecorOwned: { [string]: number }, -- E6-2 item id -> how many bought
	Decor: { Placement }, -- E6-2 what is on the roof
	FestivalDay: number, -- E10-4 UTC day of the last Festival Pass gift
	Settings: { [string]: boolean }, -- E11-3
	Login: { Day: number, Streak: number }, -- E14-1 daily streak
	Achievements: { [string]: boolean }, -- E14-2 claimed ids
	Title: string, -- E14-3 achievement id worn as a title, or ""
	Sets: { [string]: boolean }, -- E14-5 rarities whose set reward was paid
	Gifts: { Day: number, Count: number }, -- E7-3 gifts sent today
	Pass: { Id: number, XP: number, Paid: number }, -- E14-6 Patang Pass this season
	Likes: { Day: number, Given: { [string]: boolean }, GivenCount: number, PaidCoins: number }, -- E6-3 today
	TailsOwned: { [string]: boolean }, -- E4-5
	Tail: string, -- E4-5 equipped tail
}

export type Placement = { Item: string, X: number, Z: number, R: number, Kite: string? }

export type QuestState = { Id: string, Progress: number, Done: boolean }

export type GameEvent = "Launch" | "Pech" | "Cut" | "Loot" | "FlightMinute"

local TEMPLATE: Data = {
	Coins = Config.Economy.StartingCoins,
	KiteCounts = {},
	StringsOwned = { [Config.Strings.Default] = true },
	EquippedKite = Config.Kites.Starter,
	EquippedString = Config.Strings.Default,
	Stats = { Cuts = 0, Loots = 0, FlightSeconds = 0, Launches = 0, Pechs = 0 },
	Level = 1,
	XP = 0,
	Quests = { Day = -1, List = {} },
	TutorialDone = false,
	Firsts = {},
	PurchaseIds = {},
	Capsules = 0,
	BasantWeek = -1,
	Ads = { Day = -1, Count = 0 },
	DecorOwned = {},
	Decor = {},
	FestivalDay = -1,
	Settings = {},
	Login = { Day = -1, Streak = 0 },
	Achievements = {},
	Title = "",
	Sets = {},
	Gifts = { Day = -1, Count = 0 },
	Pass = { Id = -1, XP = 0, Paid = 0 },
	Likes = { Day = -1, Given = {}, GivenCount = 0, PaidCoins = 0 },
	TailsOwned = {},
	Tail = Config.Tails.Default,
}

local questById: { [string]: { Id: string, Text: string, Stat: string, Goal: number, Coins: number, XP: number } } = {}
for _, quest in Config.Quests.Pool do
	questById[quest.Id] = quest
end

local store: any -- ProfileStore's generic types don't fit strict mode cleanly
local profiles: { [Player]: any } = {}
local kiteEvents: RemoteEvent? = nil

local function dataOf(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data :: Data else nil
end

-- E10-3: rewarded ads left today (UTC day).
function DataService.AdsLeft(player: Player): number
	local data = dataOf(player)
	if not data then
		return 0
	end
	local cap = Config.Monetization.RewardedAd.DailyCap
	if data.Ads.Day ~= Progression.UtcDay(os.time()) then
		return cap
	end
	return math.max(0, cap - data.Ads.Count)
end

-- E14-6 the player's Patang Pass for this season (reset when a new one starts).
local function passState(data: Data): { Id: number, XP: number, Paid: number }
	local id = Progression.SeasonId(os.time(), Config.Pass.Weeks)
	if typeof(data.Pass) ~= "table" or data.Pass.Id ~= id or typeof(data.Pass.XP) ~= "number" or typeof(data.Pass.Paid) ~= "number" then
		data.Pass = { Id = id, XP = 0, Paid = 0 }
	end
	return data.Pass
end

local function publish(player: Player)
	local data = dataOf(player)
	if not data or not player.Parent then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("KiteCounts", HttpService:JSONEncode(data.KiteCounts))
	player:SetAttribute("StringsOwned", HttpService:JSONEncode(data.StringsOwned))
	player:SetAttribute("TailsOwned", HttpService:JSONEncode(data.TailsOwned)) -- E4-5
	player:SetAttribute("Tail", data.Tail)
	player:SetAttribute("EquippedKite", data.EquippedKite)
	player:SetAttribute("StringId", data.EquippedString)
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("XPToNext", Progression.XPToNext(data.Level, Config.Levels))
	player:SetAttribute("TutorialDone", data.TutorialDone)
	player:SetAttribute("Capsules", data.Capsules)
	player:SetAttribute("Cuts", data.Stats.Cuts or 0) -- E8-3 leaderstats
	player:SetAttribute("AdsLeft", DataService.AdsLeft(player))
	player:SetAttribute("GiftsLeft", DataService.GiftsLeft(player)) -- E7-3
	player:SetAttribute("Likes", data.Stats.Likes or 0) -- E6-3
	local pass = passState(data) -- E14-6
	player:SetAttribute("Pass", HttpService:JSONEncode({ XP = pass.XP, Paid = pass.Paid, Ends = Progression.SeasonEnds(os.time(), Config.Pass.Weeks) }))
	player:SetAttribute("DecorOwned", HttpService:JSONEncode(data.DecorOwned))
	player:SetAttribute("Decor", HttpService:JSONEncode(data.Decor))
	player:SetAttribute("LoginStreak", data.Login.Streak)
	player:SetAttribute("Stats", HttpService:JSONEncode(data.Stats)) -- E14-2 progress bars
	player:SetAttribute("Achievements", HttpService:JSONEncode(data.Achievements))
	player:SetAttribute("TitleId", data.Title)
	local titleDef = Config.Achievements.List[data.Title]
	player:SetAttribute("Title", if titleDef then titleDef.Name else "")
	local quests = {}
	for _, q in data.Quests.List do
		local def = questById[q.Id]
		if def then
			table.insert(quests, { Text = def.Text, Goal = def.Goal, Progress = q.Progress, Done = q.Done, Coins = def.Coins })
		end
	end
	player:SetAttribute("Quests", HttpService:JSONEncode(quests))
	for _, key in Config.Settings.Order do -- E11-3: Set_<key>, read by the clients
		local value = data.Settings[key]
		player:SetAttribute("Set_" .. key, if typeof(value) == "boolean" then value else Config.Settings.Defaults[key])
	end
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
	-- E4-5 tails
	if typeof(data.TailsOwned) ~= "table" then
		data.TailsOwned = {}
	end
	for id in data.TailsOwned do
		if not Config.Tails.List[id] then
			data.TailsOwned[id] = nil
		end
	end
	data.TailsOwned[Config.Tails.Default] = true
	if typeof(data.Tail) ~= "string" or not data.TailsOwned[data.Tail] then
		data.Tail = Config.Tails.Default
	end
	if typeof(data.Level) ~= "number" or data.Level < 1 then
		data.Level = 1
	end
	data.Level = math.min(math.floor(data.Level), Config.Levels.MaxLevel)
	if typeof(data.XP) ~= "number" or data.XP < 0 then
		data.XP = 0
	end
	for i = #data.Quests.List, 1, -1 do
		if not questById[data.Quests.List[i].Id] then
			table.remove(data.Quests.List, i)
		end
	end
	if typeof(data.Coins) ~= "number" or data.Coins ~= data.Coins or data.Coins < 0 then
		data.Coins = 0
	end
	data.Coins = math.floor(data.Coins)
	-- E14-1
	if typeof(data.Login) ~= "table" or typeof(data.Login.Day) ~= "number" or typeof(data.Login.Streak) ~= "number" then
		data.Login = { Day = -1, Streak = 0 }
	end
	data.Login.Streak = math.max(0, math.floor(data.Login.Streak))
	-- E14-2: keep only known achievement ids
	if typeof(data.Achievements) ~= "table" then
		data.Achievements = {}
	end
	for id, v in data.Achievements do
		if not Config.Achievements.List[id] or v ~= true then
			data.Achievements[id] = nil
		end
	end
	-- E6-3
	local likes = data.Likes :: any
	if typeof(likes) ~= "table" or typeof(likes.Day) ~= "number" or typeof(likes.Given) ~= "table"
		or typeof(likes.GivenCount) ~= "number" or typeof(likes.PaidCoins) ~= "number" then
		data.Likes = { Day = -1, Given = {}, GivenCount = 0, PaidCoins = 0 }
	end
	-- E7-3
	if typeof(data.Gifts) ~= "table" or typeof(data.Gifts.Day) ~= "number" or typeof(data.Gifts.Count) ~= "number" then
		data.Gifts = { Day = -1, Count = 0 }
	end
	-- E14-5
	if typeof(data.Sets) ~= "table" then
		data.Sets = {}
	end
	for rarity, v in data.Sets do
		if not Config.Collections.Rewards[rarity] or v ~= true then
			data.Sets[rarity] = nil
		end
	end
	-- E14-3: a title must be a claimed achievement
	if typeof(data.Title) ~= "string" or data.Achievements[data.Title] ~= true then
		data.Title = ""
	end
	-- E11-3: only known settings, only true/false
	if typeof(data.Settings) ~= "table" then
		data.Settings = {}
	end
	for key, value in data.Settings do
		if Config.Settings.Defaults[key] == nil or typeof(value) ~= "boolean" then
			data.Settings[key] = nil
		end
	end
	-- E6-2: keep only known items on valid, unique cells, never more placed than owned.
	for id, count in data.DecorOwned do
		if not Config.Decor.Items[id] or typeof(count) ~= "number" or count <= 0 then
			data.DecorOwned[id] = nil
		end
	end
	local used, placedOf, kept = {}, {}, {}
	for _, p in data.Decor do
		local key = if typeof(p) == "table" then DecorGrid.Key(p.X, p.Z) else ""
		local item = if typeof(p) == "table" then p.Item else nil
		if
			typeof(item) == "string"
			and Config.Decor.Items[item]
			and DecorGrid.IsValidCell(Config.Decor, p.X, p.Z)
			and not used[key]
			and (placedOf[item] or 0) < (data.DecorOwned[item] or 0)
			and #kept < Config.Decor.MaxPlaced
		then
			used[key] = true
			placedOf[item] = (placedOf[item] or 0) + 1
			p.R = if typeof(p.R) == "number" then math.floor(p.R) % 4 else 0
			if p.Kite ~= nil and not (typeof(p.Kite) == "string" and DataService.OwnsKiteIn(data, p.Kite)) then
				p.Kite = nil
			end
			table.insert(kept, p)
		end
	end
	data.Decor = kept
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

-- Rewards that storms and the 2x Coins pass don't double.
local NOT_DOUBLED = { Purchase = true, Daily = true, Achievement = true }

function DataService.AddCoins(player: Player, amount: number, reason: string)
	local data = dataOf(player)
	if not data or amount == 0 then
		return
	end
	-- E9-1: Aandhi storm doubles gameplay coins.
	if amount > 0 and not NOT_DOUBLED[reason] and ReplicatedStorage:GetAttribute("Storm") == true then
		amount *= Config.Storm.RewardMultiplier
	end
	-- E10-1: 2x Coins pass doubles gameplay coins (not purchased coins).
	if amount > 0 and not NOT_DOUBLED[reason] and player:GetAttribute("Pass_DoubleCoins") == true then
		amount *= Config.Monetization.CoinMultiplier
	end
	data.Coins = math.max(0, data.Coins + math.floor(amount))
	publish(player)
	Analytics.Coins(player, math.floor(amount), data.Coins, reason)
	if kiteEvents and amount > 0 then
		kiteEvents:FireClient(player, "Coins", amount, reason)
	end
end

-- Spend coins if the player has enough. Returns true if spent.
function DataService.TrySpend(player: Player, amount: number, sku: string): boolean
	local data = dataOf(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	publish(player)
	Analytics.Coins(player, -amount, data.Coins, "Shop", sku)
	if amount > 0 then
		DataService.MarkFirst(player, "FirstPurchase")
	end
	return true
end

function DataService.GetLevel(player: Player): number
	local data = dataOf(player)
	return if data then data.Level else 1
end

-- E8-1: add XP; tells the client about level-ups.
function DataService.AddXP(player: Player, amount: number)
	local data = dataOf(player)
	if not data or amount <= 0 then
		return
	end
	if ReplicatedStorage:GetAttribute("Storm") == true then
		amount *= Config.Storm.RewardMultiplier -- E9-1
	end
	local level, xp, gained = Progression.AddXP(data.Level, data.XP, amount, Config.Levels)
	data.Level, data.XP = level, xp
	-- E14-6 Patang Pass: the same XP fills the pass; pay every tier just reached
	local P = Config.Pass
	local pass = passState(data)
	pass.XP += math.floor(amount + 0.5)
	local reached = Progression.SeasonTier(pass.XP, P.TierXP, #P.Tiers)
	while pass.Paid < reached do
		pass.Paid += 1
		local tier = P.Tiers[pass.Paid]
		local text = ""
		if tier.Kite then
			local kite = Config.Kites.List[tier.Kite]
			if kite and (data.KiteCounts[tier.Kite] or 0) <= 0 then
				data.KiteCounts[tier.Kite] = 1
				text = kite.DisplayName .. " kite!"
			else
				data.Coins += P.DuplicateCoins
				text = P.DuplicateCoins .. " coins"
			end
		elseif tier.Capsules then
			data.Capsules += tier.Capsules
			text = tier.Capsules .. (if tier.Capsules == 1 then " capsule" else " capsules")
		else
			data.Coins += tier.Coins or 0
			text = (tier.Coins or 0) .. " coins"
		end
		if kiteEvents then
			kiteEvents:FireClient(player, "PassTier", pass.Paid, text)
		end
	end
	publish(player)
	if gained > 0 and kiteEvents then
		kiteEvents:FireClient(player, "LevelUp", level)
		Analytics.Custom(player, "LevelUp", level)
	end
end

-- E12-2: log a one-time milestone ("FirstCut", "FirstLoot", "FirstPurchase"). True the first time.
function DataService.MarkFirst(player: Player, key: string): boolean
	local data = dataOf(player)
	if not data or data.Firsts[key] then
		return false
	end
	data.Firsts[key] = true
	Analytics.Custom(player, key)
	return true
end

-- E14-5: pay collection sets just completed.
local function checkSets(player: Player, data: Data)
	local progress = Progression.SetProgress(function(id: string): boolean
		return DataService.OwnsKiteIn(data, id)
	end, Config.Kites.Order, function(id: string): string?
		local kite = Config.Kites.List[id]
		return if kite and not kite.PassOnly then kite.Rarity else nil -- E14-6 pass kites aren't in sets
	end)
	for _, rarity in Config.Rarities.Order do
		local p = progress[rarity]
		local reward = Config.Collections.Rewards[rarity]
		if p and reward and p.Total > 0 and p.Have >= p.Total and not data.Sets[rarity] then
			data.Sets[rarity] = true
			data.Capsules += reward.Capsules
			DataService.AddCoins(player, reward.Coins, "Achievement") -- publishes; not doubled
			if kiteEvents then
				kiteEvents:FireClient(player, "SetDone", rarity, reward.Coins)
			end
		end
	end
end

function DataService.AddKite(player: Player, kiteId: string)
	local data = dataOf(player)
	if not data or not Config.Kites.List[kiteId] or kiteId == Config.Kites.Starter then
		return
	end
	data.KiteCounts[kiteId] = (data.KiteCounts[kiteId] or 0) + 1
	publish(player)
	checkSets(player, data)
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

-- E4-5 tails
function DataService.OwnsTail(player: Player, tailId: string): boolean
	local data = dataOf(player)
	return data ~= nil and data.TailsOwned[tailId] == true
end

function DataService.AddTail(player: Player, tailId: string)
	local data = dataOf(player)
	if data and Config.Tails.List[tailId] then
		data.TailsOwned[tailId] = true
		publish(player)
	end
end

function DataService.EquipTail(player: Player, tailId: string): boolean
	local data = dataOf(player)
	if not data or not data.TailsOwned[tailId] then
		return false
	end
	data.Tail = tailId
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

local function addStat(data: Data, stat: string, amount: number)
	data.Stats[stat] = (data.Stats[stat] or 0) + amount
end

-- E14-2: pay any achievements the player has just reached.
local function checkAchievements(player: Player, data: Data)
	local stats: { [string]: number } = table.clone(data.Stats)
	stats.LoginStreak = data.Login.Streak
	local A = Config.Achievements
	for _, id in Progression.NewAchievements(stats, A.Order, A.List, data.Achievements) do
		local def = A.List[id]
		data.Achievements[id] = true
		data.Capsules += def.Capsules
		DataService.AddCoins(player, def.Coins, "Achievement") -- publishes
		if kiteEvents then
			kiteEvents:FireClient(player, "Achievement", def.Name, def.Coins)
		end
	end
end

-- E15-2: a kite loop landed. Pays it, counts it (Tricks, BestCombo stats) and checks achievements.
function DataService.Trick(player: Player, coins: number, combo: number)
	local data = dataOf(player)
	if not data then
		return
	end
	data.Stats.Tricks = (data.Stats.Tricks or 0) + 1
	data.Stats.BestCombo = math.max(data.Stats.BestCombo or 0, combo)
	if coins > 0 then
		DataService.AddCoins(player, coins, "Trick")
	end
	publish(player)
	checkAchievements(player, data)
end

-- E15-1: a sky charm was caught. Pays it, counts it (Charms stat) and checks achievements.
function DataService.CatchCharm(player: Player, coins: number, xp: number, capsules: number)
	local data = dataOf(player)
	if not data then
		return
	end
	data.Stats.Charms = (data.Stats.Charms or 0) + 1
	data.Capsules += capsules
	if coins > 0 then
		DataService.AddCoins(player, coins, "Charm")
	end
	if xp > 0 then
		DataService.AddXP(player, xp)
	end
	publish(player)
	checkAchievements(player, data)
end

-- E14-4: keep the best cut streak (a lifetime stat) and pay the streak bonus.
function DataService.RecordCutStreak(player: Player, streak: number)
	local data = dataOf(player)
	if not data then
		return
	end
	if streak > (data.Stats.BestCutStreak or 0) then
		data.Stats.BestCutStreak = streak
	end
	local bonus = Progression.CutStreakBonus(streak, Config.CutStreak)
	if bonus > 0 then
		DataService.AddCoins(player, bonus, "Cut") -- publishes
	else
		publish(player)
	end
	checkAchievements(player, data)
end

--------------------------------------------------------------------------------
-- Daily quests, E8-2
--------------------------------------------------------------------------------

-- Give the player today's quests if the UTC day has changed since their last set.
local function refreshQuestDay(player: Player, data: Data)
	local today = Progression.UtcDay(os.time())
	if data.Quests.Day == today then
		return
	end
	local list = {}
	for _, index in Progression.PickDaily(#Config.Quests.Pool, Config.Quests.PerDay, player.UserId, today) do
		table.insert(list, { Id = Config.Quests.Pool[index].Id, Progress = 0, Done = false })
	end
	data.Quests = { Day = today, List = list }
	publish(player)
end

local function questProgress(player: Player, data: Data, stat: string, amount: number)
	refreshQuestDay(player, data)
	local changed = false
	for _, q in data.Quests.List do
		local def = questById[q.Id]
		if def and def.Stat == stat and not q.Done then
			q.Progress = math.min(def.Goal, q.Progress + amount)
			changed = true
			if q.Progress >= def.Goal then
				q.Done = true
				DataService.AddCoins(player, def.Coins, "Quest")
				DataService.AddXP(player, def.XP)
				data.Capsules += Config.Capsules.PerQuest -- E5-3
				if kiteEvents then
					kiteEvents:FireClient(player, "QuestDone", def.Text, def.Coins)
				end
			end
		end
	end
	if changed then
		publish(player)
	end
end

--------------------------------------------------------------------------------
-- Gameplay events: one place for coins, XP, stats, quests and first-time analytics.
--------------------------------------------------------------------------------

-- Set by EventService (E9-2) to hear about gameplay events without a circular require.
DataService.OnRecord = nil :: ((Player, GameEvent) -> ())?

function DataService.Record(player: Player, event: GameEvent)
	local data = dataOf(player)
	if not data then
		return
	end
	if DataService.OnRecord then
		task.spawn(DataService.OnRecord, player, event)
	end
	local E, Lv = Config.Economy, Config.Levels
	if event == "Launch" then
		addStat(data, "Launches", 1)
		DataService.AddXP(player, Lv.LaunchXP)
		questProgress(player, data, "Launches", 1)
	elseif event == "Pech" then
		addStat(data, "Pechs", 1)
		questProgress(player, data, "Pechs", 1)
	elseif event == "Cut" then
		addStat(data, "Cuts", 1)
		DataService.AddCoins(player, E.CutReward, "Cut")
		DataService.AddXP(player, Lv.CutXP)
		DataService.MarkFirst(player, "FirstCut")
		questProgress(player, data, "Cuts", 1)
	elseif event == "Loot" then
		addStat(data, "Loots", 1)
		DataService.AddCoins(player, E.LootReward, "Loot")
		DataService.AddXP(player, Lv.LootXP)
		DataService.MarkFirst(player, "FirstLoot")
		questProgress(player, data, "Loots", 1)
	elseif event == "FlightMinute" then
		addStat(data, "FlightSeconds", E.FlightRewardEverySeconds)
		DataService.AddCoins(player, E.FlightReward, "Flight")
		DataService.AddXP(player, Lv.FlightXP)
		questProgress(player, data, "FlightMinutes", E.FlightRewardEverySeconds / 60)
	end
	checkAchievements(player, data)
end

--------------------------------------------------------------------------------
-- Tutorial, E11-1
--------------------------------------------------------------------------------

-- Marks the tutorial finished (or skipped). The reward is paid once, only for finishing, and only
-- if the server saw the player launch a kite (so it can't be claimed by a fake message).
function DataService.CompleteTutorial(player: Player, skipped: boolean)
	local data = dataOf(player)
	if not data or data.TutorialDone then
		return
	end
	data.TutorialDone = true
	publish(player)
	if skipped then
		Analytics.Custom(player, "TutorialSkipped")
		return
	end
	Analytics.Custom(player, "TutorialDone")
	if (data.Stats.Launches or 0) >= 1 then
		DataService.AddCoins(player, Config.Tutorial.RewardCoins, "Tutorial")
	end
end

--------------------------------------------------------------------------------
-- Capsules, E5-3
--------------------------------------------------------------------------------

-- E9-2: pay the Basant goal reward once per player per week. Returns true if it was paid.
function DataService.GrantEventReward(player: Player, week: number, coins: number, capsules: number): boolean
	local data = dataOf(player)
	if not data or data.BasantWeek == week then
		return false
	end
	data.BasantWeek = week
	data.Capsules += capsules
	DataService.AddCoins(player, coins, "Event")
	publish(player)
	return true
end

-- E7-3 gifts: how many the player can still send today.
function DataService.GiftsLeft(player: Player): number
	local data = dataOf(player)
	if not data then
		return 0
	end
	if data.Gifts.Day ~= Progression.UtcDay(os.time()) then
		return Config.Gifts.PerDay
	end
	return math.max(0, Config.Gifts.PerDay - data.Gifts.Count)
end

-- E6-3 roof likes: liker likes owner's rooftop. Once per owner per UTC day, Config.Likes.PerDay a day; the owner
-- gets Config.Likes.Coins per like up to CoinsPerDay. Returns ok, a message for the liker, and the coins paid.
local function freshLikes(data: Data, today: number)
	if data.Likes.Day ~= today then
		data.Likes = { Day = today, Given = {}, GivenCount = 0, PaidCoins = 0 }
	end
end

function DataService.Like(liker: Player, owner: Player): (boolean, string, number)
	local a, b = dataOf(liker), dataOf(owner)
	if not a or not b or liker == owner then
		return false, "You can't like this rooftop", 0
	end
	local L = Config.Likes
	local today = Progression.UtcDay(os.time())
	freshLikes(a, today)
	freshLikes(b, today)
	local key = tostring(owner.UserId)
	if a.Likes.Given[key] then
		return false, "You already liked this rooftop today", 0
	end
	if a.Likes.GivenCount >= L.PerDay then
		return false, "No likes left today. Back tomorrow!", 0
	end
	a.Likes.Given[key] = true
	a.Likes.GivenCount += 1
	b.Stats.Likes = (b.Stats.Likes or 0) + 1
	local pay = math.max(0, math.min(L.Coins, L.CoinsPerDay - b.Likes.PaidCoins))
	b.Likes.PaidCoins += pay
	if pay > 0 then
		DataService.AddCoins(owner, pay, "Like")
	end
	publish(owner)
	checkAchievements(owner, b)
	return true, "You liked " .. owner.DisplayName .. "'s rooftop ❤", pay
end

-- Move one copy of a kite from giver to receiver. Checks ownership and today's limit; true if moved.
function DataService.GiveKite(giver: Player, receiver: Player, kiteId: string): boolean
	local from, to = dataOf(giver), dataOf(receiver)
	if not from or not to or giver == receiver or kiteId == Config.Kites.Starter or not Config.Kites.List[kiteId] then
		return false
	end
	if (from.KiteCounts[kiteId] or 0) <= 0 or DataService.GiftsLeft(giver) <= 0 then
		return false
	end
	local today = Progression.UtcDay(os.time())
	if from.Gifts.Day ~= today then
		from.Gifts = { Day = today, Count = 0 }
	end
	from.Gifts.Count += 1
	DataService.RemoveKite(giver, kiteId) -- publishes; unequips if it was the last copy
	DataService.AddKite(receiver, kiteId) -- publishes; may complete a set
	return true
end

-- E10-3: the reward for a watched ad (called once per receipt by MonetizationService).
function DataService.GrantAdReward(player: Player)
	local data = dataOf(player)
	if not data then
		return
	end
	local today = Progression.UtcDay(os.time())
	if data.Ads.Day ~= today then
		data.Ads = { Day = today, Count = 0 }
	end
	data.Ads.Count += 1
	data.Capsules += Config.Monetization.RewardedAd.Capsules
	publish(player)
end

-- E10-4: pay the Festival Pass daily gift if it hasn't been paid today. Returns true if paid.
function DataService.ClaimFestivalGift(player: Player): boolean
	local data = dataOf(player)
	local today = Progression.UtcDay(os.time())
	if not data or data.FestivalDay == today then
		return false
	end
	local F = Config.Monetization.FestivalPass
	data.FestivalDay = today
	data.Capsules += F.DailyCapsules
	DataService.AddCoins(player, F.DailyCoins, "Purchase") -- a paid perk: not doubled by storms or 2x Coins
	publish(player)
	return true
end

-- E14-1: pay the daily login reward if today's is due. Sets DailyPaid (the time) so the client shows the calendar.
local function claimDaily(player: Player, data: Data)
	local today = Progression.UtcDay(os.time())
	local streak, due = Progression.LoginStreak(data.Login.Day, data.Login.Streak, today)
	if not due then
		return
	end
	data.Login.Day = today
	data.Login.Streak = streak
	local coins, capsules = Progression.DailyReward(streak, Config.Daily)
	data.Capsules += capsules
	DataService.AddCoins(player, coins, "Daily") -- publishes
	player:SetAttribute("DailyPaid", os.time())
	checkAchievements(player, data)
end

-- E6-2: the live decor tables (DecorService changes them, then calls DecorChanged).
function DataService.GetDecor(player: Player): ({ [string]: number }?, { Placement }?)
	local data = dataOf(player)
	if not data then
		return nil, nil
	end
	return data.DecorOwned, data.Decor
end

function DataService.DecorChanged(player: Player)
	publish(player)
end

-- Use one capsule if the player has any. Returns true if one was used.
function DataService.TakeCapsule(player: Player): boolean
	local data = dataOf(player)
	if not data or data.Capsules < 1 then
		return false
	end
	data.Capsules -= 1
	publish(player)
	return true
end

--------------------------------------------------------------------------------
-- Developer product receipts, E10-2
--------------------------------------------------------------------------------

-- Grant a purchase exactly once and report true only after the grant is saved, so
-- ProcessReceipt can safely answer PurchaseGranted. Returns false to make Roblox retry later.
function DataService.HandlePurchase(player: Player, purchaseId: string, grant: () -> ()): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local data = profile.Data :: Data
	if not table.find(data.PurchaseIds, purchaseId) then
		grant()
		table.insert(data.PurchaseIds, purchaseId)
		while #data.PurchaseIds > Config.Monetization.ReceiptHistory do
			table.remove(data.PurchaseIds, 1)
		end
	end
	local function saved(): boolean
		local last = profile.LastSavedData
		return last ~= nil and typeof(last.PurchaseIds) == "table" and table.find(last.PurchaseIds, purchaseId) ~= nil
	end
	if saved() then
		return true
	end
	profile:Save()
	local deadline = os.clock() + Config.Monetization.SaveWaitSeconds
	while os.clock() < deadline and profile:IsActive() do
		if saved() then
			return true
		end
		task.wait(0.5)
	end
	return saved()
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
	refreshQuestDay(player, profile.Data :: Data)
	publish(player)
	player:SetAttribute("DataLoaded", true)
	claimDaily(player, profile.Data :: Data)
	checkAchievements(player, profile.Data :: Data) -- milestones reached before achievements existed
	checkSets(player, profile.Data :: Data)
end

function DataService.Start()
	ProfileStore.SetConstant("AUTO_SAVE_PERIOD", Config.Data.AutoSaveSeconds)
	store = ProfileStore.New(Config.Data.StoreName, TEMPLATE)
	kiteEvents = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("KiteEvents") :: RemoteEvent

	-- E11-3 settings: ("key", true/false) from the settings menu
	local settingsRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SettingsRequest") :: RemoteEvent
	settingsRemote.OnServerEvent:Connect(function(player: Player, key: any, value: any)
		local data = dataOf(player)
		if data and typeof(key) == "string" and Config.Settings.Defaults[key] ~= nil and typeof(value) == "boolean" then
			data.Settings[key] = value
			publish(player)
		end
	end)

	-- E14-3 titles: (achievement id) to wear it on your rooftop sign, "" to take it off
	local titleRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TitleRequest") :: RemoteEvent
	titleRemote.OnServerEvent:Connect(function(player: Player, id: any)
		local data = dataOf(player)
		if data and typeof(id) == "string" and (id == "" or data.Achievements[id] == true) then
			data.Title = id
			publish(player)
		end
	end)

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

	-- New quests at 00:00 UTC for everyone online.
	task.spawn(function()
		while true do
			task.wait(Config.Quests.CheckInterval)
			for player, profile in profiles do
				refreshQuestDay(player, profile.Data :: Data)
				claimDaily(player, profile.Data :: Data)
			end
		end
	end)
end

return DataService
