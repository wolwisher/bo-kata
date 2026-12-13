--!strict
-- Pure pech (string fight) rules, E2-2. No Roblox services, so they can be unit-tested.
-- The winner comes from string stats (Sharpness, Health) plus pull/release timing:
--   * Pulling (khech) deals PullDamage/s × grip. Grip drains while you pull.
--   * Letting out (dheel) deals LetOutDamage/s and recovers grip.
-- So short, well-timed pulls beat holding the button down.

local PechRules = {}

export type Fighter = {
	health: number,
	maxHealth: number,
	grip: number, -- 0..1
	sharpness: number,
	pulling: boolean,
}

export type Rules = {
	PullDamage: number,
	LetOutDamage: number,
	GripDrainPerSecond: number,
	GripRecoverPerSecond: number,
	MaxDuration: number,
}

export type Outcome = "A" | "B" | "None"

function PechRules.NewFighter(stringHealth: number, sharpness: number): Fighter
	return { health = stringHealth, maxHealth = stringHealth, grip = 1, sharpness = sharpness, pulling = false }
end

local function damagePerSecond(f: Fighter, rules: Rules): number
	local base = if f.pulling then rules.PullDamage * f.grip else rules.LetOutDamage
	return base * f.sharpness
end

local function updateGrip(f: Fighter, dt: number, rules: Rules)
	if f.pulling then
		f.grip = math.max(0, f.grip - rules.GripDrainPerSecond * dt)
	else
		f.grip = math.min(1, f.grip + rules.GripRecoverPerSecond * dt)
	end
end

-- Advance the fight by dt seconds. Both fighters act at the same time.
function PechRules.Step(a: Fighter, b: Fighter, dt: number, rules: Rules)
	local toB = damagePerSecond(a, rules) * dt
	local toA = damagePerSecond(b, rules) * dt
	updateGrip(a, dt, rules)
	updateGrip(b, dt, rules)
	a.health = math.max(0, a.health - toA)
	b.health = math.max(0, b.health - toB)
end

-- nil while the fight goes on; otherwise who won ("A", "B") or "None" for a draw.
function PechRules.Outcome(a: Fighter, b: Fighter, elapsed: number, rules: Rules): Outcome?
	local fa = a.health / a.maxHealth
	local fb = b.health / b.maxHealth
	if fa > 0 and fb > 0 and elapsed < rules.MaxDuration then
		return nil
	end
	if fa < fb then
		return "B"
	elseif fb < fa then
		return "A"
	end
	return "None"
end

return PechRules
