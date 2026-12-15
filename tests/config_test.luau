-- Config consistency checks (run with: python3 tools/test_config.py path/to/luau).
-- `Config` is provided by tools/test_config.py.
local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function orderMatchesList(name: string, order: { string }, list: { [string]: any })
	local seen = {}
	for _, id in order do
		check(name .. " order entry " .. id .. " exists", list[id] ~= nil)
		check(name .. " order entry " .. id .. " unique", not seen[id])
		seen[id] = true
	end
	for id in list do
		check(name .. " " .. id .. " is in Order", seen[id] == true)
	end
end

orderMatchesList("Kites", Config.Kites.Order, Config.Kites.List)
orderMatchesList("Rarities", Config.Rarities.Order, Config.Rarities.List)
orderMatchesList("Decor", Config.Decor.Order, Config.Decor.Items)

check("starter kite exists", Config.Kites.List[Config.Kites.Starter] ~= nil)
for id, kite in Config.Kites.List do
	check("kite " .. id .. " rarity known", Config.Rarities.List[kite.Rarity] ~= nil)
	check("kite " .. id .. " price ok", kite.Price == nil or kite.Price >= 0)
end

local oddsTotal = 0
for _, tier in Config.Rarities.Order do
	local odds = Config.Capsules.Odds[tier]
	check("capsule odds for " .. tier, typeof(odds) == "number" and odds >= 0)
	oddsTotal += odds or 0
	local hasKite = false
	for id, kite in Config.Kites.List do
		if kite.Rarity == tier and id ~= Config.Kites.Starter then
			hasKite = true
		end
	end
	check("capsule tier " .. tier .. " has a kite to give", (odds or 0) == 0 or hasKite)
end
check("capsule odds add to 100", math.abs(oddsTotal - 100) < 1e-9)

check("default string exists", Config.Strings.List[Config.Strings.Default] ~= nil)
for _, id in Config.Strings.Order do
	check("string order " .. id .. " exists", Config.Strings.List[id] ~= nil)
end
check("one-round string exists", Config.Strings.List[Config.Monetization.OneRoundString] ~= nil)

for _, id in Config.Monetization.ProductOrder do
	check("product order " .. id .. " exists", Config.Monetization.Products[id] ~= nil)
end
for _, id in Config.Monetization.PassOrder do
	check("pass order " .. id .. " exists", Config.Monetization.Passes[id] ~= nil)
end

check("wind interval is 1-2 minutes", Config.Wind.MinChangeInterval == 60 and Config.Wind.MaxChangeInterval == 120)
check("pull combo: tugs chain within the window", Config.PullCombo.MaxTug < Config.PullCombo.Window and Config.PullCombo.MaxCombo >= 2)
check("line min < max", Config.Line.MinLength < Config.Line.MaxLength)
check("basant fits in a week", Config.Basant.WeekDay >= 0 and Config.Basant.WeekDay <= 6
	and Config.Basant.StartHourUtc * 60 + Config.Basant.DurationMinutes <= 24 * 60)
check("decor grid odd", Config.Decor.Grid % 2 == 1)
check("decor pad clear covers the pad", Config.Decor.PadClear * 2 >= 12)
check("leaderboard rows sane", Config.Leaderboard.Rows >= 1 and Config.Leaderboard.Rows <= 100)
check("duel lasts", Config.Duel.Seconds > 10 and Config.Duel.InviteSeconds > 3)
check("rematch window", Config.Duel.RematchSeconds >= 5 and Config.Duel.RematchSeconds <= 30)

for _, quest in Config.Quests.Pool do
	check("quest " .. quest.Id .. " goal > 0", quest.Goal > 0)
end

-- E11-3 settings
check("daily rewards are positive", Config.Daily.BaseCoins > 0 and Config.Daily.PerDay >= 0 and Config.Daily.Capsules >= 0)
check("daily week fits the 7 calendar tiles", Config.Daily.WeekDays == 7)
check("daily capsule day is in the week", Config.Daily.CapsuleDay >= 1 and Config.Daily.CapsuleDay <= Config.Daily.WeekDays)
check("daily popup closes itself", Config.Daily.ShowSeconds > 0)
do
	local F = Config.Flocks
	check("flocks pace", F.Every > 5 and F.EveryJitter >= 0 and F.Birds >= 1 and F.Speed > 0 and F.Distance > F.Radius)
	check("flock wobble", F.Radius > 0 and F.WobbleSeconds > 0 and F.WobbleAccel > 0 and F.WobbleAccel < Config.Kite.MaxAeroAccel * 2)
