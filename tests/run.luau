-- Offline unit tests for the pure modules. Run: luau tests/run.luau (from the project root).
-- A tiny Vector3 stand-in, because the Luau CLI has no Roblox types.
local V = {}
V.__index = V
local function new(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__add = function(a, b) return new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, s) return new(a.X * s, a.Y * s, a.Z * s) end
V.__div = function(a, s) return new(a.X / s, a.Y / s, a.Z / s) end
function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
V.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	return V[k]
end

local Geometry = require("../src/shared/Geometry")
local PechRules = require("../src/server/PechRules")
local Progression = require("../src/shared/Progression")

local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (detail and (": " .. detail) or "")) end
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

-- Geometry -------------------------------------------------------------------
do
	local d = Geometry.ClosestPointsSegments(new(-1, 0, 0), new(1, 0, 0), new(0, -1, 0), new(0, 1, 0))
	check("crossing X segments touch", near(d, 0), tostring(d))
	d = Geometry.ClosestPointsSegments(new(0, 0, 0), new(10, 0, 0), new(0, 2, 0), new(10, 2, 0))
	check("parallel segments 2 apart", near(d, 2), tostring(d))
	d = Geometry.ClosestPointsSegments(new(-1, 0, 0), new(1, 0, 0), new(0, -1, 3), new(0, 1, 3))
	check("skew segments 3 apart", near(d, 3), tostring(d))
	d = Geometry.ClosestPointsSegments(new(0, 0, 0), new(1, 0, 0), new(5, -1, 0), new(5, 1, 0))
	check("closest point clamps to segment end", near(d, 4), tostring(d))
	local dist, c1, c2, s, t = Geometry.ClosestPointsSegments(new(0, 0, 0), new(4, 0, 0), new(1, -2, 1), new(1, 2, 1))
	check("closest params", near(dist, 1) and near(s, 0.25) and near(t, 0.5), string.format("%f %f %f", dist, s, t))
	d = Geometry.ClosestPointsSegments(new(2, 2, 2), new(2, 2, 2), new(0, 0, 0), new(4, 0, 0))
	check("degenerate segment (point)", near(d, math.sqrt(8)), tostring(d))
end

-- PechRules ------------------------------------------------------------------
local rules = { PullDamage = 40, LetOutDamage = 10, GripDrainPerSecond = 0.6, GripRecoverPerSecond = 0.45, MaxDuration = 12 }

local function fight(statsA, statsB, patternA, patternB)
	local a = PechRules.NewFighter(statsA.Health, statsA.Sharpness)
	local b = PechRules.NewFighter(statsB.Health, statsB.Sharpness)
	local dt, t = 1 / 60, 0
	while true do
		a.pulling = patternA(t)
		b.pulling = patternB(t)
		PechRules.Step(a, b, dt, rules)
		t += dt
		local outcome = PechRules.Outcome(a, b, t, rules)
		if outcome then return outcome, t, a, b end
	end
end

local plain = { Health = 100, Sharpness = 1 }
local thunder = { Health = 125, Sharpness = 1.3 }
local hold = function() return true end
local never = function() return false end
local pulse = function(t) return t % 1.2 < 0.5 end

do
	local o, t = fight(plain, plain, hold, pulse)
	check("pulsing beats holding", o == "B", o .. " at " .. string.format("%.1f", t))
	o, t = fight(plain, plain, pulse, never)
	check("pulsing beats only letting out", o == "A", o)
	check("a pech is decided quickly", t < 8, string.format("%.1fs", t))
	print(string.format("  pulse vs let-out decided in %.1fs", t))
	o = fight(plain, plain, never, never)
	check("identical play is a draw", o == "None", o)
	o = fight(thunder, plain, pulse, pulse)
	check("better string wins with equal timing", o == "A", o)
	o = fight(plain, thunder, function(t) return t % 1.0 < 0.35 end, hold)
	check("skill can beat a better string", o == "A", o)
	local _, _, a = fight(plain, plain, hold, never)
	check("grip drains to zero when holding", near(a.grip, 0), tostring(a.grip))
