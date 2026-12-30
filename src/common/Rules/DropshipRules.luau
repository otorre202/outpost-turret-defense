--!strict
-- The enemy dropship's visit: in from far out, down over a landing field, ramps out, a squad off, round the beachhead, away.
-- Pure: everything follows from seconds since it was called, so the server and every client draw the same flight.
-- Places are studs from the field's middle, on the ground, with +Z the way home from there (the field's own CFrame); the ship's own front
-- is -Z and its origin is its keel. No two come the same way (owner, 2026-12-24): a Flight says from where.
local DropshipRules = {}

DropshipRules.IN, DropshipRules.DOWN, DropshipRules.STAY, DropshipRules.OUT = 9, 3.5, 8, 12 -- seconds
DropshipRules.LANDED = DropshipRules.IN + DropshipRules.DOWN
DropshipRules.LEAVES = DropshipRules.LANDED + DropshipRules.STAY
DropshipRules.TOTAL = DropshipRules.LEAVES + DropshipRules.OUT
DropshipRules.HOVER = 1.6 -- it never touches the ground
DropshipRules.FLOOR = 1.7 -- the bay's floor, above the keel
DropshipRules.HINGE = Vector3.new(8.95, 1.65, 0) -- a ramp's, on its right; mirrored on its left
DropshipRules.OPEN, DropshipRules.SHUT = 26, -88 -- a ramp, degrees below level
DropshipRules.OPENS = DropshipRules.LANDED - 2.2 -- its ramps go down while it still comes down: you see who stands in there
DropshipRules.FIRST, DropshipRules.GAP = 0.6, 0.7 -- seconds after landing for the first two troopers, and between pairs
DropshipRules.FIRST_AT = 1 -- mission seconds: the first one is in the sky as you land
DropshipRules.FIRST_IN = 5 -- seconds of its way in it has behind it by then, so you don't stand and wait
DropshipRules.EARLY = 8 -- seconds after the last one, at least, when you are ahead of them
DropshipRules.CARRIES = 18 -- each one brings the troopers for this many seconds (RunRules.director: every). Nobody comes any other way
DropshipRules.CIRCLE_FROM, DropshipRules.CIRCLE_EVERY = 40, 75 -- mission seconds: the first that may stay to circle, and from one to the next

DropshipRules.CRASH, DropshipRules.CRUSH = 24, 400 -- how far a crash reaches, in studs, and what it does in the middle

local HIGH = 24 -- studs up when it stops over the field
local V = Vector3.new
local COME = { V(-620, 190, -60), V(-260, 165, -30), V(-70, HIGH + 32, -4), V(0, HIGH, 0) }
local GO = { V(0, DropshipRules.HOVER, 0), V(0, 62, 10), V(-120, 115, -120), V(-700, 235, -420) }

-- From threat CIRCLES on one of them, with its squad off, goes round the beachhead before it leaves, and fires from its two roof guns.
-- It leans in to do that, so close under it you are safe: a gun can't point below its own deck.
DropshipRules.CIRCLES = 2
DropshipRules.JOIN, DropshipRules.ROUND, DropshipRules.EXIT = 7, 26, 10 -- seconds: up to its circle, round it, and away
DropshipRules.HOLD = V(0, 0, -20) -- the middle of it, in the world
DropshipRules.WIDE, DropshipRules.UP, DropshipRules.LEAN = 105, 40, 26 -- studs out, studs up, degrees
export type Tour = { side: number, mid: Vector3 } -- side: 1 turning right, -1 left; mid: HOLD, seen from the field
-- from: 0 it comes in from its right, 90 from straight behind, degrees. mirror: all of it the other way round, from its left.
export type Flight = { from: number, mirror: boolean, tour: Tour? }
DropshipRules.WAYS = { 0, 35, 70 } -- the `from` there are; with their mirrors, six ways to every field

local FLAT = V(1, 0, 1)
local LAG = 1.6 -- seconds straight up before it moves off
local FAR = V(-640, 190, 0) -- from where it breaks off

