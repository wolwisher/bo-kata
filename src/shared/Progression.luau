--!strict
-- Pure progression maths (no Roblox services), unit-tested in tests/run.luau.
-- Levels (E8-1) and the daily quest pick (E8-2).

local Progression = {}

export type LevelRules = { BaseXP: number, PerLevelXP: number, MaxLevel: number }

-- XP needed to go from `level` to `level + 1`.
function Progression.XPToNext(level: number, rules: LevelRules): number
	return rules.BaseXP + rules.PerLevelXP * (level - 1)
end

-- Add XP. Returns the new level, the XP into that level, and how many levels were gained.
function Progression.AddXP(level: number, xp: number, amount: number, rules: LevelRules): (number, number, number)
	local startLevel = level
	xp += math.max(0, amount)
	while level < rules.MaxLevel do
		local need = Progression.XPToNext(level, rules)
		if xp < need then
			break
		end
		xp -= need
		level += 1
	end
	if level >= rules.MaxLevel then
		level = rules.MaxLevel
		xp = 0
	end
	return level, xp, level - startLevel
end

-- Whole days since the Unix epoch in UTC, so the quest day changes at 00:00 UTC.
function Progression.UtcDay(unixTime: number): number
	return math.floor(unixTime / 86400)
end

-- E4-4 kite of the day: one of the shop kites (ids, in shop order) is featured each UTC day. Steps by 7 a
-- day so neighbouring days differ when there are several kites.
function Progression.FeaturedKite(day: number, ids: { string }): string?
	if #ids == 0 then
		return nil
	end
	return ids[(day * 7) % #ids + 1]
end

-- The sale price: Discount off, rounded to the nearest 5 coins, never below 5.
function Progression.SalePrice(price: number, discount: number): number
	return math.max(5, math.floor(price * (1 - discount) / 5 + 0.5) * 5)
end

-- Weeks start Monday 00:00 UTC. 1970-01-05 (345600 s) was the first Monday after the epoch.
local WEEK, FIRST_MONDAY = 7 * 86400, 4 * 86400

function Progression.WeekId(unixTime: number): number
	return math.floor((unixTime - FIRST_MONDAY) / WEEK)
end

-- Unix time when the week containing unixTime ends.
-- Weekly event window. Returns whether it is running now, and the start and end of the current or next window.
function Progression.EventWindow(unixTime: number, weekDay: number, startHourUtc: number, durationMinutes: number): (boolean, number, number)
	local weekStart = Progression.WeekId(unixTime) * WEEK + FIRST_MONDAY
	local starts = weekStart + weekDay * 86400 + startHourUtc * 3600
	local ends = starts + durationMinutes * 60
	if unixTime >= ends then
		starts += WEEK
		ends += WEEK
	end
	return unixTime >= starts, starts, ends
end

function Progression.WeekEnds(unixTime: number): number
	return (Progression.WeekId(unixTime) + 1) * WEEK + FIRST_MONDAY
end

-- E14-1 daily login streak. Given the last paid day, the streak then, and today, returns the new streak and
-- whether today's reward is due (false when already paid today).
function Progression.LoginStreak(lastDay: number, streak: number, today: number): (number, boolean)
	if lastDay == today then
		return math.max(1, streak), false
	elseif lastDay == today - 1 then
		return math.max(0, streak) + 1, true
	end
	return 1, true
end

export type DailyRules = { BaseCoins: number, PerDay: number, WeekDays: number, CapsuleDay: number, Capsules: number }

-- Coins and capsules for a streak day (the week repeats: day 8 pays like day 1).
function Progression.DailyReward(streak: number, rules: DailyRules): (number, number)
	local dayOfWeek = (math.max(1, streak) - 1) % rules.WeekDays + 1
	local coins = rules.BaseCoins + rules.PerDay * (dayOfWeek - 1)
	return coins, if dayOfWeek == rules.CapsuleDay then rules.Capsules else 0
end

export type DailyTile = { Day: number, Coins: number, Capsules: number, State: string }

-- The week of the calendar that holds today: done / today / next tiles.
function Progression.DailyCalendar(streak: number, rules: DailyRules): { DailyTile }
	local s = math.max(1, streak)
	local first = math.floor((s - 1) / rules.WeekDays) * rules.WeekDays + 1
	local tiles: { DailyTile } = {}
	for day = first, first + rules.WeekDays - 1 do
		local coins, capsules = Progression.DailyReward(day, rules)
		table.insert(tiles, {
			Day = day,
			Coins = coins,
			Capsules = capsules,
			State = if day < s then "done" elseif day == s then "today" else "next",
		})
	end
	return tiles
end

-- E14-6 seasons: blocks of `weeks` weeks of week ids.
function Progression.SeasonId(unixTime: number, weeks: number): number
	return math.floor(Progression.WeekId(unixTime) / weeks)
end

function Progression.SeasonEnds(unixTime: number, weeks: number): number
	return ((Progression.SeasonId(unixTime, weeks) + 1) * weeks) * WEEK + FIRST_MONDAY
end

-- Tiers reached with this much pass XP (capped), and progress 0..1 toward the next one.
function Progression.SeasonTier(xp: number, tierXP: number, tiers: number): (number, number)
	local reached = math.min(tiers, math.floor(math.max(0, xp) / tierXP))
	if reached >= tiers then
		return tiers, 1
	end
	return reached, (math.max(0, xp) - reached * tierXP) / tierXP
end

-- E14-5: per rarity, how many of its kites are owned and how many there are.
function Progression.SetProgress(
	owns: (string) -> boolean,
	kiteOrder: { string },
	rarityOf: (string) -> string?
): { [string]: { Have: number, Total: number } }
	local out: { [string]: { Have: number, Total: number } } = {}
	for _, id in kiteOrder do
		local rarity = rarityOf(id)
		if rarity then
			local entry = out[rarity] or { Have = 0, Total = 0 }
			entry.Total += 1
			if owns(id) then
				entry.Have += 1
			end
			out[rarity] = entry
		end
	end
	return out
end

-- E14-4: bonus coins for the Nth cut in a row.
-- E15-2: coins for a landed loop at this combo (1 = a single loop), and how many of them still fit
-- under the per-minute cap.
function Progression.TrickCoins(combo: number, base: number, perCombo: number, max: number, earnedThisMinute: number, capPerMinute: number): number
	local coins = math.min(max, base + perCombo * math.max(0, combo - 1))
	return math.max(0, math.min(coins, capPerMinute - earnedThisMinute))
end

function Progression.CutStreakBonus(streak: number, rules: { From: number, PerCut: number, MaxBonus: number }): number
	if streak < rules.From then
		return 0
	end
	return math.min(rules.MaxBonus, rules.PerCut * (streak - rules.From + 1))
end

export type AchievementDef = { Name: string, Text: string, Stat: string, Goal: number, Coins: number, Capsules: number }

-- E14-2: achievements reached by these stats and not yet claimed, in display order.
function Progression.NewAchievements(
	stats: { [string]: number },
	order: { string },
	list: { [string]: AchievementDef },
	claimed: { [string]: boolean }
): { string }
	local out = {}
	for _, id in order do
		local def = list[id]
		if def and not claimed[id] and (stats[def.Stat] or 0) >= def.Goal then
			table.insert(out, id)
		end
	end
	return out
end

-- 0..1 progress toward an achievement.
function Progression.AchievementProgress(stats: { [string]: number }, def: AchievementDef): number
	if def.Goal <= 0 then
		return 1
	end
	return math.clamp((stats[def.Stat] or 0) / def.Goal, 0, 1)
end

-- Park–Miller generator: small enough to stay exact in doubles.
local function nextSeed(seed: number): number
	return (seed * 48271) % 2147483647
end

-- Pick `count` different indices from 1..poolSize, the same for a given user and day.
function Progression.PickDaily(poolSize: number, count: number, userId: number, day: number): { number }
	local seed = (math.abs(userId) * 7919 + day * 104729) % 2147483646 + 1
	local indices = {}
	for i = 1, poolSize do
		indices[i] = i
	end
	local picked = {}
	for i = 1, math.min(count, poolSize) do
		seed = nextSeed(seed)
		local j = i + seed % (poolSize - i + 1)
		indices[i], indices[j] = indices[j], indices[i]
		table.insert(picked, indices[i])
	end
	return picked
end

-- Weighted pick: `roll` in [0, 1). Returns the key whose share of the total weight the roll lands in.
-- `order` fixes the iteration order so results are deterministic for a given roll.
function Progression.WeightedPick(weights: { [string]: number }, order: { string }, roll: number): string?
	local total = 0
	for _, key in order do
		total += math.max(0, weights[key] or 0)
	end
	if total <= 0 then
		return nil
	end
	local target = roll * total
	local running = 0
	local last: string? = nil
	for _, key in order do
		local w = math.max(0, weights[key] or 0)
		if w > 0 then
			running += w
			last = key
			if target < running then
				return key
			end
		end
	end
	return last
end

-- Percent chance of each key, for showing odds (E5-3).
function Progression.OddsPercent(weights: { [string]: number }, order: { string }): { [string]: number }
	local total = 0
	for _, key in order do
		total += math.max(0, weights[key] or 0)
	end
	local percent = {}
	for _, key in order do
		percent[key] = if total > 0 then math.max(0, weights[key] or 0) / total * 100 else 0
	end
	return percent
end

return Progression
