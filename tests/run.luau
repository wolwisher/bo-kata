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

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then error("tests failed") end
