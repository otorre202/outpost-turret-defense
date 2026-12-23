--!strict
-- The loader on the Long Watch: an endless round between the storeroom and the pile by its door. He brings a box out, sets it on
-- the pile, takes the box that was there before, carries it in, and comes back with another. Pure: seconds in, everything out.
-- Places are studs in the ship's own space; the pile's two spots are the tops of the crates in DropBayLayout.
local Cine = require(script.Parent.Cine)
local V = Vector3.new

local Loader = {}
Loader.KINDS = 3
Loader.SPOTS = { V(-24.75, 1.95, 20.5), V(-24.45, 1.95, 25.2) }
Loader.LOADED, Loader.EMPTY = 4.5, 5.6 -- studs a second
Loader.DOWN, Loader.UP, Loader.DWELL = 2.5, 2.4, 3.4 -- seconds: set a box down, pick one up, out of sight
local REACH = 2.05 -- he stands this far from the middle of a box he sets down
local RAMP = 0.5 -- seconds to get going, and to stop
local INSIDE = V(-33.8, 0, 8)
local IN, OUT = math.pi / 2, -math.pi / 2 -- facing -X (the pile and the storeroom are both that way), facing +X

local function stand(spot: number): Vector3
	return (Loader.SPOTS[spot] + V(REACH, 0, 0)) * V(1, 0, 1)
end

