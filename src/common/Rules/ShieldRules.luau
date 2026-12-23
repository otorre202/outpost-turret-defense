--!strict
-- The FF-04 Breakwater (spec v1 section 8, Force Field): a dome that enemy bolts can't enter. Every bolt drains it, enemies who walk in
-- burn, and one lasts the whole run. Its health is the dome's: at nothing the dome is gone and the generator falls apart.
-- Pure. The dome is a ball around the generator's foot. The numbers are first guesses.
local ShieldRules = {}

ShieldRules.RADIUS = 22 -- studs
ShieldRules.HEALTH = 700
ShieldRules.BURN = 5 -- a second, to each enemy inside: it wears them down, the shooting is still yours
ShieldRules.EVERY = 0.5 -- seconds between two burns
ShieldRules.LOW = 0.35 -- the share of its health where it flickers and you are warned

function ShieldRules.inside(at: Vector3, middle: Vector3): boolean
	return (at - middle).Magnitude <= ShieldRules.RADIUS
end

-- Where something flying from a to b goes into the dome. nil: it doesn't, or it was inside already.
function ShieldRules.enters(a: Vector3, b: Vector3, middle: Vector3): Vector3?
	local way, from = b - a, a - middle
	local aa, half, c = way:Dot(way), from:Dot(way), from:Dot(from) - ShieldRules.RADIUS ^ 2
	local under = half * half - aa * c
	if c <= 0 or half >= 0 or under < 0 then
		return nil
	end
	local u = (-half - math.sqrt(under)) / aa
	return if u <= 1 then a + way * u else nil
end

return table.freeze(ShieldRules)
