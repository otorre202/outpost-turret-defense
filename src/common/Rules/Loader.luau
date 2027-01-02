--!strict
-- The loader on the Long Watch: an endless round between the armory and the pile by its door. He brings a box out, sets it on
-- the pile, takes the box that was there before, carries it in, sets it down there and comes back with the third. Pure: seconds in,
-- everything out. Places are studs in the ship's own space: spots 1 and 2 are the tops of the crates on the deck, 3 and 4 share the one
-- in the armory (tests/Tools/LongWatchBuild).
local Cine = require(script.Parent.Cine)
local V = Vector3.new

local Loader = {}
Loader.KINDS = 3
Loader.SPOTS = { V(-26.6, 1.95, 24.6), V(-26.6, 1.95, 29.4), V(-57, 1.95, 14.65), V(-57, 1.95, 16.55) }
Loader.LOADED, Loader.EMPTY = 4.5, 5.6 -- studs a second
Loader.DOWN, Loader.UP, Loader.REST = 2.5, 2.4, 1.2 -- seconds: set a box down, pick one up, catch his breath
local REACH = 2.05 -- he stands this far from the middle of a box he sets down
local RAMP = 0.5 -- seconds to get going, and to stop
local IN = math.pi / 2 -- facing -X: every box he handles stands that way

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

-- Out by the door, over to the other box, in with it, and over to the last one. first: the spot of the pile he fills this round.
local function routes(first: number): { Walk }
	local a, b, c, d = stand(first), stand(3 - first), stand(first + 2), stand(5 - first)
	local side, turn = math.sign(b.Z - a.Z), math.sign(d.Z - c.Z)
	return {
		walk({ c, c + V(1.6, 0, -0.9), V(-48, 0, 11.2), V(-38, 0, 8.8), V(-29.5, 0, 8), V(-22.5, 0, 9.4), V(-18.4, 0, 13.6), V(-18.2, 0, 19), V(-21.4, 0, a.Z - 1), a }, Loader.LOADED, IN, IN),
		walk({ a, a + V(1.1, 0, side * 1.2), b + V(1.1, 0, -side * 1.2), b }, Loader.EMPTY * 0.7, IN, IN),
		walk({ b, b + V(2.4, 0, -1.6), V(-18.9, 0, 20.5), V(-18.3, 0, 14.4), V(-22, 0, 9.8), V(-29.5, 0, 8), V(-38, 0, 8.8), V(-48, 0, 11.6), c + V(1.8, 0, -0.5), c }, Loader.LOADED, IN, IN),
		walk({ c, c + V(1.3, 0, turn * 0.3), d + V(1.3, 0, -turn * 0.3), d }, Loader.EMPTY * 0.4, IN, IN),
	}
end
-- Both orders share one length of round, so the clock stays simple: on the shorter one he rests a little longer.
local ROUTES = { routes(1), routes(2) }
local function busy(r: { Walk }): number
	return r[1].seconds + r[2].seconds + r[3].seconds + r[4].seconds + 2 * (Loader.DOWN + Loader.UP)
end
Loader.ROUND = math.max(busy(ROUTES[1]), busy(ROUTES[2])) + Loader.REST

-- held: 0 the box stands on its spot, 1 it is in his arms. grip: 1 his hands are on it. bend: how far he leans over it.
-- pile: the kind of box on each spot. inHand: the kind he moves, carried or being handled; `spot` is where it stands or will.
export type State = {
	place: Vector3, yaw: number, along: number, pace: number, load: number, bend: number, grip: number, held: number,
	inHand: number?, spot: number, pile: { [number]: number },
}

function Loader.at(t: number): State
	local n = math.floor(t / Loader.ROUND)
	local r = t - n * Loader.ROUND
	local first = n % 2 + 1
	local w = ROUTES[first]
	local function kind(k: number): number
		return (n + k) % Loader.KINDS + 1
	end
	local mine, before, last = kind(0), kind(-1), kind(1) -- he carries out, last round's on the pile, the one that waits inside
	local s: State = { place = Vector3.zero, yaw = IN, along = 0, pace = 0, load = 0, bend = 0, grip = 0, held = 0, inHand = nil, spot = first, pile = {} }
	local function carry(box: number)
		s.inHand, s.load, s.grip, s.held = box, 1, 1, 1
	end
	local function down(box: number, spot: number)
		local low = Cine.smooth(0, 1.05, r)
		s.place, s.inHand, s.spot = stand(spot), box, spot
		s.held, s.grip = 1 - low, 1 - Cine.smooth(1.2, 1.75, r)
		s.bend, s.load = low * (1 - Cine.smooth(1.45, 2.4, r)), s.grip
	end
	local function up(box: number, spot: number)
		s.place, s.inHand, s.spot = stand(spot), box, spot
		s.bend = Cine.smooth(0, 0.95, r) * (1 - Cine.smooth(1.25, 2.3, r))
		s.grip = Cine.smooth(0.35, 1.05, r)
		s.load, s.held = s.grip, Cine.smooth(1.2, 2.3, r)
	end
	local function go(i: number)
		s.place, s.yaw, s.along, s.pace = walking(w[i], r)
	end
	local round: { { any } } = {
		{ w[1].seconds, { [3 - first] = before, [5 - first] = last }, function()
			carry(mine)
			go(1)
		end },
		{ Loader.DOWN, { [3 - first] = before, [5 - first] = last }, function()
			down(mine, first)
		end },
		{ w[2].seconds, { [first] = mine, [3 - first] = before, [5 - first] = last }, function()
			go(2) -- over to the other one, hands free
		end },
		{ Loader.UP, { [first] = mine, [5 - first] = last }, function()
			up(before, 3 - first)
		end },
		{ w[3].seconds, { [first] = mine, [5 - first] = last }, function()
			carry(before)
			go(3)
		end },
		{ Loader.DOWN, { [first] = mine, [5 - first] = last }, function()
			down(before, first + 2)
		end },
		{ Loader.ROUND - busy(w), { [first] = mine, [first + 2] = before, [5 - first] = last }, function()
			s.place = stand(first + 2)
		end },
		{ w[4].seconds, { [first] = mine, [first + 2] = before, [5 - first] = last }, function()
			go(4)
		end },
		{ math.huge, { [first] = mine, [first + 2] = before }, function()
			up(last, 5 - first)
		end },
	}
	for _, part in round do
		if r < part[1] then
			s.pile = part[2]
			part[3]()
			return s
		end
		r -= part[1]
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
