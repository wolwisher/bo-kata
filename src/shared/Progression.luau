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

return Progression
