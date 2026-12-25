--!strict
-- The ride home (owner, 2026-12-24, in place of the portal): you call it, our craft comes in from the sea, turns and hangs low over the
-- landing zone, you climb onto a seat on its side, and it carries you off over the beach, into the evening, up to the Long Watch.
-- Pure: everything follows from seconds since it was called, so the server and every client agree. Places are studs in the ground frame of
-- the landing zone: -Z is west, out to sea and into the sunset, where it leaves to. The craft's own front is -Z and its origin its keel.
local Cine = require(script.Parent.Cine)
local DropActor = require(script.Parent.DropActor)
local FerryRules = {}
local V, turn, smooth = Vector3.new, CFrame.Angles, Cine.smooth

FerryRules.COMES = 20 -- seconds from the call until you can board
FerryRules.FLIES = 9 -- of those, the ones you see it in
FerryRules.STAYS = 40 -- it waits for you this long
FerryRules.LAST_CALL = 10 -- and for the others, once the first is aboard
FerryRules.CLIMB = 2.4 -- nobody left to wait for: just long enough to sit down
FerryRules.FILM = 14 -- seconds from lift-off until you are home
FerryRules.HOVER = 2.7 -- it never touches the ground
FerryRules.REACH = 14 -- studs from a door you can board from
FerryRules.NEAR = 23 -- so this far from its middle you may still be at a door
local HIGH = 26 -- studs up when it stops over the zone

function FerryRules.ground(at: Vector3): CFrame
	return CFrame.lookAlong(at, V(-1, 0, 0))
end

-- ===== the flight
local COME = { V(-150, 165, -590), V(-60, 105, -310), V(0, HIGH + 26, -90), V(0, HIGH, 0) }
local function bend(p: { Vector3 }, s: number): Vector3
	local a, b, c = p[1]:Lerp(p[2], s), p[2]:Lerp(p[3], s), p[3]:Lerp(p[4], s)
	return a:Lerp(b, s):Lerp(b:Lerp(c, s), s)
end
-- where it is `w` seconds after lift-off: straight up, then off to the west, curving to the right after the sun
local function away(w: number): Vector3
	local on = 11 * math.max(0, w - 1.3) ^ 2
	return V(0.42 * on * smooth(2.4, 8, w), FerryRules.HOVER + 21 * smooth(0, 2.8, w) + 8 * math.max(0, w - 1.8) ^ 1.75, -on)
end

-- t: seconds since the call. leaves: when it lifts off, nil while it waits.
function FerryRules.at(t: number, leaves: number?): CFrame
	local w = if leaves then t - leaves else -1
	if w > 0 then
		local v = (away(w + 0.05) - away(w - 0.05)) / 0.1
		local ahead = (away(w + 0.4) - away(w + 0.3)) / 0.1
		local yaw = math.atan2(-v.X, -v.Z)
		local turning = (math.atan2(-ahead.X, -ahead.Z) - yaw) / 0.35 -- radians a second, right is below 0
		local go = smooth(1.4, 3.4, w)
		local nose = -11 * smooth(0.9, 2, w) * (1 - smooth(3.4, 5.6, w)) + 13 * smooth(4.4, 7, w)
		return CFrame.new(away(w)) * turn(0, yaw * go, 0) * turn(math.rad(nose), 0, math.clamp(turning * 2.4, -0.5, 0.5) * go)
	end
	local u = math.clamp((t - FerryRules.COMES + FerryRules.FLIES) / FerryRules.FLIES, 0, 1)
	local come = math.min(1, u / 0.6)
	local place = bend(COME, 1 - (1 - come) ^ 1.35)
	place = V(place.X, place.Y + (FerryRules.HOVER - HIGH) * smooth(0.62, 1, u), place.Z)
	local yaw = 180 * (1 - smooth(0.5, 0.9, u)) -- it comes facing you and turns on the spot, ready to go
	local nose = 15 * smooth(0.25, 0.45, u) * (1 - smooth(0.5, 0.64, u)) -- up, to stop
	return CFrame.new(place) * turn(0, math.rad(yaw), 0) * turn(math.rad(nose), 0, math.rad(12) * smooth(0.48, 0.6, u) * (1 - smooth(0.74, 0.9, u)))
end

-- 1: it hangs on its engines. 0: it flies.
function FerryRules.hover(t: number, leaves: number?): number
	local w = if leaves then t - leaves else -1
	return if w > 0 then 1 - smooth(1.2, 4, w) else smooth(0.32, 0.52, (t - FerryRules.COMES + FerryRules.FLIES) / FerryRules.FLIES)
