--!strict
-- The first beachhead, as data: the shape of the land and what stands on it. North (-Z) is where they come from, the sea is
-- west and south. Tideline landed here before and lost: what you hide behind is what that landing left, and so are the shell holes,
-- the dead and the carrier out at sea. MapBuild builds it. Sizes follow the enemy's dropship and tanks (owner, 2026-12-23).
--
-- How it plays: you land at HOME, a hollow with low walls, and hold it. Three lanes come in, one per spawn, each its own fight:
--   the Beach (west)   wide and open, tank traps, long shots
--   the Crash (middle) dead pods and rocks to go round either way
--   the Gully (east)   between the cliffs and a rock wall, tall cover, close and blind
-- Each has an empty field where a dropship sets down and a road a tank can turn on.
-- Rock walls part them, each cut once by a slanting pass, so every lane is a loop with its neighbour and nothing is a dead end.
-- The Lookout, on the wall between Beach and Crash, sees both and hides you from neither; there is a way up from each end.
-- The portal opens at one of PORTALS, out along a lane: the mission ends with a run.
local V = Vector3.new

local Layout = {}

Layout.HOME = V(0, 2, -4) -- between the two DropSpots
Layout.CLEAR = 24 -- studs kept flat and empty around each: the pod's crater and the landing shots
Layout.STAGE = { x0 = -280, x1 = 400, z0 = -560, z1 = 180 } -- shaped land; past it plain ground, or sea
Layout.SEA_BED = -14
Layout.COAST = { west = -176, south = 80 }
Layout.PLAY = { x0 = -196, x1 = 200, z0 = -296, z1 = 100 } -- unseen walls stand here
Layout.SPAWNS = { V(-146, 0, -250), V(52, 0, -254), V(124, 0, -250) } -- behind the ridge, one to a lane
Layout.GAPS = { 6, 122 } -- where the ridge lets them through; the beach goes round its west end
Layout.LANES = { Beach = V(-112, 0, -96), Crash = V(-14, 0, -96), Gully = V(114, 0, -96) } -- a point in the middle of each
-- Where the enemy's dropship sets down (55 studs long, 28 wide): level and empty, one to a lane, in sight of the way home.
Layout.FIELDS = { V(-120, 0, -146), V(12, 0, -152), V(126, 0, -146) }
-- And two at your side and your back, for later in a mission (owner, 2026-12-24): { where, degrees it faces to look home, name }.
Layout.FLANKS = { { V(130, 0, 5), 266, "the Cliffs" }, { V(-118, 0, 60), 118, "the Shore" } }
Layout.FIELD = V(34, 0, 44) -- half its width and length, an oval
-- The ways their tanks take, wide enough to pass and turn: level and empty all along. Each goes through its lane's field.
Layout.ROAD = 13 -- studs to each side
Layout.ROADS = {}
for i, road in (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("TankRoads")) :: any) do
	Layout.ROADS[i] = road.points
