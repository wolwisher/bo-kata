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
