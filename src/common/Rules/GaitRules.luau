--!strict
-- How a trooper puts its feet down (owner, 2026-12-28: they slid). A foot that is down stays where it is in the world; one that is up
-- goes to where its hip will be. Pure: distances for a body of the usual size. Outpost/Legs does the joints.
local GaitRules = {}

GaitRules.STANCE = 1.7 -- studs the hip travels over a planted foot
GaitRules.STILL = 0.8 -- studs a second: slower than this it stands
GaitRules.STEP = 0.26 -- seconds for one step on the spot
GaitRules.STRAY = 0.45 -- studs a foot may be from its place while it stands
GaitRules.HIGH = 0.5 -- studs a foot comes up

-- How far one left and one right step carry it, and the share of that a foot is down. The faster, the longer in the air.
function GaitRules.cycle(speed: number): (number, number)
	local down = math.clamp(0.62 - 0.026 * speed, 0.3, 0.55)
	return GaitRules.STANCE / down, down
end

-- phase: 0 to 1 through the cycle; the right foot is half of it behind. Is it down, and how far through that part?
function GaitRules.foot(phase: number, right: boolean, down: number): (boolean, number)
	local p = (phase + (if right then 0.5 else 0)) % 1
	if p < down then
		return true, p / down
	end
	return false, (p - down) / (1 - down)
end

-- How far ahead of its hip a foot in the air has to come down, u through its swing: the way the hip still goes, and half a stance.
function GaitRules.ahead(u: number, long: number, down: number): number
	return (1 - u) * (1 - down) * long + GaitRules.STANCE / 2
end

function GaitRules.lift(u: number, high: number): number
	return high * math.sin(math.pi * math.clamp(u, 0, 1) ^ 0.8)
end

-- Two bones, a and b long, over a distance: how far along the line the knee is, how far off it, and the distance it can do.
function GaitRules.knee(a: number, b: number, far: number): (number, number, number)
	local d = math.clamp(far, math.abs(a - b) + 0.02, (a + b) * 0.995)
	local along = (a * a + d * d - b * b) / (2 * d)
	return along, math.sqrt(math.max(0, a * a - along * along)), d
end

-- How far it gives at the hips after a step comes down, and how fast. Worked out from where the spring ends up, not from where it was:
-- that way it can't build up when frames are slow (below 16 a second it threw the body off the map, 2026-12-29).
function GaitRules.dip(dip: number, speed: number, dt: number): (number, number)
	speed = (speed - 260 * dip * dt) / (1 + 24 * dt + 260 * dt * dt)
	return dip + speed * dt, speed
end

return table.freeze(GaitRules)