end
Layout.PORTALS = { V(-134, 0, -48), V(30, 0, -100), V(134, 0, -58), V(-96, 0, 32), V(104, 0, 30) }
-- The ways between two lanes: { middle, studs wide and deep }. MapBuild lays Limestone on them, and only them: you see a stony trail,
-- and troopers only take it when you are near (RobotSpawner), or every lane would empty into the Crash.
Layout.SHORTCUTS = { { V(-64, 0, -100), V(26, 0, 84) }, { V(68, 0, -140), V(20, 0, 32) } }
-- Where mortar rounds and the first landing's guns hit: { x, z, studs across }.
Layout.CRATERS = {
	{ 147, 35, 18 }, { 164, 55, 21 }, { -135, 68, 19 }, { -173, -228, 21 }, { -117, -2, 19 }, { -54, -232, 18 }, { 111, -3, 18 }, { -111, 67, 17 }, { -17, 57, 18 },
	{ -39, -41, 9 }, { 50, -108, 9 }, { 43, -135, 13 }, { -103, -97, 8 }, { -136, -189, 12 }, { -155, -210, 9 }, { 98, -104, 10 }, { 87, -192, 10 }, { -8, -128, 12 },
	{ -128, -227, 13 }, { -176, -54, 8 }, { -108, -64, 12 }, { 15, -119, 9 }, { 142, -180, 10 }, { -4, -88, 9 }, { -13, -70, 9 }, { -161, -51, 8 }, { 106, -62, 12 },
	{ 96, -42, 11 }, { -151, 21, 8 }, { -131, -18, 11 }, { -37, -133, 9 }, { 23, -187, 12 }, { -4, -211, 12 }, { -86, -34, 10 },
} :: { { number } }
-- What you find your way by (2026-12-26). Flat-topped rocks above the cliffs and out at sea: { x, z, studs across half, high }.
Layout.BUTTES = { { -104, -352, 32, 88 }, { 104, -344, 28, 82 }, { 222, -200, 22, 56 }, { 236, -84, 26, 62 }, { -16, -338, 36, 50 }, { 196, -290, 24, 96 } }
Layout.STACKS = { { -238, 84, 13, 32 }, { -218, 122, 8, 17 }, { -52, 152, 12, 27 }, { -28, 160, 7, 14 }, { 128, 146, 15, 36 }, { 158, 160, 8, 18 } }
Layout.SPIRE = V(-16, 0, -338) -- theirs, on the fifth of the buttes: straight north of where you land, in sight from every lane
-- Wind-cut pillars on top of the cliffs and out in the shallows, where nobody can go: { x, z, turn, scale }.
Layout.PILLARS = {
	{ -72, -318, 20, 1.15 }, { -48, -306, 140, 0.7 }, { 46, -316, 75, 1.3 }, { 74, -304, 200, 0.8 }, { 146, -312, 310, 1.05 }, { 214, -146, 40, 1.1 }, { 222, -118, 250, 0.65 }, { 218, -34, 160, 1.25 }, { 216, 52, 15, 0.8 },
	{ -226, 22, 95, 0.95 }, { -238, 44, 280, 0.6 }, { -96, 132, 60, 0.8 }, { 38, 138, 330, 1.05 }, { 62, 150, 120, 0.6 },
} :: { { number } }
Layout.ARCH = { mid = V(68, 0, -140), half = 22, top = 23, thick = 5 } -- a rock arch over the pass between Crash and Gully
Layout.RIDGE = -212 -- how far north it runs
local RIDGE, RIDGE_WEST, CLIFF = Layout.RIDGE, -122, 170

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function wave(x: number, z: number, size: number, seed: number): number -- about -0.5 to 0.5
	return math.clamp(math.noise(x / size, seed, z / size), -0.7, 0.7)
end

-- Studs inland. Below 0 is under water.
function Layout.inland(x: number, z: number): number
	local west = x - (Layout.COAST.west + 11 * math.sin(z / 34) + 16 * wave(z, 3, 70, 1.3))
	local south = Layout.COAST.south + 6 * math.sin(x / 29) + 8 * wave(x, 5, 60, 2.7) - z
	local round = math.max(44 - math.abs(west - south), 0) / 44 -- a bay, not a corner
	return math.min(west, south) - round * round * 11
end

