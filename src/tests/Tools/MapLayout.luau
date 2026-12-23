--!strict
-- The first beachhead, as data: the shape of the land and what stands on it. North (-Z) is where they come from, the sea is
-- west and south. Tideline landed here before and lost: what you hide behind is what that landing left. MapBuild builds it.
--
-- How it plays: you land at HOME, a hollow with low walls, and hold it. Three lanes come in, one per spawn, each its own fight:
--   the Beach (west)   wide and open, tank traps, long shots
--   the Crash (middle) dead pods, a big rock in the middle to go round either way
--   the Gully (east)   narrow, between the cliffs and a rock wall, close and blind
-- Rock walls part them, each cut once by a slanting pass, so every lane is a loop with its neighbour and nothing is a dead end.
-- The Lookout, on the wall between Beach and Crash, sees both and hides you from neither; there is a way up from each end.
-- The portal opens at one of PORTALS, out along a lane: the mission ends with a run.
local V = Vector3.new

local Layout = {}

Layout.HOME = V(0, 2, -4) -- between the two DropSpots
Layout.CLEAR = 24 -- studs kept flat and empty around each: the pod's crater and the landing shots
Layout.STAGE = { x0 = -200, x1 = 200, z0 = -260, z1 = 140 } -- shaped land; past it plain ground, or sea
Layout.SEA_BED = -14
Layout.PLAY = { x0 = -128, x1 = 142, z0 = -208, z1 = 68 } -- unseen walls stand here
Layout.SPAWNS = { V(-88, 0, -164), V(24, 0, -166), V(84, 0, -164) } -- behind the ridge, one to a lane
Layout.GAPS = { 2, 82 } -- where the ridge lets them through; the beach goes round its west end
Layout.LANES = { Beach = V(-82, 0, -70), Crash = V(-20, 0, -70), Gully = V(76, 0, -70) } -- a point in the middle of each
Layout.PORTALS = { V(-82, 0, -44), V(4, 0, -96), V(80, 0, -60), V(-62, 0, 24), V(74, 0, 22) }
-- The ways between two lanes: { middle, studs wide and deep }. MapBuild lays Limestone on them, and only them: you see a stony trail,
-- and troopers only take it when you are near (RobotSpawner), or every lane would empty into the Crash.
Layout.SHORTCUTS = { { V(-45, 0, -61), V(26, 0, 58) }, { V(51, 0, -93), V(18, 0, 30) } }
local RIDGE, RIDGE_WEST, CLIFF = -128, -76, 104

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function wave(x: number, z: number, size: number, seed: number): number -- about -0.5 to 0.5
	return math.clamp(math.noise(x / size, seed, z / size), -0.7, 0.7)
end

-- Studs inland. Below 0 is under water.
function Layout.inland(x: number, z: number): number
	local west = x - (-108 + 9 * math.sin(z / 27) + 14 * wave(z, 3, 60, 1.3))
	local south = 50 + 5 * math.sin(x / 23) + 7 * wave(x, 5, 50, 2.7) - z
	local round = math.max(30 - math.abs(west - south), 0) / 30 -- a bay, not a corner
	return math.min(west, south) - round * round * 7.5
end

-- Is this on the way between two lanes?
function Layout.shortcut(x: number, z: number): boolean
	for _, cut in Layout.SHORTCUTS do
		local ragged = 4 * wave(x, z, 9, 15)
		if math.abs(x - cut[1].X) < cut[2].X / 2 + ragged and math.abs(z - cut[1].Z) < cut[2].Z / 2 + ragged then
			return true
		end
	end
	return false
end

-- What stands on the land: studs wide, high, deep. cover: troopers hide behind it. Rocks are the land itself.
Layout.PIECES = {
	Barricade = { size = V(8, 3.3, 1.9), cover = true },
	Wall = { size = V(10, 7.4, 3), cover = true },
	Crate = { size = V(5, 4.6, 5), cover = true },
	Pod = { size = V(12.4, 5.6, 6.8), cover = true, mound = 1.5 }, -- one of our own, on its side
	Upright = { size = V(7.6, 9, 7.6), cover = true, mound = 2.4 }, -- and one that stuck where it hit
	RockA = { size = V(12, 7, 10), cover = true, rock = true },
	RockB = { size = V(20, 13, 15), cover = true, rock = true },
	RockC = { size = V(9, 4.2, 7), cover = true, rock = true },
	Trap = { size = V(5.4, 4.4, 5.4) }, -- you can see through it
} :: { [string]: { size: Vector3, cover: boolean?, rock: boolean?, mound: number? } }