end

-- ===== the seats: two on each side, facing out. 1 and 3 are on the right, where the sun is.
FerryRules.SEATS = 4
function FerryRules.side(seat: number): number
	return if seat % 2 == 1 then 1 else -1
end
-- The middle of the seat itself, in the craft; it faces its own -Z.
function FerryRules.seat(seat: number): CFrame
	local s = FerryRules.side(seat)
	return CFrame.new(s * 6.4, 2.9, if seat <= 2 then -5.3 else -1.6) * turn(0, -s * math.pi / 2, 0)
end
local SITS = V(0, -0.62, -0.62) -- his root, from the seat's middle

-- ===== the soldier
type Pose = DropActor.Pose
local SIT: Pose = { Waist = V(4, 0, 0), LeftHip = V(86, 0, 0), RightHip = V(86, 0, 0), LeftKnee = V(-72, 0, 0), RightKnee = V(-80, 0, 0), LeftAnkle = V(12, 0, 0), RightAnkle = V(16, 0, 0), LeftShoulder = V(38, 0, -4), RightShoulder = V(38, 0, 4), LeftElbow = V(34, 0, 0), RightElbow = V(34, 0, 0) }
local UP: Pose = { Waist = V(-20, 0, 0), Neck = V(14, 0, 0), LeftHip = V(80, 0, 0), LeftKnee = V(-90, 0, 0), RightHip = V(-6, 0, 0), RightKnee = V(-10, 0, 0), LeftShoulder = V(108, 0, -8), RightShoulder = V(98, 0, 12), LeftElbow = V(20, 0, 0), RightElbow = V(28, 0, 0) }
local TURNS: Pose = { Waist = V(-12, 0, 0), Neck = V(0, 28, 0), LeftHip = V(70, 0, 0), RightHip = V(58, 0, 0), LeftKnee = V(-80, 0, 0), RightKnee = V(-70, 0, 0), LeftShoulder = V(50, 0, -14), RightShoulder = V(46, 0, 14), LeftElbow = V(50, 0, 0), RightElbow = V(50, 0, 0) }
FerryRules.SAT = 1.25 -- seconds after E
local climb = DropActor.clip({ { 0, {} }, { 0.12, {} }, { 0.5, UP }, { 0.9, TURNS }, { FerryRules.SAT, SIT }, { 9, SIT } }, {
	{ at = FerryRules.SAT, hz = 2.2, damping = 6, pose = { Waist = V(-10, 0, 0), Neck = V(-12, 0, 0) } },
})
-- What he does on the way: he looks down at what he leaves behind, and then up, where he is going. Times from lift-off.
local LOOKS: Cine.Track = Cine.track({ { -3, V(0, 0, 0) }, { 0.2, V(4, 0, 0) }, { 2.2, V(-16, 14, 0) }, { 4.3, V(-20, 24, 0) }, { 5.6, V(8, -26, 0) }, { 7.4, V(10, -34, 0) }, { 20, V(6, -20, 0) } })
-- since: seconds since he pressed E. w: seconds since lift-off, below 0 before it. seat: so that four don't move as one.
function FerryRules.pose(since: number, w: number, seat: number): Pose
	local pose = climb(since)
	local rides = smooth(FerryRules.SAT, FerryRules.SAT + 0.6, since)
	local wind, beat = smooth(1.5, 5, w), seat * 1.7
	local function add(joint: string, by: Vector3)
		pose[joint] = (pose[joint] or Vector3.zero) + by * rides
	end
	add("Neck", LOOKS(w - 0.12 * seat) * V(1, FerryRules.side(seat), 1) + V(1.5 * math.sin(w * 1.1 + beat), 2 * math.sin(w * 0.7 + beat), 0))
	add("Waist", V(1.2 * math.sin(w * 1.6 + beat) - 7 * math.exp(-math.max(w, 0) * 1.6) * smooth(-0.1, 0.25, w), 0, 1.5 * math.sin(w * 0.9 + beat)))
	for leg, phase in { Left = 0, Right = 1.3 } do -- the legs swing free, and blow back once it flies
		add(leg .. "Knee", V(7 * math.sin(w * 2.1 + beat + phase) * (1 - 0.4 * wind) + 14 * wind, 0, 0))
		add(leg .. "Ankle", V(5 * math.sin(w * 2.1 + beat + phase - 0.6), 0, 0))
	end
	for joint, v in pose do
		pose[joint] = DropActor.limit(joint, v)
	end
	return pose
