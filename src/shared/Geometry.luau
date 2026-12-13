--!strict
-- Pure geometry helpers (no Roblox services), so they can be unit-tested outside Studio.

local Geometry = {}

-- Closest points between segment p1→q1 and segment p2→q2.
-- Returns distance, the closest point on each segment, and the 0..1 parameter along each.
-- (Real-Time Collision Detection, Ericson, 5.1.9.)
function Geometry.ClosestPointsSegments(
	p1: Vector3,
	q1: Vector3,
	p2: Vector3,
	q2: Vector3
): (number, Vector3, Vector3, number, number)
	local EPS = 1e-9
	local d1 = q1 - p1
	local d2 = q2 - p2
	local r = p1 - p2
	local a = d1:Dot(d1)
	local e = d2:Dot(d2)
	local f = d2:Dot(r)
	local s, t

	if a <= EPS and e <= EPS then
		s, t = 0, 0
	elseif a <= EPS then
		s = 0
		t = math.clamp(f / e, 0, 1)
	else
		local c = d1:Dot(r)
		if e <= EPS then
			t = 0
			s = math.clamp(-c / a, 0, 1)
		else
			local b = d1:Dot(d2)
			local denom = a * e - b * b
			if denom > EPS then
				s = math.clamp((b * f - c * e) / denom, 0, 1)
			else
				s = 0 -- parallel: any s works, pick 0
			end
			t = (b * s + f) / e
			if t < 0 then
				t = 0
				s = math.clamp(-c / a, 0, 1)
			elseif t > 1 then
				t = 1
				s = math.clamp((b - c) / a, 0, 1)
			end
		end
	end

	local c1 = p1 + d1 * s
	local c2 = p2 + d2 * t
	return (c1 - c2).Magnitude, c1, c2, s, t
end

return Geometry