-- Studs from the edge of the nearest landing field or tank road. Below 0: on it.
function Layout.fromWay(x: number, z: number): number
	local best = math.huge
	for _, f in Layout.FIELDS do
		local u, w = (x - f.X) / Layout.FIELD.X, (z - f.Z) / Layout.FIELD.Z
		best = math.min(best, (math.sqrt(u * u + w * w) - 1) * Layout.FIELD.X)
	end
	for _, road in Layout.ROADS do
		for i = 1, #road - 1 do
			local a, bx, bz = road[i], road[i + 1].X - road[i].X, road[i + 1].Z - road[i].Z
			local t = math.clamp(((x - a.X) * bx + (z - a.Z) * bz) / (bx * bx + bz * bz), 0, 1)
			best = math.min(best, math.sqrt((x - a.X - bx * t) ^ 2 + (z - a.Z - bz * t) ^ 2) - Layout.ROAD)
		end
	end
	return best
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
	Barricade = { size = V(8, 3.3, 1.9), cover = true, mound = 0.8 }, -- earth has blown up against them
	Wall = { size = V(10, 7.4, 3), cover = true, mound = 1 },
	Crate = { size = V(5, 4.6, 5), cover = true },
	Pod = { size = V(12.4, 5.6, 6.8), cover = true, mound = 1.5 }, -- one of our own, on its side
	Upright = { size = V(7.6, 9, 7.6), cover = true, mound = 2.4 }, -- and one that stuck where it hit
	RockA = { size = V(12, 7, 10), cover = true, rock = true },
	RockB = { size = V(20, 13, 15), cover = true, rock = true },
	RockC = { size = V(9, 4.2, 7), cover = true, rock = true },
	Trap = { size = V(5.4, 4.4, 5.4) }, -- you can see through it
	Tank = { size = V(18, 4.2, 9.6), cover = true }, -- one of theirs, burnt out, its turret gone
	TankTurret = { size = V(8.6, 2.6, 6.6), cover = true }, -- and what flew off one
} :: { [string]: { size: Vector3, cover: boolean?, rock: boolean?, mound: number? } }

-- { piece, x, z, turn in degrees }
Layout.PLACED = {
	-- home: a low line facing the three ways in, something at your back
	{ "Barricade", -24, -34, 16 }, { "Barricade", 2, -39, -3 }, { "Barricade", 27, -33, -18 }, { "Upright", -47, -12, 200 }, { "Barricade", 46, -14, -72 }, { "Crate", -35, 16, 24 }, { "Crate", 40, 24, 50 },
	{ "Pod", -6, 33, 6 },
	-- the Beach: low things far apart, the sea on one side
	{ "Barricade", -119, -199, 7 }, { "Barricade", -77, -136, 200 }, { "Barricade", -136, -73, 303 }, { "Barricade", -116, -45, 34 }, { "Barricade", -83, -17, 55 }, { "Crate", -84, -164, 101 }, { "Pod", -160, -64, 283 },
	{ "RockA", -91, -188, 53 }, { "RockC", -160, -122, 57 }, { "RockC", -79, -112, 169 }, { "Tank", -150, -25, 124 }, { "TankTurret", -154, -98, 300 }, { "Trap", -159, -176, 171 }, { "Trap", -183, -95, 168 },
	{ "Trap", -171, -87, 89 }, { "Trap", -183, -77, 268 }, { "Trap", -172, -45, 192 }, { "Upright", -82, -90, 316 }, { "Wall", -107, -19, 60 },
	-- the Crash: dead pods, rocks and a wreck to go round
	{ "Barricade", -14, -199, 67 }, { "Barricade", -23, -51, 88 }, { "Barricade", 52, -48, 261 }, { "Crate", 54, -169, 44 }, { "Crate", 19, -47, 125 }, { "Pod", 51, -190, 248 }, { "Pod", -36, -180, 319 },
	{ "RockB", -40, -113, 21 }, { "RockB", -39, -81, 6 }, { "RockC", 13, -83, 28 }, { "Tank", -40, -154, 43 }, { "Tank", 32, -64, 222 }, { "TankTurret", -49, -52, 201 }, { "Upright", 57, -137, 239 },
	{ "Wall", 46, -119, 190 }, { "Wall", 51, -83, 93 },
	-- the Gully: tall things, close together
	{ "Barricade", 87, -92, 57 }, { "Barricade", 91, -27, 174 }, { "Crate", 166, -141, 283 }, { "Crate", 133, -82, 15 }, { "RockA", 87, -174, 204 }, { "RockA", 110, -28, 356 }, { "RockB", 163, -185, 309 },
	{ "RockC", 151, -25, 310 }, { "Tank", 154, -47, 87 }, { "TankTurret", 156, -97, 34 }, { "Upright", 160, -67, 102 }, { "Wall", 79, -143, 6 }, { "Wall", 83, -118, 41 }, { "Wall", 117, -48, 275 },
	{ "Wall", 133, -24, 110 },
	-- behind home, and the shore
	{ "Barricade", -63, 5, 120 }, { "Barricade", -140, 16, 331 }, { "Barricade", -116, 30, 68 }, { "Barricade", 119, 42, 312 }, { "Barricade", 48, 52, 150 }, { "Crate", -153, 2, 234 }, { "Crate", 58, 25, 0 },
	{ "RockA", 140, 55, 192 }, { "RockA", -86, 61, 305 }, { "RockB", -65, 35, 8 }, { "RockC", 141, 7, 107 }, { "RockC", -145, 51, 341 }, { "Tank", -46, 61, 283 }, { "Trap", 74, 59, 221 },
	{ "Trap", 30, 63, 51 }, { "Trap", 115, 64, 49 }, { "Trap", 9, 65, 321 }, { "Trap", 58, 66, 66 }, { "Trap", -5, 73, 31 }, { "Trap", -71, 75, 29 }, { "Wall", -86, 14, 205 },
	{ "Wall", 95, 58, 227 },
	-- the Lookout
	{ "Barricade", -64, -98, 90 }, { "Barricade", -63, -118, 78 },
} :: { { any } }