local function smooth(a: number, b: number, x: number): number
	local u = math.clamp((x - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end
local function bend(p: { Vector3 }, s: number): Vector3
	local a, b, c = p[1]:Lerp(p[2], s), p[2]:Lerp(p[3], s), p[3]:Lerp(p[4], s)
	return a:Lerp(b, s):Lerp(b:Lerp(c, s), s)
end
-- Degrees: it comes in facing the field, stands facing the beachhead and leaves behind its right shoulder, always turning right.
local function heading(t: number, from: number): number
	return -90 - from - (90 - from) * smooth(0.45, 1.05, t / DropshipRules.IN) - 114 * smooth(0.12, 0.7, (t - DropshipRules.LEAVES) / DropshipRules.OUT)
end

-- How it visits this field. circles: it makes a round of the beachhead before it leaves; if not, it goes straight home.
function DropshipRules.flight(field: CFrame, from: number, mirror: boolean, circles: boolean): Flight
	local tour: Tour? = nil
	if circles then
		local mid = field:PointToObjectSpace(DropshipRules.HOLD) * (if mirror then V(-1, 0, 1) else FLAT)
		tour = { side = if mid.X > 0 then -1 else 1, mid = mid } -- the circle's near side
	end
	return { from = from, mirror = mirror, tour = tour }
end

-- What Dropships wrote on a ship's model: its field, its flight and when it was called. nil: not all there yet.
function DropshipRules.read(ship: Instance): (CFrame?, Flight, number)
	local field, born = ship:GetAttribute("Field"), ship:GetAttribute("Born")
	if typeof(field) ~= "CFrame" or typeof(born) ~= "number" then
		return nil, { from = 0, mirror = false }, 0
	end
	return field, DropshipRules.flight(field, (ship:GetAttribute("From") :: number?) or 0, ship:GetAttribute("Mirror") == true, ship:GetAttribute("Circles") == true), born
end

function DropshipRules.total(flight: Flight?): number
	local tour = flight and flight.tour
	return if tour then DropshipRules.LEAVES + DropshipRules.JOIN + DropshipRules.ROUND + DropshipRules.EXIT else DropshipRules.TOTAL
end

-- When it can fire: from, to.
function DropshipRules.circling(): (number, number)
	local from = DropshipRules.LEAVES + DropshipRules.JOIN
	return from, from + DropshipRules.ROUND
end

-- It joins the circle going south and breaks off going west, out to sea: a turn and a quarter to the right, or three quarters to the left.
local function sweep(tour: Tour): number
	return if tour.side == 1 then 2.5 * math.pi else 1.5 * math.pi
end
local function round(tour: Tour, u: number): Vector3
	local a = u * sweep(tour)
	return tour.mid + V(tour.side * DropshipRules.WIDE * math.cos(a), DropshipRules.UP, DropshipRules.WIDE * math.sin(a))
end
local function touring(t: number, tour: Tour): Vector3
	local a = t - DropshipRules.LEAVES
	local pace = DropshipRules.WIDE * sweep(tour) / DropshipRules.ROUND -- studs a second
	if a <= 0 then
		return V(0, DropshipRules.HOVER, 0)
	elseif a < DropshipRules.JOIN then
		local time = DropshipRules.JOIN - LAG
		local s = math.max(a - LAG, 0) / time
		local place = round(tour, 0) * (s * s * (3 - 2 * s)) + V(0, 0, pace * time) * (s * s * s - s * s)
		return V(place.X, DropshipRules.HOVER + (DropshipRules.UP - DropshipRules.HOVER) * smooth(0, 0.62, a / DropshipRules.JOIN), place.Z)
	end
	a -= DropshipRules.JOIN
	if a < DropshipRules.ROUND then
		return round(tour, a / DropshipRules.ROUND)
	end
	a -= DropshipRules.ROUND
	local s, on = a / DropshipRules.EXIT, V(-pace, 0, 0)
	local gone = (FAR - on * DropshipRules.EXIT) * s ^ 2.4
	return round(tour, 1) + on * a + V(gone.X, FAR.Y * s ^ 1.5, 0)
end
local function toured(t: number, tour: Tour): CFrame
	local join, go = (t - DropshipRules.LEAVES) / DropshipRules.JOIN, (t - DropshipRules.LEAVES - DropshipRules.JOIN - DropshipRules.ROUND) / DropshipRules.EXIT
	local way = (touring(t + 0.1, tour) - touring(t - 0.1, tour)) * FLAT / 0.2 + V(0, 0, 8 * (1 - smooth(0, 1, join))) -- slow, it still faces south
	local lean = -tour.side * DropshipRules.LEAN * smooth(0.4, 1, join) * (1 - smooth(0, 0.35, go))
	local nose = -6 * smooth(0.1, 0.35, join) * (1 - smooth(0.6, 1, join)) - 9 * smooth(0.05, 0.4, go)
	return CFrame.lookAlong(touring(t, tour), way) * CFrame.Angles(math.rad(nose), 0, math.rad(lean))
end

local function flown(t: number, from: number, tour: Tour?): CFrame
	if tour and t > DropshipRules.LEAVES then
		return toured(t, tour)
	end
	local come, go = t / DropshipRules.IN, (t - DropshipRules.LEAVES) / DropshipRules.OUT
	local place: Vector3
	if come < 1 then
		place = CFrame.Angles(0, -math.rad(from), 0) * bend(COME, 1 - (1 - come) ^ 1.8)
	elseif go > 0 then
		place = bend(GO, go ^ 1.6)
	else
		place = V(0, HIGH + (DropshipRules.HOVER - HIGH) * smooth(DropshipRules.IN, DropshipRules.LANDED, t), 0)
	end
	local turning = (heading(t + 0.2, from) - heading(t - 0.2, from)) / 0.4 -- degrees a second
	local nose = 13 * smooth(0.4, 0.75, come) * (1 - smooth(0.85, 1.15, come)) - 11 * smooth(0.02, 0.25, go) * (1 - smooth(0.5, 0.9, go))
	return CFrame.new(place) * CFrame.Angles(0, math.rad(heading(t, from)), 0) * CFrame.Angles(math.rad(nose), 0, math.rad(math.clamp(turning * 0.9, -24, 24)))
end

-- Where it is, t seconds into its visit.
function DropshipRules.at(t: number, flight: Flight?): CFrame
	t = math.clamp(t, 0, DropshipRules.total(flight))
	local cf = flown(t, if flight then flight.from else 0, flight and flight.tour)
	if flight and flight.mirror then
		local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
		return CFrame.new(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
	end
	return cf
end

-- A ramp's angle, degrees below level.
function DropshipRules.ramp(t: number): number
	local out = smooth(DropshipRules.OPENS, DropshipRules.OPENS + 1.6, t) * (1 - smooth(DropshipRules.LEAVES - 1.2, DropshipRules.LEAVES, t))
	return DropshipRules.SHUT + (DropshipRules.OPEN - DropshipRules.SHUT) * out
end

-- When trooper i steps off, and from which side: 1 right, -1 left.
function DropshipRules.leaves(i: number): (number, number)
	return DropshipRules.LANDED + DropshipRules.FIRST + DropshipRules.GAP * ((i - 1) // 2), if i % 2 == 1 then 1 else -1
end

-- Where trooper i stands in the bay, from the ship: by the door it leaves through, the first ones in front. squad: how many there are.
function DropshipRules.bunk(i: number, squad: number): Vector3
	local _, side = DropshipRules.leaves(i)
	local pair = (i - 1) // 2
	return V(side * (5.4 - (if squad > 8 then 2.1 else 3.4) * (pair // 2)), DropshipRules.FLOOR, if pair % 2 == 0 then -2.1 else 2.1)
end

-- What it takes, in RL-04 rounds: two, one of which may just miss; later three. A launcher upgraded all the way saves one of the three.
function DropshipRules.health(threat: number): number
	return if threat >= 5 then 2.8 else 1.8
end

-- ===== its roof guns. One at a time picks somebody, shows a red line, then walks a row of bolts over the place where they stood.
DropshipRules.GUNS = { V(0, 12.95, -9.3), V(0, 12.95, 9.3) } -- where they turn
DropshipRules.WARN = 1 -- seconds the line shows
DropshipRules.BURST, DropshipRules.BEAT = 8, 0.12 -- bolts, and seconds from one to the next
DropshipRules.REST = 3.6 -- seconds from one burst's warning to the next one's
DropshipRules.DAMAGE = 6 -- a bolt
DropshipRules.REACH = 240 -- studs a bolt flies
DropshipRules.DIP = math.rad(9) -- how far below its deck a gun can point
DropshipRules.SHORT, DropshipRules.LONG = -14, 5 -- studs: the row starts this side of you and ends that far past you
local MUZZLE = V(0, 1.5, -5.8)

-- How gun i must turn and tilt for a place, in radians, and whether it can: not into its own deck, and only over the ship's sides.
function DropshipRules.aim(ship: CFrame, i: number, at: Vector3): (number, number, boolean)
	local p = (ship * CFrame.new(DropshipRules.GUNS[i])):PointToObjectSpace(at) - V(0, MUZZLE.Y, 0)
	local away = math.sqrt(p.X * p.X + p.Z * p.Z)
	local tilt = math.atan2(p.Y, away)
	return math.atan2(-p.X, -p.Z), tilt, tilt >= -DropshipRules.DIP and math.abs(p.X) >= 0.4 * away
end

function DropshipRules.gun(ship: CFrame, i: number, yaw: number, tilt: number): CFrame
	return ship * CFrame.new(DropshipRules.GUNS[i]) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
end

function DropshipRules.muzzle(ship: CFrame, i: number, yaw: number, tilt: number): Vector3
	return DropshipRules.gun(ship, i, yaw, tilt) * MUZZLE
end

-- Where bolt k of a burst at `spot` goes: along the line from the ship to there.
function DropshipRules.row(ship: Vector3, spot: Vector3, k: number): Vector3
	local way = (spot - ship) * FLAT
	local u = (math.clamp(k, 1, DropshipRules.BURST) - 1) / (DropshipRules.BURST - 1)
	return spot + (if way.Magnitude > 0.1 then way.Unit else V(0, 0, 1)) * (DropshipRules.SHORT + (DropshipRules.LONG - DropshipRules.SHORT) * u)
end

-- Where its four engines hang.
DropshipRules.PODS = {}
for _, z in { 10.4, -10.5 } do
	table.insert(DropshipRules.PODS, CFrame.new(-10.9, 6.4, z))
	table.insert(DropshipRules.PODS, CFrame.Angles(0, math.pi, 0) * CFrame.new(-10.9, 6.4, -z))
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
function DropshipRules.speed(t: number, flight: Flight?): Vector3
	return (DropshipRules.at(t + 0.05, flight).Position - DropshipRules.at(t - 0.05, flight).Position) / 0.1
end

-- Seconds until it hits, from this high.
function DropshipRules.fall(high: number): number
	return 0.45 + math.sqrt(2 * math.max(high, 0) / GRAVITY)
end

-- Where it is `u` seconds after that hit, on its way down to `spot`, which it reaches after `fall` seconds.
-- Three ways down (owner, 2026-12-25). Low, it just rolls over. With room to fall it spins flat, or its tail sinks and hits first, in turn.
DropshipRules.LOW, DropshipRules.ROOM = 25, 45 -- studs up: under the first it rolls, over the second it can come down on its tail
DropshipRules.SLAM = 0.5 -- seconds from the tail's touch until its nose is down too
DropshipRules.LONG = 26 -- studs from its middle to its tail
local TILT = math.rad(48) -- how steep it stands on it

function DropshipRules.way(high: number, last: string?): string
	return if high < DropshipRules.LOW then "Roll" elseif high < DropshipRules.ROOM or last ~= "Spin" then "Spin" else "Tail"
end

-- When there is nothing left of it, seconds after it was hit.
function DropshipRules.ends(fall: number, way: any): number
	return if way == "Tail" then fall + DropshipRules.SLAM else fall
end

function DropshipRules.falling(t: number, u: number, fall: number, spot: Vector3, flight: Flight?, way: any): CFrame
	return DropshipRules.tumble(DropshipRules.at(t, flight), DropshipRules.speed(t, flight), u, fall, spot, way)
end

-- way: see DropshipRules.way; long: LONG, for something else than a dropship.
function DropshipRules.tumble(at: CFrame, speed: Vector3, u: number, fall: number, spot: Vector3, way: any, long: number?): CFrame
	local s = math.clamp(u / fall, 0, 1)
	local place = at.Position + speed * (s * fall) + (spot - at.Position - speed * fall) * s * s
	place = V(place.X, math.max(place.Y, spot.Y), place.Z)
	local slow = math.min(fall / 1.6, 1) -- the longer it falls, the further it turns
	if way == "Spin" then
		local round, wobble = math.rad(540) * slow * s ^ 1.5, math.min(s * 5, 1)
		return CFrame.new(place) * CFrame.Angles(0, round, 0) * at.Rotation * CFrame.Angles(math.rad(7 * math.sin(round * 1.3)) * wobble, 0, math.rad(9 * wobble))
	elseif way == "Tail" then
		local down = math.clamp((u - fall) / DropshipRules.SLAM, 0, 1)
		local tilt = TILT * s ^ 2.2 * (1 - down * down)
		return CFrame.new(place + V(0, math.sin(tilt) * (long or DropshipRules.LONG), 0)) * at.Rotation * CFrame.Angles(tilt, math.rad(14 * s), 0)
	end
	local far = slow * s * s
	return CFrame.new(place) * at.Rotation * CFrame.Angles(math.rad(-24 * far), math.rad(50 * far), math.rad(-78 * far))
end

-- How many it brings. every: seconds a trooper (the director's). room: how many more there may be.
-- You have (nearly) cleared the ground: the next one doesn't wait its turn. It is 14 seconds from its call to its first trooper.
-- From threat 2 those still in the air count too, so you get to breathe.
function DropshipRules.early(since: number, alive: number, aboard: number, threat: number): boolean
	return since >= DropshipRules.EARLY and alive + (if threat > 1 then aboard else 0) <= 1
end

function DropshipRules.squad(every: number, room: number): number
	return math.min(math.clamp(math.round(DropshipRules.CARRIES / every), 3, 12), math.max(room, 0))
end

return DropshipRules