end

-- Progression ----------------------------------------------------------------
do
	local lr = { BaseXP = 100, PerLevelXP = 60, MaxLevel = 50 }
	check("xp to level 2", Progression.XPToNext(1, lr) == 100)
	check("xp to level 3", Progression.XPToNext(2, lr) == 160)
	local level, xp, gained = Progression.AddXP(1, 0, 99, lr)
	check("no level up below threshold", level == 1 and xp == 99 and gained == 0)
	level, xp, gained = Progression.AddXP(1, 99, 1, lr)
	check("level up exactly at threshold", level == 2 and xp == 0 and gained == 1)
	level, xp, gained = Progression.AddXP(1, 0, 100 + 160 + 50, lr)
	check("multi-level gain keeps leftover", level == 3 and xp == 50 and gained == 2, level .. " " .. xp)
	level, xp = Progression.AddXP(49, 0, 1e9, lr)
	check("capped at max level", level == 50 and xp == 0)
	level, xp = Progression.AddXP(5, 10, -500, lr)
	check("negative xp ignored", level == 5 and xp == 10)

	check("utc day boundary", Progression.UtcDay(86399) == 0 and Progression.UtcDay(86400) == 1)
	-- 2026-12-14 is a Monday: 1797206400. The second before it is still the previous week.
	check("week starts monday", Progression.WeekId(1797206400) == Progression.WeekId(1797206399) + 1)
	check("week same within", Progression.WeekId(1797206400) == Progression.WeekId(1797206400 + 6 * 86400 + 86399))
	do
		local sat15 = 1797206400 + 5 * 86400 + 15 * 3600
		local a1, s1 = Progression.EventWindow(sat15 - 1, 5, 15, 60)
		local a2, s2, e2 = Progression.EventWindow(sat15 + 1800, 5, 15, 60)
		local a3, s3 = Progression.EventWindow(sat15 + 3600, 5, 15, 60)
		check("event not yet", not a1 and s1 == sat15)
		check("event running", a2 and s2 == sat15 and e2 == sat15 + 3600)
		check("event over rolls to next week", not a3 and s3 == sat15 + 7 * 86400)
	end
	check("week ends next monday", Progression.WeekEnds(1797206400 + 3600) == 1797206400 + 7 * 86400)
	local a = Progression.PickDaily(8, 3, 12345, 20435)
	local b = Progression.PickDaily(8, 3, 12345, 20435)
	check("daily pick is stable", a[1] == b[1] and a[2] == b[2] and a[3] == b[3])
	local distinct = a[1] ~= a[2] and a[2] ~= a[3] and a[1] ~= a[3]
	local inRange = true
	for _, i in a do inRange = inRange and i >= 1 and i <= 8 end
	check("daily pick: 3 different quests in range", distinct and inRange)
	local changed = 0
	for day = 20435, 20464 do
		local c = Progression.PickDaily(8, 3, 12345, day)
		local d = Progression.PickDaily(8, 3, 12345, day + 1)
		if c[1] ~= d[1] or c[2] ~= d[2] or c[3] ~= d[3] then changed += 1 end
	end
	check("daily pick changes from day to day", changed >= 25, tostring(changed) .. "/30")
	local counts = {}
	for user = 1, 2000 do
		for _, i in Progression.PickDaily(8, 3, user, 20435) do counts[i] = (counts[i] or 0) + 1 end
	end
	local fair = true
	for i = 1, 8 do fair = fair and (counts[i] or 0) > 600 and (counts[i] or 0) < 900 end
	check("every quest gets picked about equally", fair)
end