-- ===== walks =====
type Walk = { points: { Vector3 }, far: { number }, length: number, seconds: number, speed: number, from: number, to: number }
local function walk(keys: { Vector3 }, speed: number, from: number, to: number): Walk
	local points, far = { keys[1] }, { 0 }
	for i = 1, #keys - 1 do
		local p0, p1, p2, p3 = keys[i - 1] or keys[i], keys[i], keys[i + 1], keys[i + 2] or keys[i + 1]
		for k = 1, 12 do
			local u = k / 12
			local at = 0.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u ^ 2 + (3 * p1 - p0 - 3 * p2 + p3) * u ^ 3)
			table.insert(far, far[#far] + (at - points[#points]).Magnitude)
			table.insert(points, at)
		end
	end
	return { points = points, far = far, length = far[#far], seconds = far[#far] / speed + RAMP, speed = speed, from = from, to = to }
end

local function along(w: Walk, s: number): Vector3
	for i = 2, #w.far do
		if s <= w.far[i] then
			return w.points[i - 1]:Lerp(w.points[i], (s - w.far[i - 1]) / (w.far[i] - w.far[i - 1]))
		end
	end
	return w.points[#w.points]
end

local function turned(a: number, b: number, u: number): number
	return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * u
end

-- place, yaw, studs walked, pace 0 to 1
local function walking(w: Walk, r: number): (Vector3, number, number, number)
	local last = w.seconds - r
	local s = if r < RAMP then w.speed * r * r / (2 * RAMP) elseif last < RAMP then w.length - w.speed * last * last / (2 * RAMP) else w.speed * (r - RAMP / 2)
	local ahead = along(w, math.min(w.length, s + 0.5)) - along(w, math.max(0, s - 0.5))
	local yaw = math.atan2(-ahead.X, -ahead.Z)
	yaw = turned(w.from, yaw, Cine.smooth(0, 1.1, r)) -- he turns as he sets off, and squares up as he arrives
	yaw = turned(yaw, w.to, Cine.smooth(w.seconds - 0.9, w.seconds, r))
	return along(w, s), yaw, s, math.clamp(math.min(r, last) / RAMP, 0, 1)
end

local function routes(first: number): { Walk }
	local a, b = stand(first), stand(3 - first)
	local side = math.sign(b.Z - a.Z)
	return {
		walk({ INSIDE, V(-28.5, 0, 8), V(-23.6, 0, 8.6), V(-20.6, 0, 12), V(-20.4, 0, a.Z - 4), V(-21.2, 0, a.Z - 1.2), a }, Loader.LOADED, OUT, IN),
		walk({ a, a + V(1.1, 0, side * 1.2), b + V(1.1, 0, -side * 1.2), b }, Loader.EMPTY * 0.7, IN, IN),
		walk({ b, b + V(1.6, 0, -1.2), V(-20.4, 0, b.Z - 4), V(-20.6, 0, 12), V(-23.6, 0, 8.6), V(-28.5, 0, 8), INSIDE }, Loader.LOADED, IN, IN),
	}
end
-- Both orders share one length of round, so the clock stays simple: the shorter one waits a little longer inside.
local ROUTES = { routes(1), routes(2) }
local function busy(r: { Walk }): number
	return r[1].seconds + Loader.DOWN + r[2].seconds + Loader.UP + r[3].seconds
end
Loader.ROUND = math.max(busy(ROUTES[1]), busy(ROUTES[2])) + Loader.DWELL

-- held: 0 the box stands on its spot, 1 it is in his arms. grip: 1 his hands are on it. bend: how far he leans over it.
-- pile: the kind of box on each spot. inHand: the kind he moves, carried or being handled; `spot` is where it stands or will.
export type State = {
	place: Vector3, yaw: number, along: number, pace: number, load: number, bend: number, grip: number, held: number, door: number,
	inHand: number?, spot: number, pile: { [number]: number },
}

function Loader.at(t: number): State
	local n = math.floor(t / Loader.ROUND)
	local r = t - n * Loader.ROUND
	local first = n % 2 + 1
	local other = 3 - first
	local w = ROUTES[first]
	local mine, before = n % Loader.KINDS + 1, (n - 1) % Loader.KINDS + 1 -- this round's box, and the last one's, still on the pile
	local s: State = { place = INSIDE, yaw = OUT, along = 0, pace = 0, load = 1, bend = 0, grip = 1, held = 1, door = 0, inHand = mine, spot = first, pile = { [other] = before } }

	if r < w[1].seconds then -- out with a box
		s.place, s.yaw, s.along, s.pace = walking(w[1], r)
		s.door = 1 - Cine.smooth(-25, -22.6, s.place.X)
		return s
	end
	r -= w[1].seconds
	s.place, s.yaw = stand(first), IN
	if r < Loader.DOWN then
		local low = Cine.smooth(0, 1.05, r)
		s.held, s.grip = 1 - low, 1 - Cine.smooth(1.2, 1.75, r)
		s.bend = low * (1 - Cine.smooth(1.45, 2.4, r))
		s.load = s.grip
		return s
	end
	r -= Loader.DOWN
	s.pile = { [first] = mine, [other] = before }
	s.inHand, s.load, s.grip, s.held = nil, 0, 0, 0
	if r < w[2].seconds then -- over to the other one, hands free
		s.place, s.yaw, s.along, s.pace = walking(w[2], r)
		return s
	end
	r -= w[2].seconds
	s.place = stand(other)
	s.pile, s.inHand, s.spot = { [first] = mine }, before, other
	if r < Loader.UP then
		s.bend = Cine.smooth(0, 0.95, r) * (1 - Cine.smooth(1.25, 2.3, r))
		s.grip = Cine.smooth(0.35, 1.05, r)
		s.load, s.held = s.grip, Cine.smooth(1.2, 2.3, r)
		return s
	end
	r -= Loader.UP
	s.load, s.grip, s.held = 1, 1, 1
	if r < w[3].seconds then -- and in with it
		s.place, s.yaw, s.along, s.pace = walking(w[3], r)
		s.door = 1 - Cine.smooth(-25, -22.6, s.place.X)
		return s
	end
	r -= w[3].seconds
	-- in the storeroom: the door shuts, the boxes change, the door opens
	local rest = Loader.ROUND - busy(w)
	s.place = INSIDE
	s.door = math.max(1 - Cine.smooth(0.1, 0.8, r), Cine.smooth(rest - 0.75, rest - 0.05, r))
	s.yaw = turned(IN, OUT, Cine.smooth(1, rest - 0.9, r))
	if r > rest / 2 then
		s.inHand = (n + 1) % Loader.KINDS + 1
	end
	return s
end

-- ===== hands: the suit's own joints (StarterCharacter, studs) =====
local UPPER, LOWER = 0.849, 0.854 -- shoulder to elbow, elbow to the middle of the hand
local function shoulder(side: number, waist: Vector3): CFrame
	return CFrame.new(0, -0.826, 0) * CFrame.Angles(math.rad(waist.X), math.rad(waist.Y), math.rad(waist.Z)) * CFrame.new(side * 1.407, 1.559, 0)
end

-- Shoulder and elbow, in joint degrees, that put the hand on `want` (from his root). side: -1 left, 1 right.
function Loader.arm(side: number, waist: Vector3, want: Vector3): (Vector3, Vector3)
	local to = shoulder(side, waist):PointToObjectSpace(want)
	local far = math.clamp(to.Magnitude, 0.6, UPPER + LOWER - 0.005)
	local elbow = math.acos(math.clamp((far * far - UPPER * UPPER - LOWER * LOWER) / (2 * UPPER * LOWER), -1, 1))
	local down, out = UPPER + LOWER * math.cos(elbow), LOWER * math.sin(elbow)
	local roll = math.asin(math.clamp(to.X / down, -0.7, 0.7))
	local pitch = math.atan2(to.Z, to.Y) - math.atan2(-out, -down * math.cos(roll))
	return V(math.deg((pitch + math.pi) % (2 * math.pi) - math.pi), 0, math.deg(roll)), V(math.deg(elbow), 0, 0)
end

function Loader.hand(side: number, waist: Vector3, arm: Vector3, elbow: Vector3): Vector3
	return (shoulder(side, waist) * CFrame.Angles(math.rad(arm.X), 0, math.rad(arm.Z)) * CFrame.new(0, -UPPER, 0) * CFrame.Angles(math.rad(elbow.X), 0, 0) * CFrame.new(0, -LOWER, 0)).Position
end

return table.freeze(Loader)
