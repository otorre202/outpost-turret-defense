--!strict
-- The enemy dropship's visit: in from the sea, down over a lane's landing field, ramps out, a squad off, up and away.
-- Pure: everything follows from seconds since it was called, so the server and every client draw the same flight.
-- Places are studs from the field's middle, on the ground; the ship's own front is -Z and its origin is its keel.
local DropshipRules = {}

DropshipRules.IN, DropshipRules.DOWN, DropshipRules.STAY, DropshipRules.OUT = 9, 3.5, 8, 12 -- seconds
DropshipRules.LANDED = DropshipRules.IN + DropshipRules.DOWN
DropshipRules.LEAVES = DropshipRules.LANDED + DropshipRules.STAY
DropshipRules.TOTAL = DropshipRules.LEAVES + DropshipRules.OUT
DropshipRules.HOVER = 1.6 -- it never touches the ground
DropshipRules.FLOOR = 1.7 -- the bay's floor, above the keel
DropshipRules.HINGE = Vector3.new(8.95, 1.65, 0) -- a ramp's, on its right; mirrored on its left
DropshipRules.OPEN, DropshipRules.SHUT = 26, -88 -- a ramp, degrees below level
DropshipRules.FIRST, DropshipRules.GAP = 1.4, 0.8 -- seconds after landing for the first two troopers, and between pairs
DropshipRules.FIRST_AT, DropshipRules.EVERY = 40, 75 -- mission seconds: the first ship, and from one to the next

DropshipRules.CRASH, DropshipRules.CRUSH = 24, 400 -- how far a crash reaches, in studs, and what it does in the middle

local HIGH = 24 -- studs up when it stops over the field
local V = Vector3.new
local COME = { V(-620, 190, -60), V(-260, 145, -30), V(-70, HIGH + 6, -4), V(0, HIGH, 0) }
local GO = { V(0, DropshipRules.HOVER, 0), V(0, 62, 10), V(-120, 115, -120), V(-700, 235, -420) }

local function smooth(a: number, b: number, x: number): number
	local u = math.clamp((x - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end
local function bend(p: { Vector3 }, s: number): Vector3
	local a, b, c = p[1]:Lerp(p[2], s), p[2]:Lerp(p[3], s), p[3]:Lerp(p[4], s)
	return a:Lerp(b, s):Lerp(b:Lerp(c, s), s)
end
-- Degrees: it comes in facing east, stands facing the beachhead (south) and leaves to the north-west, always turning right.
local function heading(t: number): number
	return -90 - 90 * smooth(0.45, 1.05, t / DropshipRules.IN) - 114 * smooth(0.12, 0.7, (t - DropshipRules.LEAVES) / DropshipRules.OUT)
end

function DropshipRules.at(t: number): CFrame
	t = math.clamp(t, 0, DropshipRules.TOTAL)
	local come, go = t / DropshipRules.IN, (t - DropshipRules.LEAVES) / DropshipRules.OUT
	local place: Vector3
	if come < 1 then
		place = bend(COME, 1 - (1 - come) ^ 1.8)
	elseif go > 0 then
		place = bend(GO, go ^ 1.6)
	else
		place = V(0, HIGH + (DropshipRules.HOVER - HIGH) * smooth(DropshipRules.IN, DropshipRules.LANDED, t), 0)
	end
	local turning = (heading(t + 0.2) - heading(t - 0.2)) / 0.4 -- degrees a second
	local nose = 13 * smooth(0.4, 0.75, come) * (1 - smooth(0.85, 1.15, come)) - 11 * smooth(0.02, 0.25, go) * (1 - smooth(0.5, 0.9, go))
	return CFrame.new(place) * CFrame.Angles(0, math.rad(heading(t)), 0) * CFrame.Angles(math.rad(nose), 0, math.rad(math.clamp(turning * 0.9, -24, 24)))
end

-- A ramp's angle, degrees below level.
function DropshipRules.ramp(t: number): number
	local out = smooth(DropshipRules.LANDED - 1.2, DropshipRules.LANDED + 0.4, t) * (1 - smooth(DropshipRules.LEAVES - 1.2, DropshipRules.LEAVES, t))
	return DropshipRules.SHUT + (DropshipRules.OPEN - DropshipRules.SHUT) * out
end

-- When trooper i steps off, and from which side: 1 right, -1 left.
function DropshipRules.leaves(i: number): (number, number)
	return DropshipRules.LANDED + DropshipRules.FIRST + DropshipRules.GAP * ((i - 1) // 2), if i % 2 == 1 then 1 else -1
end

-- What it takes, in RL-04 rounds: two, one of which may just miss; later three. Upgrades don't count, or one round would do.
function DropshipRules.health(threat: number): number
	return if threat >= 5 then 2.8 else 1.8
end

-- ===== hitting it. Its hull is one box.
local HULL_AT, HULL = V(0, 6.5, 0.3), V(11.5, 7, 28) -- its middle and half its size
DropshipRules.HULL_AT = HULL_AT
-- How far along from -> to something meets the hull, 0 to 1.
function DropshipRules.struck(ship: CFrame, from: Vector3, to: Vector3): number?
	local a = ship:PointToObjectSpace(from) - HULL_AT
	local way = ship:VectorToObjectSpace(to - from)
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local p, d, half = (a :: any)[axis], (way :: any)[axis], (HULL :: any)[axis]
		if math.abs(d) < 1e-9 then
			if math.abs(p) > half then
				return nil
			end
		else
			local s, e = (-half - p) / d, (half - p) / d
			enter, leave = math.max(enter, math.min(s, e)), math.min(leave, math.max(s, e))
		end
	end
	return if enter <= leave then enter else nil
end

-- Studs from a place to the hull.
function DropshipRules.away(ship: CFrame, at: Vector3): number
	local p = ship:PointToObjectSpace(at) - HULL_AT
	return (p - p:Max(-HULL):Min(HULL)).Magnitude
end

-- ===== shot down, `t` seconds into its visit
local GRAVITY = 50

-- How it moved then, studs a second.
function DropshipRules.speed(t: number): Vector3
	return (DropshipRules.at(t + 0.05).Position - DropshipRules.at(t - 0.05).Position) / 0.1
end

-- Seconds until it hits, from this high.
function DropshipRules.fall(high: number): number
	return 0.45 + math.sqrt(2 * math.max(high, 0) / GRAVITY)
end

-- Where it is `u` seconds after that hit, on its way down to `spot`, which it reaches after `fall` seconds.
function DropshipRules.falling(t: number, u: number, fall: number, spot: Vector3): CFrame
	local at, speed = DropshipRules.at(t), DropshipRules.speed(t)
	local s = math.clamp(u / fall, 0, 1)
	local place = at.Position + speed * (s * fall) + (spot - at.Position - speed * fall) * s * s
	place = V(place.X, math.max(place.Y, spot.Y), place.Z)
	local far = math.min(fall / 1.6, 1) * s * s -- the longer it falls, the further it rolls over
	return CFrame.new(place) * at.Rotation * CFrame.Angles(math.rad(-24 * far), math.rad(50 * far), math.rad(-78 * far))
end

function DropshipRules.squad(threat: number): number
	return math.clamp(3 + threat // 2, 3, 8)
end

return DropshipRules