-- Capsule odds (E5-3) ---------------------------------------------------------
do
	local order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
	local odds = { Common = 60, Rare = 25, Epic = 10, Legendary = 4, Mythic = 1 }
	check("roll 0 is Common", Progression.WeightedPick(odds, order, 0) == "Common")
	check("roll just under 0.6 is Common", Progression.WeightedPick(odds, order, 0.5999) == "Common")
	check("roll 0.6 is Rare", Progression.WeightedPick(odds, order, 0.6) == "Rare")
	check("roll 0.995 is Mythic", Progression.WeightedPick(odds, order, 0.995) == "Mythic")
	check("roll near 1 is Mythic", Progression.WeightedPick(odds, order, 0.99999) == "Mythic")
	check("zero weights give nil", Progression.WeightedPick({}, order, 0.5) == nil)
	local pct = Progression.OddsPercent(odds, order)
	check("odds add to 100%", math.abs(pct.Common + pct.Rare + pct.Epic + pct.Legendary + pct.Mythic - 100) < 1e-9)
	check("mythic is 1%", math.abs(pct.Mythic - 1) < 1e-9)
	-- Empirical: 100k evenly spaced rolls land on the stated odds exactly.
	local counts = {}
	for i = 0, 99999 do
		local k = Progression.WeightedPick(odds, order, i / 100000)
		counts[k] = (counts[k] or 0) + 1
	end
	check("rolls match odds", counts.Common == 60000 and counts.Rare == 25000 and counts.Mythic == 1000,
		string.format("%d %d %d", counts.Common or 0, counts.Rare or 0, counts.Mythic or 0))
end

-- Button sizes (E11-2) are checked by tools/check_ui.py.

do
	local DecorGrid = require("../src/shared/DecorGrid")
	local S = { Cell = 4, Grid = 7, PadClear = 8, BlockedCells = { "2,1", "3,1", "7,7" } }
	local x, z = DecorGrid.Offset(S, 1, 7)
	check("decor offset corner", x == -12 and z == 12)
	local cx, cz = DecorGrid.CellAt(S, -11.2, 12.9)
	check("decor cell at", cx == 1 and cz == 7)
	check("decor off grid", DecorGrid.CellAt(S, 15, 0) == nil)
	check("decor pad blocked", not DecorGrid.IsValidCell(S, 4, 4) and not DecorGrid.IsValidCell(S, 5, 3))
	check("decor ring free", DecorGrid.IsValidCell(S, 2, 2) and DecorGrid.IsValidCell(S, 6, 4))
	check("decor listed blocked", not DecorGrid.IsValidCell(S, 7, 7) and not DecorGrid.IsValidCell(S, 2, 1))
	check("decor rejects junk", not DecorGrid.IsValidCell(S, 1.5, 2) and not DecorGrid.IsValidCell(S, "1", 2) and not DecorGrid.IsValidCell(S, 0, 3))
	local free = 0
	for a = 1, 7 do
		for b = 1, 7 do
			if DecorGrid.IsValidCell(S, a, b) then
				free += 1
			end
		end
	end
	check("decor free cells", free == 49 - 9 - 3)
end

