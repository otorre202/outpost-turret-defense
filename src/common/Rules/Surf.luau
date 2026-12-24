--!strict
-- The waves on the beachhead's shore: one rolls in, breaks, runs up the sand and slides back, then the next. Pure: the water's surface
-- at a place and a moment. Only looks; nobody swims in it. Client: Outpost/Surf.client.
-- Distances are studs inland of the waterline (below 0: out at sea).
local Surf = {}

Surf.EVERY = 8.5 -- seconds from one wave to the next
Surf.OUT = -34 -- where a wave first shows
Surf.HEIGHT = 1.9 -- studs, just before it breaks
Surf.REACH = 7.5 -- how far up the sand a middling wave runs
Surf.BREAK = 0.52 -- the share of its time when it reaches the sand
local BACK = 0.3 -- where the thin sheet ends once it has slid back: never short of the sand
local UP = 0.2 -- the share of its time it takes to run up

-- crest: where; tall: how high; edge: where the thin sheet on the sand ends; foam: how broken the crest is; wash: how white the sheet is;
-- wet: up to where the sand still shines from it; damp: how much. The last four but `wet`: 0 to 1.
export type Wave = { crest: number, tall: number, edge: number, foam: number, wash: number, wet: number, damp: number }

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- along: studs along the shore. A wave never lands everywhere at once, nor runs up as far everywhere.
function Surf.wave(now: number, along: number): Wave
	local beat = now / Surf.EVERY + 0.35 * math.noise(along / 95, 1.7) + 0.09 * math.noise(along / 23, 6.1)
	local n, u = math.floor(beat), beat % 1
	local crest = Surf.OUT * (1 - (u / Surf.BREAK) ^ 1.15)
	local tall = Surf.HEIGHT * smooth(0, 0.4, u) * (1 - smooth(Surf.BREAK - 0.06, Surf.BREAK + 0.05, u))
	-- the sheet: thrown up by this wave, or still sliding back from the one before
	local v = (u - Surf.BREAK) % 1
	local of = if u >= Surf.BREAK then n else n - 1
	local reach = Surf.REACH * (1 + 0.55 * math.noise(of * 0.73, 3.1) + 0.5 * math.noise(along / 17, of * 1.31))
	local edge = if v < UP then BACK + (reach - BACK) * math.sin(math.pi / 2 * v / UP) else reach + (BACK - reach) * ((v - UP) / (1 - UP)) ^ 1.7
	return { crest = crest, tall = tall, edge = edge, foam = smooth(0.3, Surf.BREAK - 0.05, u) * (1 - smooth(Surf.BREAK, 0.8, u)), wash = 1 - smooth(UP * 0.8, 0.75, v), wet = if v < UP then edge else math.max(reach, edge), damp = 1 - smooth(UP, 1, v) }
end

-- The sea's surface over deep water at a place `d` studs inland: steep in front of the crest, long behind it.
function Surf.sea(w: Wave, d: number): number
	local x = d - w.crest
	return w.tall * math.exp(-(if x > 0 then (x / 2.6) ^ 2 else (x / 7.5) ^ 2)) * smooth(Surf.OUT, Surf.OUT + 8, d)
end

-- How white it is there: a cap on a tall crest, all of it once it breaks, and what it leaves behind.
function Surf.white(w: Wave, d: number): number
	local x = d - w.crest
	local cap = 0.7 * smooth(0.55, 0.95, w.tall / Surf.HEIGHT) * math.exp(-(x / 1.3) ^ 2)
	return math.max(cap, w.foam * math.exp(-(if x > 0 then (x / 2.4) ^ 2 else (x / 7) ^ 2)))
end

-- The sand's height d studs inland. shore: an entry of Config/Shoreline.
function Surf.sand(shore: { number }, d: number): number
	local at = math.clamp((d + 4) / 2, 0, 8.999)
	local i = math.floor(at)
	local a = shore[5 + i]
	return a + (shore[6 + i] - a) * (at - i)
end

return Surf