end
do -- E4-5 tails
	local T = Config.Tails
	check("default tail is free and listed", T.List[T.Default] ~= nil and T.List[T.Default].Price == 0 and T.Order[1] == T.Default)
	for _, id in T.Order do
		local def = T.List[id]
		check("tail " .. id .. " exists", def ~= nil)
		if def and id ~= T.Default then
			check("tail " .. id .. " priced, levelled, coloured", def.Price > 0 and def.Level >= 1 and #def.Colors >= 1 and #def.Colors <= 8)
		end
	end
end
check("likes are limited and pay", Config.Likes.PerDay >= 1 and Config.Likes.Coins > 0 and Config.Likes.CoinsPerDay >= Config.Likes.Coins and Config.Likes.PromptDistance > 5)
do
	local T = Config.Tricks
	check("trick timing", T.Seconds > 0.3 and T.Cooldown >= T.Seconds and T.ComboWindow > T.Cooldown)
	check("trick risk", T.LiftFactor > 0 and T.LiftFactor < 1 and T.MinHeight > 0)
	check("trick pay", T.Coins > 0 and T.PerCombo >= 0 and T.MaxCoins >= T.Coins and T.MaxCoinsPerMinute >= T.MaxCoins)
end
do
	local A = Config.Achievements
	local stats = { Cuts = true, Loots = true, Launches = true, Pechs = true, FlightSeconds = true, LoginStreak = true, BestCutStreak = true, Charms = true, Tricks = true, BestCombo = true, Likes = true }
	local seen = {}
	for _, id in A.Order do
		local def = A.List[id]
		check("achievement " .. id .. " is listed", def ~= nil)
		check("achievement " .. id .. " is not repeated", not seen[id])
		seen[id] = true
		if def then
			check("achievement " .. id .. " tracks a saved stat", stats[def.Stat] == true)
			check("achievement " .. id .. " goal and reward", def.Goal > 0 and def.Coins > 0 and def.Capsules >= 0)
			check("achievement " .. id .. " has a name and text", #def.Name > 0 and #def.Text > 0)
		end
	end
	for id in A.List do
		check("achievement " .. id .. " is in Order", seen[id] == true)
	end
end
check("cut streak rules", Config.CutStreak.From >= 2 and Config.CutStreak.PerCut > 0 and Config.CutStreak.MaxBonus >= Config.CutStreak.PerCut and Config.CutStreak.AnnounceFrom >= Config.CutStreak.From)
for _, rarity in Config.Rarities.Order do
	local reward = Config.Collections.Rewards[rarity]
	check("collection reward for " .. rarity, reward ~= nil and reward.Coins > 0 and reward.Capsules >= 0)
end
check("gift limits", Config.Gifts.PerDay >= 1 and Config.Gifts.MinLevel >= 1 and Config.Gifts.Cooldown >= 0)
check("pass length and tier xp", Config.Pass.Weeks >= 1 and Config.Pass.TierXP > 0 and #Config.Pass.Tiers >= 5)
for i, tier in Config.Pass.Tiers do
	if tier.Kite then
		local kite = Config.Kites.List[tier.Kite]
		check("pass tier " .. i .. " kite exists and is pass-only", kite ~= nil and kite.PassOnly == true and kite.Price == nil)
	else
		check("pass tier " .. i .. " pays", (tier.Coins or 0) > 0 or (tier.Capsules or 0) > 0)
	end
end
do
	local C = Config.Charms
	check("charm timing", C.Every > 0 and C.Max >= 1 and C.Lifetime > C.Every and C.Radius > 0)
	check("charm spawn ranges", C.Distance.Min > C.Radius and C.Distance.Max >= C.Distance.Min and C.Height.Max >= C.Height.Min)
	local total = 0
	for _, id in C.Order do
		local def = C.Kinds[id]
		check("charm " .. id .. " defined", def ~= nil and C.Weights[id] ~= nil)
		if def then
			check("charm " .. id .. " pays", def.Coins + def.XP + def.Capsules > 0 and #def.Icon > 0)
		end
		total += C.Weights[id] or 0
	end
	check("charm weights", total > 0)
end
check("settings fit the 4 menu rows", #Config.Settings.Order >= 1 and #Config.Settings.Order <= 4)
for _, key in Config.Settings.Order do
	check("setting " .. key .. " has a default", typeof(Config.Settings.Defaults[key]) == "boolean")
	check("setting " .. key .. " has a label", typeof(Config.Settings.Labels[key]) == "string")
end
check("music volume", Config.Music.Volume >= 0 and Config.Music.Volume <= 1)

print(string.format("config: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("config checks failed")
end