do
	local Progression = require("../src/shared/Progression")
	local R = { BaseCoins = 50, PerDay = 25, WeekDays = 7, CapsuleDay = 7, Capsules = 1 }
	local s1, due1 = Progression.LoginStreak(-1, 0, 100)
	check("daily first login", s1 == 1 and due1)
	local s2, due2 = Progression.LoginStreak(100, 1, 101)
	check("daily next day", s2 == 2 and due2)
	local s3, due3 = Progression.LoginStreak(101, 2, 101)
	check("daily same day not paid", s3 == 2 and not due3)
	local s4, due4 = Progression.LoginStreak(98, 5, 101)
	check("daily missed day resets", s4 == 1 and due4)
	local c1, k1 = Progression.DailyReward(1, R)
	local c7, k7 = Progression.DailyReward(7, R)
	local c8, k8 = Progression.DailyReward(8, R)
	check("daily rewards", c1 == 50 and k1 == 0 and c7 == 200 and k7 == 1 and c8 == 50 and k8 == 0)
	local week = Progression.DailyCalendar(9, R)
	check("daily calendar week 2", #week == 7 and week[1].Day == 8 and week[2].State == "today" and week[1].State == "done" and week[7].State == "next" and week[7].Capsules == 1)
end

do
	local Progression = require("../src/shared/Progression")
	local list = {
		A = { Name = "A", Text = "", Stat = "Cuts", Goal = 1, Coins = 1, Capsules = 0 },
		B = { Name = "B", Text = "", Stat = "Cuts", Goal = 10, Coins = 1, Capsules = 0 },
		C = { Name = "C", Text = "", Stat = "Loots", Goal = 2, Coins = 1, Capsules = 0 },
	}
	local order = { "A", "B", "C" }
	local got = Progression.NewAchievements({ Cuts = 3, Loots = 2 }, order, list, { C = true })
	check("achievements new only", #got == 1 and got[1] == "A")
	check("achievements none", #Progression.NewAchievements({}, order, list, {}) == 0)
	check("achievement progress", Progression.AchievementProgress({ Cuts = 5 }, list.B) == 0.5 and Progression.AchievementProgress({ Cuts = 50 }, list.B) == 1)
end

do
	local Progression = require("../src/shared/Progression")
	local R = { From = 2, PerCut = 10, MaxBonus = 60 }
	check("featured kite rotates", Progression.FeaturedKite(0, { "A", "B", "C" }) == "A" and Progression.FeaturedKite(1, { "A", "B", "C" }) == "B"
		and Progression.FeaturedKite(5, { "A" }) == "A" and Progression.FeaturedKite(3, {}) == nil)
	check("sale price", Progression.SalePrice(1000, 0.25) == 750 and Progression.SalePrice(333, 0.25) == 250 and Progression.SalePrice(4, 0.5) == 5)
	check("trick coins", Progression.TrickCoins(1, 2, 1, 8, 0, 40) == 2 and Progression.TrickCoins(4, 2, 1, 8, 0, 40) == 5
		and Progression.TrickCoins(30, 2, 1, 8, 0, 40) == 8)
	check("trick coins capped per minute", Progression.TrickCoins(5, 2, 1, 8, 38, 40) == 2 and Progression.TrickCoins(5, 2, 1, 8, 45, 40) == 0)
	check("cut streak bonus", Progression.CutStreakBonus(1, R) == 0 and Progression.CutStreakBonus(2, R) == 10
		and Progression.CutStreakBonus(4, R) == 30 and Progression.CutStreakBonus(20, R) == 60)
end

do
	local Progression = require("../src/shared/Progression")
	local kites = { A = { Rarity = "Common" }, B = { Rarity = "Common" }, C = { Rarity = "Rare" } }
	local owned = { A = true, C = true }
	local p = Progression.SetProgress(function(id: string): boolean
		return owned[id] == true
	end, { "A", "B", "C" }, function(id: string): string?
		local kite = (kites :: any)[id]
		return if kite then kite.Rarity else nil
	end)
	check("set progress", p.Common.Have == 1 and p.Common.Total == 2 and p.Rare.Have == 1 and p.Rare.Total == 1)
end

do
	local Progression = require("../src/shared/Progression")
	local t = 1700000000
	local id = Progression.SeasonId(t, 4)
	local ends = Progression.SeasonEnds(t, 4)
	check("pass season boundaries", ends > t and Progression.SeasonId(ends, 4) == id + 1 and Progression.SeasonId(ends - 1, 4) == id)
	local r1, p1 = Progression.SeasonTier(450, 200, 20)
	local r2, p2 = Progression.SeasonTier(1e9, 200, 20)
	check("pass tiers", r1 == 2 and math.abs(p1 - 0.25) < 1e-9 and r2 == 20 and p2 == 1)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then error("tests failed") end