end
-- Where his root is, in the craft: from the ground beside it, up, round, and into the seat.
function FerryRules.soldier(since: number, seat: number): CFrame
	local s, frame = FerryRules.side(seat), FerryRules.seat(seat)
	local sits = frame * SITS
	local stands = V(s * 10.2, 2.95 - FerryRules.HOVER, frame.Z)
	local go = smooth(0.1, FerryRules.SAT - 0.05, since)
	local at = stands:Lerp(sits, go) + V(0, 0.9 * math.sin(math.pi * go), 0)
	return CFrame.new(at) * frame.Rotation * turn(0, math.pi * (1 - smooth(0.55, FerryRules.SAT - 0.1, since)), 0)
end

-- ===== the film. Seconds from lift-off.
local T = table.freeze({ ride = 2.7, away = 6.6, space = 9.9, black = 13.5 })
FerryRules.T = T
export type Shot = { id: string, frame: "ground" | "craft" | "stage", cf: CFrame, mm: number, hand: number, look: boolean? } -- look: keep the craft in the middle

function FerryRules.shot(w: number, seat: number): Shot
	local s, place = FerryRules.side(seat), FerryRules.seat(seat).Position
	if w < 0 then
		-- BOARD: low beside the zone, a slow push while he climbs up
		local u = smooth(-6, 0, w)
		return { id = "board", frame = "ground", cf = CFrame.lookAt(V(s * (19 - 3 * u), 2.4, place.Z - 11 + 2 * u), V(s * 6, FerryRules.HOVER + 3.1, place.Z + 1.5)), mm = 27, hand = 0.2 }
	elseif w < T.ride then
		-- LIFT: from the ground in the dust; the craft goes up and out to sea, and the lens goes with it
		local rider = away(w) + place
		return { id = "lift", frame = "ground", cf = CFrame.lookAt(V(s * 27, 1.6, place.Z - 5), rider + V(0, 0.6, 1)), mm = 27 + 7 * smooth(0.4, T.ride, w), hand = 0.35 }
	elseif w < T.away then
		-- RIDE: out on the wing with him, the beach and its fires falling away behind his back
		local u = (w - T.ride) / (T.away - T.ride)
		if seat > 2 then -- in the back: from further out, or the one in front would be in the way
			return { id = "ride", frame = "craft", cf = CFrame.lookAt(V(s * (15.4 - 1.4 * u), 6 - 1.2 * u, place.Z - 5.2 + 0.8 * u), V(s * 6.2, 3 + 0.4 * u, place.Z - 0.2)), mm = 22 + 3 * u, hand = 0.3 }
		end
		return { id = "ride", frame = "craft", cf = CFrame.lookAt(V(s * (11.4 - 0.8 * u), 6.3 - 1.4 * u, place.Z - 7.4 + 0.9 * u), V(s * 6.2, 2.9 + 0.5 * u, place.Z + 1.6)), mm = 21 + 3 * u, hand = 0.3 }
	elseif w < T.space then
		-- AWAY: it comes up behind you, passes close, and flies into the evening
		local pass = away(T.away + 1.0)
		return { id = "away", frame = "ground", cf = CFrame.new(pass + V(20, -5, -16)), mm = 24 + 26 * smooth(T.away + 0.9, T.space, w), hand = 0.3, look = true }
	end
	-- HOME: behind it, over the planet's edge, under the Long Watch
	local u = (w - T.space) / (FerryRules.FILM - T.space)
	local craft = FerryRules.home(w)
	return { id = "home", frame = "stage", cf = CFrame.lookAt(craft.Position + V(-17 + 5 * u, 7 - 5 * u, 34 - 4 * u), craft.Position + V(5, 8 + 10 * u, -44)), mm = 21, hand = 0.12 }
end

FerryRules.PLANET = V(0, -700, -500) -- its middle on the stage, so its edge lies across the picture (DropFilm.PLANET_RADIUS wide)
-- The last part of the flight, on DropFilm's stage: up under the belly of the ship.
function FerryRules.home(w: number): CFrame
	local function place(x: number): Vector3
		local u = math.clamp((x - T.space) / (FerryRules.FILM - T.space), -0.2, 1.2)
		return V(-128, -34, 372):Lerp(V(2, 58, 108), u) + V(0, 10 * math.sin(math.pi * u * 0.9), 0)
	end
	local v = place(w + 0.05) - place(w - 0.05)
	return CFrame.lookAlong(place(w), v) * turn(0, 0, 0.16 * (1 - smooth(T.space, FerryRules.FILM, w)))
end

return table.freeze(FerryRules)
