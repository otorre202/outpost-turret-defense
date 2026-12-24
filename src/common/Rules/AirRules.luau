--!strict
-- The Guardian, our gunship: you call it, and it does the rest (owner, 2026-12-24: it comes in and attacks the enemy by itself).
-- In from the sea behind you, then it hangs over the landing zone, drifting from side to side with its nose on whoever it is shooting at.
-- Its place follows from seconds since it was called, so the server and every client agree; only the way it faces has to be worked out.
-- Pure. Yaw and nose in radians. All numbers are first guesses.
local AirRules = {}
local V = Vector3.new

AirRules.IN, AirRules.STAY, AirRules.OUT = 6, 33, 7 -- seconds
AirRules.LEAVES = AirRules.IN + AirRules.STAY
AirRules.TOTAL = AirRules.LEAVES + AirRules.OUT
AirRules.WAIT = 150 -- mission seconds after it has gone before you can call it again
AirRules.LOST = 60 -- and this many more when it was shot down

AirRules.HOLD = V(0, 0, -58) -- the middle of its arc: it passes over your head and fights where you can see it
AirRules.UP, AirRules.WIDE = 34, 58 -- studs over the ground, and out from the middle
AirRules.APART = 14 -- studs higher, for a partner's
local SWING, ROUND = math.rad(65), 22 -- how far to each side, and seconds there and back
local FROM, GONE = V(-70, 215, 620), V(-240, 230, 640) -- out at sea, south-west
local AHEAD = V(0, 0, -140) -- where it looks when there is nobody

AirRules.RANGE = 150 -- studs its guns reach
AirRules.TURN = math.rad(85) -- a second
AirRules.AIMED = math.rad(7)
AirRules.EVERY = 0.09 -- seconds between bolts, from one gun and then the other
AirRules.DAMAGE = 7
AirRules.HEALTH = 500
AirRules.SIZE = 7 -- studs from its middle: a bolt that comes nearer hits it
AirRules.CRUSH, AirRules.CRASH = 200, 16 -- what its crash does to troopers in the middle, and how far it reaches
AirRules.SWITCH = 0.35 -- seconds before it opens fire on the next one
AirRules.BOLT = 420 -- studs a second
AirRules.MISSILES, AirRules.REST = 4, 2.6 -- only for tanks and dropships, and seconds between two
AirRules.FAR = 210 -- studs they reach

-- Turret Workshop upgrades, like the turret's (TurretRules.SHOP).
AirRules.UPGRADES = table.freeze({
	Damage = table.freeze({ base = AirRules.DAMAGE, step = 1 }), -- a bolt; its missiles stay as they are
	Health = table.freeze({ base = AirRules.HEALTH, step = 100 }),
	Recall = table.freeze({ base = AirRules.WAIT, step = -15 }),
})

-- Whether the missiles on their way will do. health and each: in the same unit.
function AirRules.spare(health: number, coming: number, each: number): boolean
	return health > 0 and coming * each >= health
end

-- From the export (Guardian_v01), studs from its keel; its front is -Z.
AirRules.GUN = V(2.3, 0.9, -20.4) -- the mouth of the right one
AirRules.RAILS = { V(10.18, 3.9, 0), V(-10.18, 3.9, 0), V(11.02, 3.9, 0), V(-11.02, 3.9, 0) } -- the missiles, in the order they leave

local function smooth(a: number, b: number, x: number): number
	local u = math.clamp((x - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- side: 1, or -1 for a second one, which goes the other way and higher.
local function station(s: number, side: number): Vector3
	local a = side * SWING * math.sin(2 * math.pi * s / ROUND)
	return AirRules.HOLD + V(AirRules.WIDE * math.sin(a), AirRules.UP + (if side < 0 then AirRules.APART else 0), AirRules.WIDE * math.cos(a))
end

function AirRules.at(t: number, side: number): Vector3
	t = math.clamp(t, 0, AirRules.TOTAL)
	if t < AirRules.IN then
		local s, T = t / AirRules.IN, AirRules.IN
		local a, b = FROM + V(side * 40 - 40, 0, 0), station(0, side)
		local v0, v1 = (b - a) / T * 1.5, (station(0.05, side) - station(-0.05, side)) / 0.1
		local s2, s3 = s * s, s * s * s
		return a * (2 * s3 - 3 * s2 + 1) + v0 * T * (s3 - 2 * s2 + s) + b * (3 * s2 - 2 * s3) + v1 * T * (s3 - s2)
	end
	local s = t - AirRules.IN
	if s <= AirRules.STAY then
		return station(s, side)
	end
	local from, v = station(AirRules.STAY, side), (station(AirRules.STAY + 0.05, side) - station(AirRules.STAY - 0.05, side)) / 0.1
	s -= AirRules.STAY
	return from + v * s + (GONE - from - v * AirRules.OUT) * (s / AirRules.OUT) ^ 2.2
end

function AirRules.speed(t: number, side: number): Vector3
	return (AirRules.at(t + 0.05, side) - AirRules.at(t - 0.05, side)) / 0.1
end

-- 0: it flies. 1: it hangs on its engines, and can shoot.
function AirRules.hover(t: number): number
	return smooth(AirRules.IN * 0.72, AirRules.IN, t) * (1 - smooth(AirRules.LEAVES, AirRules.LEAVES + 1.2, t))
end

-- The yaw it wants: its way when it flies, its prey when it hangs there.
function AirRules.facing(t: number, side: number, prey: Vector3?): number
	local way = if AirRules.hover(t) > 0.5 then (prey or AHEAD) - AirRules.at(t, side) else AirRules.speed(t, side)
	return math.atan2(-way.X, -way.Z)
end

function AirRules.turn(yaw: number, want: number, dt: number): number
	return yaw + math.clamp(AirRules.off(yaw, want), -AirRules.TURN * dt, AirRules.TURN * dt)
end
function AirRules.off(yaw: number, want: number): number
	return (want - yaw + math.pi) % (2 * math.pi) - math.pi
end

-- How it stands in the air: it leans the way it drifts, and puts its nose down to go and up to stop.
function AirRules.pose(t: number, side: number, yaw: number): CFrame
	local turned = CFrame.Angles(0, yaw, 0)
	local hover = AirRules.hover(t)
	local drift = turned:VectorToObjectSpace(AirRules.speed(t, side))
	local push = turned:VectorToObjectSpace(AirRules.speed(t + 0.3, side) - AirRules.speed(t - 0.3, side)) / 0.6
	local nose = math.clamp(push.Z * 0.0045, -0.24, 0.24) - 0.12 * hover
	local lean = math.clamp(-drift.X * 0.011, -0.3, 0.3) * hover
	return CFrame.new(AirRules.at(t, side)) * turned * CFrame.Angles(nose, 0, lean)
end

-- Whom it goes for: the one nearest to any of ours, of those it can reach. list: how far each is from the craft, and from us.
function AirRules.pick(list: { { away: number, near: number } }): number?
	local best, least = nil, math.huge
	for i, it in list do
		if it.away <= AirRules.RANGE and it.near < least then
			best, least = i, it.near
		end
	end
	return best
end

return table.freeze(AirRules)
