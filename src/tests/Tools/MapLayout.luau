--!strict
-- The first beachhead, as data: the shape of the land and what stands on it. North (-Z) is where they come from, the sea is
-- west and south. Tideline landed here before and lost: what you hide behind is what that landing left. MapBuild builds it.
local V = Vector3.new

local Layout = {}

Layout.HOME = V(0, 2, -4) -- between the two DropSpots
Layout.CLEAR = 24 -- studs kept flat and empty around each: the pod's crater and the landing shots
Layout.STAGE = { x0 = -200, x1 = 200, z0 = -260, z1 = 140 } -- shaped land; past it plain ground, or sea
Layout.SEA_BED = -14
Layout.PLAY = { x0 = -128, x1 = 142, z0 = -208, z1 = 82 } -- unseen walls stand here
Layout.SPAWNS = { V(-66, 0, -160), V(2, 0, -164), V(62, 0, -160) } -- behind the ridge
Layout.GAPS = { -30, 30, 84 } -- where the ridge lets them through; the west end leaves the beach open too
local RIDGE, RIDGE_WEST, CLIFF = -128, -92, 112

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
	local south = 64 + 7 * math.sin(x / 23) + 12 * wave(x, 5, 50, 2.7) - z
	local round = math.max(30 - math.abs(west - south), 0) / 30 -- a bay, not a corner
	return math.min(west, south) - round * round * 7.5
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
	-- the old landing's line, facing the ridge
	{ "Barricade", -24, -33, 14 }, { "Barricade", 1, -38, -4 }, { "Barricade", 26, -32, -16 },
	{ "Upright", -46, -22, 200 }, { "Wall", 47, -26, -58 }, { "Crate", -37, 12, 24 }, { "Crate", 41, 16, 50 }, { "Pod", -8, 33, 6 },
	-- west: along the beach
	{ "RockB", -52, -60, 30 }, { "Barricade", -70, -40, 28 }, { "Pod", -76, -76, 78 }, { "RockA", -60, -96, 110 }, { "RockC", -84, -100, 40 }, { "RockA", -72, -8, 200 },
	-- the middle
	{ "Wall", -17, -62, 10 }, { "Crate", 4, -72, 38 }, { "RockC", -27, -82, 80 }, { "RockA", -4, -96, 20 }, { "Barricade", -34, -108, 12 }, { "Wall", 22, -100, -14 },
	-- east: where most of their pods came down
	{ "Upright", 42, -60, 35 }, { "Pod", 62, -74, -32 }, { "Wall", 46, -88, 18 }, { "Barricade", 57, -48, -22 }, { "Crate", 22, -84, 12 }, { "Barricade", 78, -44, -30 }, { "RockB", 92, -76, 140 }, { "Wall", 72, -100, 12 }, { "Pod", 80, -16, -64 }, { "RockC", 65, -34, 10 }, { "RockA", 98, -30, 75 },
	-- the shore
	{ "Trap", -84, -56, 15 }, { "Trap", -90, -28, 50 }, { "Trap", -86, 6, 80 }, { "Trap", -72, 32, 35 }, { "Trap", -48, 46, 5 }, { "Trap", -26, 50, 62 }, { "Trap", 24, 50, 22 }, { "Trap", 48, 44, 70 }, { "Trap", 74, 46, 40 },
	{ "RockB", 88, 26, 250 }, { "RockC", -56, 30, 120 },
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
	return h + math.max(ridge, east, north, if bare then 0 else rocks(x, z))
end

return Layout