-- { piece, x, z, turn in degrees }
Layout.PLACED = {
	-- home: a low line facing the three ways in, something at your back
	{ "Barricade", -24, -34, 16 }, { "Barricade", 2, -39, -3 }, { "Barricade", 27, -33, -18 },
	{ "Upright", -47, -18, 200 }, { "Barricade", 46, -16, -72 }, { "Crate", -35, 16, 24 }, { "Crate", 40, 20, 50 }, { "Pod", -6, 33, 6 },
	-- the Beach: low things far apart, the sea on one side
	{ "Barricade", -72, -20, 40 }, { "Pod", -92, -66, 70 }, { "Barricade", -68, -66, 8 }, { "RockA", -82, -88, 110 }, { "RockC", -91, -105, 40 }, { "Barricade", -74, -110, 12 },
	{ "Trap", -96, -20, 50 }, { "Trap", -98, -46, 15 }, { "Trap", -88, 4, 80 }, { "Trap", -100, -84, 30 },
	-- the Crash: round the rock either way
	{ "RockB", 3, -66, 20 }, { "Wall", -22, -58, 24 }, { "Upright", 28, -62, 35 }, { "Crate", -16, -80, 38 }, { "Pod", 30, -88, -42 }, { "Barricade", -20, -104, 14 }, { "Wall", 26, -110, -12 },
	-- the Gully: tall things, close together, never a straight look through
	{ "Wall", 73, -44, 18 }, { "RockA", 86, -32, 75 }, { "Crate", 98, -62, 12 }, { "Wall", 72, -76, -20 }, { "RockA", 92, -88, 30 }, { "Wall", 74, -104, 24 }, { "Barricade", 92, -112, -8 },
	-- the Lookout
	{ "Barricade", -45, -58, 90 },
	-- the shore behind home
	{ "Trap", -34, 42, 5 }, { "Trap", 22, 40, 62 }, { "Trap", 50, 38, 22 }, { "RockC", -70, 0, 120 }, { "RockA", 101, -14, 250 }, { "RockA", -86, 24, 20 }, { "Barricade", 56, 26, 60 }, { "Barricade", -46, 30, -50 },
} :: { { any } }

local function rocks(x: number, z: number): number
	local top = 0
	for _, p in Layout.PLACED do
		local piece = Layout.PIECES[p[1]]
		if (piece.rock or piece.mound) and math.abs(x - p[2]) < 16 and math.abs(z - p[3]) < 16 then
			local a, dx, dz = math.rad(p[4]), x - p[2], z - p[3]
			local u, w = (dx * math.cos(a) - dz * math.sin(a)) / piece.size.X, (dx * math.sin(a) + dz * math.cos(a)) / piece.size.Z
			local out = 2 * math.sqrt(u * u + w * w) + 0.3 * wave(x, z, 11, 13)
			top = math.max(top, if piece.mound then piece.mound * (1 - smooth(0.7, 1.9, out)) else piece.size.Y * (1 + 0.3 * wave(x, z, 14, 17)) * (1 - smooth(0.5, 1.15, out)))
		end
	end
	return top
end

-- A rock wall between two lanes, from z0 to z1, with a slanting pass through it at `cut`.
local function wall(x: number, z: number, at: number, half: number, z0: number, z1: number, tall: number, cut: number?): number
	local across = math.abs(x - at - 9 * wave(z, at, 27, 3)) + 5 * wave(x, z, 11, at)
	local open = if cut then smooth(7, 14, math.abs(z - cut + 0.5 * (x - at))) else 1
	return tall * (1 + 0.5 * wave(x, z, 17, at)) * (1 - smooth(half * 0.5, half, across)) * smooth(z0, z0 + 9, z) * (1 - smooth(z1 - 9, z1, z)) * open
end

-- A flat top you can walk up to from either end.
local function lookout(x: number, z: number): number
	return 6.5 * (1 - smooth(6.5, 10.5, math.abs(x + 45 - 2 * wave(z, 2, 20, 8)))) * smooth(-86, -68, z) * (1 - smooth(-50, -32, z))
end

-- bare: without the rocks
function Layout.height(x: number, z: number, bare: boolean?): number
	local d = Layout.inland(x, z)
	local calm = math.huge -- studs from the nearest landing spot's edge
	for _, side in { -12, 12 } do
		calm = math.min(calm, V(x - side, 0, z - Layout.HOME.Z).Magnitude - Layout.CLEAR)
	end
	local rough = smooth(0, 22, calm)
	local h = 2 + rough * (2.6 * wave(x, z, 34, 7.1) + 1.1 * wave(x, z, 13, 9.4))
	h = if d < 26 then math.max(Layout.SEA_BED, 0.3 + (h - 0.3) * smooth(0, 26, d) + math.min(0, d) * 0.22) else h
	-- the ridge, open at the gaps and at the beach
	local open = 1
	for _, gap in Layout.GAPS do
		open = math.min(open, smooth(7, 16 + 12 * wave(gap, z, 25, 1), math.abs(x + 12 * wave(z, gap, 24, 5) - gap)))
	end
	local across = z - RIDGE - 24 * wave(x, 2, 52, 4.2) - 7 * wave(x, 6, 15, 2.4)
	local ridge = (14 + 13 * wave(x, z, 24, 11)) * (1 - smooth(4, if across > 0 then 15 else 20, math.abs(across))) * open * smooth(RIDGE_WEST, RIDGE_WEST + 20, x)
	-- cliffs: east, and closing the north
	local east = smooth(0, 13, x - CLIFF - 26 * wave(z, 4, 44, 6.6) - 9 * wave(z, 7, 14, 1.6)) * (30 + 22 * wave(x, z, 38, 3.9)) * smooth(-6, 22, d)
	local north = smooth(0, 15, -182 - z + 26 * wave(x, 8, 48, 8.8) + 9 * wave(x, 3, 15, 4.8)) * (34 + 20 * wave(x, z, 42, 2.2)) * smooth(-6, 22, d)
	local walls = math.max(wall(x, z, -45, 11, -122, -88, 13), lookout(x, z), wall(x, z, 51, 11, -122, -50, 13, -93), wall(x, z, 54, 10, -200, -128, 13)) -- the last parts two spawns
	return h + math.max(ridge, east, north, walls, if bare then 0 else rocks(x, z))
end

return Layout