-- Who fell here: { "Soldier" (ours) or "Trooper" (theirs), x, z, turn }. They lie by what they fought from.
Layout.FALLEN = {
	{ "Soldier", 163, -97, 259 }, { "Trooper", 53, -123, 115 }, { "Soldier", 85, -164, 201 }, { "Trooper", 117, -38, 8 }, { "Soldier", -91, 23, 26 }, { "Trooper", -143, -99, 24 },
	{ "Soldier", 142, -82, 92 }, { "Trooper", 172, -142, 197 }, { "Soldier", 56, -130, 1 }, { "Trooper", -116, -23, 35 }, { "Soldier", -50, -72, 222 }, { "Trooper", -60, -1, 245 },
	{ "Soldier", -72, -110, 316 }, { "Trooper", 90, -123, 6 }, { "Soldier", 70, -138, 124 }, { "Trooper", 142, -3, 326 }, { "Soldier", 124, 49, 263 }, { "Trooper", -72, -141, 85 },
} :: { { any } }
-- The carrier that brought the first landing (Long Watch's sister), broken in two on a sandbank off the beach. Out of reach, always in sight.
-- { piece, where its middle came to rest, pitch, yaw, roll in degrees }. A piece's own front is -Z.
Layout.SHOAL = { x0 = -680, x1 = -280, z0 = -560, z1 = -80 }
Layout.WRECK = {
	{ "Stern", V(-398, 38, -318), 9, 203, -13 },
	{ "Bow", V(-414, 27, -166), -14, 104, 11 },
	{ "Bell", V(-338, 17, -214), 14, 22, 20 },
	{ "Slab", V(-352, 11, -262), 24, 30, 12 },
	{ "Slab", V(-330, 9, -300), -30, 140, 34 },
	{ "Slab", V(-372, 13, -190), 62, 250, 8 },
} :: { { any } }

-- The carrier's bones in the shallows off the Beach, one behind the other: { middle, pitch, yaw, roll, scale }. And its skin, blown inland
-- against the rock walls: { middle, pitch, yaw, roll }.
Layout.BONES = {
	{ V(-214, 5, -148), 6, 72, 4, 1 }, { V(-209, 4, -128), -7, 80, -5, 0.94 }, { V(-206, 1, -106), 12, 88, 8, 0.86 }, { V(-208, -3, -84), 20, 96, -12, 0.78 },
} :: { { any } }
Layout.SKIN = { { V(60, 9, -100), 62, 82, 6 }, { V(178, 14, -118), 58, 268, -10 }, { V(-58, 9, -176), 56, 250, 8 }, { V(-196, 1, -30), 14, 40, 24 } } :: { { any } }

local function rocks(x: number, z: number): number
	local top = 0
	for _, p in Layout.PLACED do
		local piece = Layout.PIECES[p[1]]
		if (piece.rock or piece.mound) and math.abs(x - p[2]) < 16 and math.abs(z - p[3]) < 16 then
			local a, dx, dz = math.rad(p[4]), x - p[2], z - p[3]
			local u, w = (dx * math.cos(a) - dz * math.sin(a)) / piece.size.X, (dx * math.sin(a) + dz * math.cos(a)) / piece.size.Z
			local out = 2 * math.sqrt(u * u + w * w) + 0.3 * wave(x, z, 11, 13)
			top = math.max(top, if piece.mound then piece.mound * (1 - smooth(0.7, if piece.mound > 1.2 then 1.9 else 1.45, out)) else piece.size.Y * (1 + 0.3 * wave(x, z, 14, 17)) * (1 - smooth(0.5, 1.15, out)))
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
	return 6.5 * (1 - smooth(6.5, 10.5, math.abs(x + 64 - 2 * wave(z, 2, 20, 8)))) * smooth(-140, -120, z) * (1 - smooth(-80, -60, z))
end

-- Layers of rock: flat ledges, steep steps between them.
local function strata(h: number, x: number, z: number): number
	local step = 12
	local k = h / step + 0.35 * wave(x, z, 60, 31)
	return math.max(0, (math.floor(k) + smooth(0.3, 0.85, k % 1) - 0.35 * wave(x, z, 60, 31)) * step) * smooth(0, 8, h)
end

-- A flat-topped rock, broken at the edge.
local function butte(x: number, z: number, b: { number }): number
	local out = math.sqrt((x - b[1]) ^ 2 + (z - b[2]) ^ 2) + b[3] * (0.5 * wave(x, z, b[3] * 0.9, b[1]) + 0.2 * wave(x, z, 9, b[2]))
	if out > b[3] * 1.5 then
		return 0
	end
	return b[4] * (0.62 * (1 - smooth(b[3] * 0.5, b[3] * 0.72, out)) + 0.38 * (1 - smooth(b[3] * 0.85, b[3] * 1.35, out))) + 3 * wave(x, z, 12, 5)
end

-- How far a hit has thrown the ground up or dug it out here, and how close to one's middle this is: 0 at its rim, 1 in it.
function Layout.crater(x: number, z: number): (number, number)
	local dig, deep = 0, 0
	for _, c in Layout.CRATERS do
		local half = c[3] / 2
		if math.abs(x - c[1]) < half * 2 and math.abs(z - c[2]) < half * 2 then
			local u = math.sqrt((x - c[1]) ^ 2 + (z - c[2]) ^ 2) / half + 0.22 * wave(x, z, 7, c[1])
			local bowl = -(0.9 + 0.2 * half) * (1 - smooth(0.25, 1, u))
			local rim = (0.35 + 0.075 * half) * smooth(0.7, 1.05, u) * (1 - smooth(1.05, 1.7, u))
			dig, deep = dig + bowl + rim, math.max(deep, 1 - u)
		end
	end
	return dig, deep
end

-- The sandbank: dunes that run out into the sea on every side, drifted up against the wreck.
function Layout.shoal(x: number, z: number): number
	local out = math.sqrt(((x + 468) / 184) ^ 2 + ((z + 296) / 232) ^ 2) + 0.16 * wave(x, z, 70, 4) + 0.05 * wave(x, z, 22, 8)
	local h = 7 + 8 * wave(x + z * 0.5, z, 58, 21) + 2.5 * wave(x, z, 24, 23)
	for _, w in Layout.WRECK do
		local big = if w[1] == "Slab" then 14 elseif w[1] == "Bell" then 26 else 92
		h += big * 0.13 * (1 - smooth(0.2, 1, math.sqrt((x - w[2].X - big * 0.3) ^ 2 + (z - w[2].Z) ^ 2) / big))
	end
	return Layout.SEA_BED + (h - Layout.SEA_BED) * (1 - smooth(0.74, 1.1, out))
end

-- bare: without the rocks
function Layout.height(x: number, z: number, bare: boolean?): number
	local d = Layout.inland(x, z)
	local calm = math.huge -- studs from the nearest landing spot's edge
	for _, side in { -12, 12 } do
		calm = math.min(calm, V(x - side, 0, z - Layout.HOME.Z).Magnitude - Layout.CLEAR)
	end
	local rough = smooth(0, 22, calm) * (0.3 + 0.7 * smooth(-4, 12, Layout.fromWay(x, z)))
	local h = 2 + rough * (2.6 * wave(x, z, 34, 7.1) + 1.1 * wave(x, z, 13, 9.4))
	h = if d < 26 then math.max(Layout.SEA_BED, 0.3 + (h - 0.3) * smooth(0, 26, d) + math.min(0, d) * 0.22) else h
	-- the ridge, open at the gaps and at the beach
	local open = 1
	for _, gap in Layout.GAPS do
		open = math.min(open, smooth(7, 16 + 12 * wave(gap, z, 25, 1), math.abs(x + 12 * wave(z, gap, 24, 5) - gap)))
	end
	local across = z - RIDGE - 24 * wave(x, 2, 52, 4.2) - 7 * wave(x, 6, 15, 2.4)
	local ridge = (14 + 13 * wave(x, z, 24, 11)) * (1 - smooth(4, if across > 0 then 15 else 20, math.abs(across))) * open * smooth(RIDGE_WEST, RIDGE_WEST + 20, x) * smooth(-2, 10, Layout.fromWay(x, z))
	-- cliffs: east, and closing the north
	local east = smooth(0, 13, x - CLIFF - 26 * wave(z, 4, 44, 6.6) - 9 * wave(z, 7, 14, 1.6)) * (30 + 24 * wave(x, z, 44, 3.9)) * (1 - 0.45 * math.exp(-((z - 18) / 42) ^ 2)) * smooth(-6, 22, d) -- lower where ships come in to the Cliffs
	local north = smooth(0, 15, -270 - z + 26 * wave(x, 8, 48, 8.8) + 9 * wave(x, 3, 15, 4.8)) * (40 + 30 * wave(x, z, 46, 2.2)) * smooth(-6, 22, d)
	-- and far mountains behind both, a second line against the sky
	local back = math.max(smooth(0, 90, -400 - z + 40 * wave(x, 9, 70, 3.3)), 0.68 * smooth(0, 80, x - 290 - 40 * wave(z, 9, 70, 4.4)))
	local range = back * (96 + 120 * wave(x, z, 105, 6.1) + 34 * wave(x, z, 37, 1.9)) * smooth(-6, 40, d)
	local cliffs = strata(math.max(east, north), x, z)
	for _, b in Layout.BUTTES do
		cliffs = math.max(cliffs, butte(x, z, b))
	end
	if d < 0 then
		for _, b in Layout.STACKS do
			local rock = butte(x, z, b)
			cliffs = if rock > 1 then math.max(cliffs, rock - h) else cliffs
		end
	end
	cliffs = math.max(cliffs, range)
	local walls = math.max(wall(x, z, -64, 12, -206, -148, 14), lookout(x, z), wall(x, z, 68, 12, -206, -66, 14, -140), wall(x, z, 74, 11, -290, -212, 14)) -- the last parts two spawns
	walls *= smooth(-2, 8, Layout.fromWay(x, z))
	local dig = Layout.crater(x, z)
	return h + math.max(ridge, cliffs, walls, if bare then 0 else rocks(x, z)) + dig
end

return Layout
