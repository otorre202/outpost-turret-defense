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

-- Studs per second: pushed out by the clamps, then only ever faster.
local SPEED: { Key } = { { T.release, 0 }, { 0.9, 14 }, { 1.6, 45 }, { T.pass, 80 }, { T.entry, 110 }, { T.cut, 150 } }
-- Heading in degrees below level: straight down out of the bay, then a long dive over the planet's edge.
local DIVE: { Key } = { { T.release, 90 }, { 1.4, 90 }, { 3, 46 }, { T.cut, 34 } }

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

-- The camera at story time s, in stage space. mm is a full-frame lens; hand is handheld drift in degrees.
function DropFilm.shot(s: number): Shot
	local p = DropFilm.position(s)
	local mid = DropFilm.middle(s)
	if s < T.pass then
		-- LAUNCH, 20 mm (wide enough to hold the falling pod and the sunrise together), inside the cradle right above the pod: it drops out from under us toward the dark
		-- planet, and the camera lifts to the sun breaking over the edge
		local pos = Vector3.new(3.2, 24.5, 5.2)
		return { id = "launch", cf = aim(pos, mid:Lerp(pos + far(40), 0.25 * smooth(0.9, T.pass - 0.1, s)), -Vector3.zAxis, 0), mm = 20, hand = 0.12 }
	elseif s < T.entry then
		-- PASS, 28 mm, a camera hanging in space beside the path: the pod tears past the lens and dwindles
		-- toward the sunrise, so you see how far it still has to go
		local n = DropFilm.heading(PASS_AT):Cross(Vector3.xAxis) -- square to the path, away from the planet
		local pos = DropFilm.position(PASS_AT) + Vector3.xAxis * 9 + n * 5
		-- waits on the sunrise, whips onto the pod as it goes by, then lets it run toward the light
		local w = if s < PASS_AT + 0.25 then 1 - 0.92 * smooth(T.pass, PASS_AT + 0.25, s) else 0.08 + 0.32 * smooth(PASS_AT + 0.4, PASS_AT + 1.3, s)
		return { id = "pass", cf = aim(pos, mid:Lerp(pos + far(50), w), Vector3.yAxis, -7), mm = 28, hand = 0.2 }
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
