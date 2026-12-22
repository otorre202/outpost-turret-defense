--!strict
-- The space half of the capsule drop, staged as one real place: one flight path, a planet and a sun that
-- never move, and cameras set around them (2026-12-21; before this the planet was re-hung on the camera
-- every frame, so nothing travelled). Pure data and maths; Drop.client builds the set and applies the shots.
-- Stage space: the pod is released at the origin, -Y is straight down to the planet, -Z is toward the sun.
local DropFilm = {}

-- Story seconds. RELEASE: the clamps open. Shots: LAUNCH 0-pass, PASS pass-entry, ENTRY entry-cut (white flash).
local T = table.freeze({ release = 0.5, pass = 2.4, entry = 4.6, cut = 7.2 })
DropFilm.T = T

local PLANET_RADIUS = 600
local PLANET = Vector3.new(0, -900, 0)
DropFilm.PLANET_RADIUS, DropFilm.PLANET = PLANET_RADIUS, PLANET
-- the sun, in degrees from straight down: it sits right on the planet's edge through the launch and the pass, so the
-- planet is a dark mass with a burning rim, and climbs clear in the entry as the pod rounds the curve
local SUN = math.rad(46)

type Key = { number }
local function key(keys: { Key }, s: number, ease: boolean?): number
	if s <= keys[1][1] then
		return keys[1][2]
	end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if s <= b[1] then
			local u = (s - a[1]) / (b[1] - a[1])
			if ease then
				u = u * u * (3 - 2 * u)
			end
			return a[2] + (b[2] - a[2]) * u
		end
	end
	return keys[#keys][2]
end
local function smooth(a: number, b: number, s: number): number
	local u = math.clamp((s - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- Transfer from an upright bay stand to the centre of the launch trunk.
-- The door faces -Z. Lift clear of the stand before traversing the rail.
function DropFilm.transfer(s: number, side: number): CFrame
	local lift = smooth(-2.08, -1.73, s)
	local cross = smooth(-1.74, -0.82, s)
	local down = smooth(-0.82, -0.08, s)
	return CFrame.new(9 * side * (1 - cross), (9.5 + 1.35 * lift) * (1 - down), 0)
		* CFrame.Angles(0, 0.35 * down, 0)
end

-- Studs per second: pushed out by the clamps, then only ever faster.
local SPEED: { Key } = { { T.release, 0 }, { 0.9, 14 }, { 1.6, 45 }, { T.pass, 80 }, { T.entry, 110 }, { T.cut, 150 } }
-- Heading in degrees below level: straight down out of the bay, then a long dive over the planet's edge.
local DIVE: { Key } = { { T.release, 90 }, { 1.4, 90 }, { 3, 45 }, { 5.1, 35 }, { T.cut, 47 } }

local STEP = 1 / 120
local TRACK: { Vector3 } = { Vector3.zero }
for i = 1, math.ceil(T.cut / STEP) + 60 do
	local s = (i - 0.5) * STEP
	local a = math.rad(key(DIVE, s, true))
	TRACK[i + 1] = TRACK[i] + Vector3.new(0, -math.sin(a), -math.cos(a)) * key(SPEED, s) * STEP
end

function DropFilm.speed(s: number): number
	return key(SPEED, s)
end
function DropFilm.heading(s: number): Vector3
	local a = math.rad(key(DIVE, s, true))
	return Vector3.new(0, -math.sin(a), -math.cos(a))
end
-- Where the pod is at story time s.
function DropFilm.position(s: number): Vector3
	local x = math.clamp(s / STEP, 0, #TRACK - 1.001)
	local i = math.floor(x)
	return TRACK[i + 1]:Lerp(TRACK[i + 2], x - i)
end
-- The pod's frame: heat shield first (its Y axis points back along the path), rolling slowly.
function DropFilm.pod(s: number): CFrame
	local back = -DropFilm.heading(s)
	local x = Vector3.xAxis
	return CFrame.fromMatrix(DropFilm.position(s), x, back, x:Cross(back)) * CFrame.Angles(0, 0.35 + 0.11 * s, 0)
end

-- The pod's middle: its pivot is at the shield, and it is 15.5 studs long.
function DropFilm.middle(s: number): Vector3
	return DropFilm.position(s) - DropFilm.heading(s) * 7.8
end

-- World frame of the stage for a sun direction (unit, above the world's horizon) and a release point.
function DropFilm.stage(sun: Vector3, origin: Vector3): CFrame
	local x = sun:Cross(Vector3.yAxis).Unit
	local down = CFrame.fromAxisAngle(x, -SUN):VectorToWorldSpace(sun)
	return CFrame.fromMatrix(origin, x, -down, x:Cross(-down))
end
-- Direction to the sun in stage space.
DropFilm.SUN = Vector3.new(0, -math.cos(SUN), -math.sin(SUN))
export type Shot = { id: string, cf: CFrame, mm: number, hand: number }

-- a far point near the planet's edge: `degrees` from straight down, on the sun side
local function far(degrees: number): Vector3
	return Vector3.new(0, -math.cos(math.rad(degrees)), -math.sin(math.rad(degrees))) * 300
end
local PASS_AT = T.pass + 0.12 -- where the pass camera hangs beside the path
DropFilm.PASS_AT = PASS_AT
local function aim(pos: Vector3, look: Vector3, up: Vector3, roll: number): CFrame
	return CFrame.lookAt(pos, look, up) * CFrame.Angles(0, 0, math.rad(roll))
end

-- Ground camera tracks the shield, then leads down to show the landing zone.
-- Blend angles, since height interpolation loses the pod near the horizon.
function DropFilm.beachLens(height: number): (number, number)
	local descend = 1 - smooth(12, 190, height)
	local lead = 3 + 5 * smooth(5, 65, height)
	return math.atan2(height + 6 - 1.9 - lead, 120), 48 - 13 * descend
end

-- The camera at story time s, in stage space. mm is a full-frame lens; hand is handheld drift in degrees.
function DropFilm.shot(s: number): Shot
	local p = DropFilm.position(s)
	local mid = DropFilm.middle(s)
	if s < -4.75 then
		local u = smooth(-6.5, -4.75, s)
		local pos = Vector3.new(-168 + 23 * u, 201 - 20 * u, -117 + 9 * u)
		return {id="ship", cf=aim(pos, Vector3.new(0,22,-8), Vector3.yAxis, -9 + u*3), mm=32 + u, hand=0.015}
	elseif s >= 1.06 and s < T.pass then
		-- Underside reverse. Begin on the marked launch collar then follow the falling shield.
		local u = smooth(1.06, T.pass, s)
		local pos = Vector3.new(55 - u*14,-22 - u*27,-55 + u*20)
		return {id="belly",cf=aim(pos,mid:Lerp(Vector3.new(0,11,0),0.22*(1-u)),Vector3.yAxis,5),mm=26+5*u,hand=0.065}
	elseif s < T.pass then
		-- LAUNCH, 20 mm (wide enough to hold the falling pod and the sunrise together), inside the cradle right above the pod: it drops out from under us toward the dark
		-- planet, and the camera lifts to the sun breaking over the edge
		local pos = Vector3.new(4.1, 25.7, 5.8)
		return { id = "launch", cf = aim(pos, mid:Lerp(pos + far(40), 0.25 * smooth(0.9, T.pass - 0.1, s)), -Vector3.zAxis, 0), mm = 20, hand = 0.12 }
	elseif s < T.entry then
		-- Fixed observer off the flight line. Lead the nose on arrival and let it
		-- pull past the pan. A longer exit lens holds scale against the limb.
		local v = DropFilm.heading(PASS_AT)
		local up = Vector3.xAxis:Cross(v)
		local pos = DropFilm.position(PASS_AT) + Vector3.xAxis * 24 + up * 8
		local run = smooth(T.pass, T.pass + 0.87, s)
		local away = smooth(T.pass + 0.47, T.entry, s)
		local target = mid + v * (8 - 13 * run)
		local look = target:Lerp(pos + far(49), 0.20 * away)
		return { id = "pass", cf = aim(pos, look, up, 12 - 10 * away), mm = 24 + 21 * away, hand = 0.10 }
	end
	-- ENTRY, 27 to 31 mm and near (the miniature trick: a wide lens close to the model makes it huge, and keeps the stars small), close in and flying alongside: the pod crosses the frame right and down, the planet's edge comes
	-- up from below and the shield lights up. The pod slowly outruns the camera.
	local u = (s - T.entry) / (T.cut - T.entry)
	local push = u * u * (3 - 2 * u) -- wide on the planet first, then pushing in as the heat builds
	local v = DropFilm.heading(s)
	local pos = mid + Vector3.xAxis * (44 - 24 * push) + Vector3.yAxis * (13 - 6.5 * push) + v * (8 - 12 * u)
	local look = mid + v * (6 - 9 * u)
	local L = (look - pos).Unit
	local r = (v - L * v:Dot(L)).Unit
	local d = L:Cross(r) -- screen down for this heading, before the tilt
	local a = math.rad(20)
	local right = r * math.cos(a) - d * math.sin(a)
	local cf = CFrame.fromMatrix(pos, right, right:Cross(L), -L)
	return { id = "entry", cf = cf, mm = 27 + 4 * u, hand = 0.06 + 0.3 * u * u }
end

return table.freeze(DropFilm)
