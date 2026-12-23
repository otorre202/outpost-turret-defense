--!strict
-- Capsule drop rules (spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md).
-- Pure: no services, so the server, the client and the tests share one source of truth.
local DropRules = {}

export type Kind = "full" | "short"
export type Reason = "join" | "restart"

-- Board and transfer before flight story zero. Observer, crater and watchdog share this clock.
DropRules.BOARD = 6.5
DropRules.DURATION = table.freeze({ full = DropRules.BOARD + 16, short = 3 })
-- Hard limit: control comes back by then, whatever fails on the client.
DropRules.MAX_WAIT = 28
-- Seconds from drop start to the slam (story time 9.8 in the full drop); the server digs the crater then.
DropRules.IMPACT = table.freeze({ full = DropRules.BOARD + 9.8, short = 0.5 })

-- Slow motion: every shot is placed in story time; real time maps to it through these
-- {real, story} knots (linear between). Full: the pod hits at full speed, then the slam
-- plays at 0.35x from the moment of contact; the hatch eject plays at 0.5x.
local SLAM_END = DropRules.IMPACT.full + 0.45 / 0.35
local KNOTS: { [string]: { { number } } } = {
	full = { { 0, -DropRules.BOARD }, { DropRules.IMPACT.full, 9.8 }, { SLAM_END, 10.25 }, { SLAM_END + 0.75, 11 }, { SLAM_END + 0.75 + 0.8, 11.4 }, { DropRules.DURATION.full, DropRules.DURATION.full - (SLAM_END + 0.75 + 0.8) + 11.4 } },
	short = { { 0, 0 }, { 3, 3 } },
}

-- Speed changes ease over this many real seconds either side of a knot. Contact is the exception: that one is a hit.
local EASE = 0.14

local function clock(kind: string, t: number): (number, number)
	local k = KNOTS[kind] or KNOTS.short
	if t <= 0 then
		return k[1][2], 1
	end
	local function speed(i: number): number
		return if i < #k then (k[i + 1][2] - k[i][2]) / (k[i + 1][1] - k[i][1]) else 1
	end
	for i = 1, #k - 1 do
		local a, b = k[i], k[i + 1]
		if t <= b[1] then
			local v = speed(i)
			local s = a[2] + (t - a[1]) * v
			if i < #k - 1 and b[1] ~= DropRules.IMPACT.full and t > b[1] - EASE then -- the first half of the bend after this
				local x = t - (b[1] - EASE)
				return s + (speed(i + 1) - v) * x * x / (4 * EASE), v + (speed(i + 1) - v) * x / (2 * EASE)
			elseif i > 1 and a[1] ~= DropRules.IMPACT.full and t < a[1] + EASE then -- the second half of the one before
				local x, u = t - (a[1] - EASE), speed(i - 1)
				return a[2] - EASE * u + u * x + (v - u) * x * x / (4 * EASE), u + (v - u) * x / (2 * EASE)
			end
			return s, v
		end
	end
	local last = k[#k]
	return last[2] + (t - last[1]), 1
end

function DropRules.storyTime(kind: string, t: number): number
	local s = clock(kind, t)
	return s
end

function DropRules.storySpeed(kind: string, t: number): number
	local _, speed = clock(kind, t)
	return speed
end

export type TerrainEdit = { pos: Vector3, radius: number, fill: boolean }

-- Crater at a landing spot (ground level at center.Y): a ring of dirt piles, open toward
-- `front` (the soldier's exit and the ground camera), then a 6-stud dish 1.5 deep. Order matters.
function DropRules.crater(center: Vector3, front: Vector3): { TerrainEdit }
	local edits: { TerrainEdit } = {}
	local flat = Vector3.new(front.X, 0, front.Z).Unit
	for i = 0, 11 do
		local a = math.rad(i * 30)
		local dir = flat * math.cos(a) + flat:Cross(Vector3.yAxis) * math.sin(a)
		if dir:Dot(flat) < 0.77 then -- skip the front opening (about +-40 degrees)
			table.insert(edits, { pos = center + dir * 9 - Vector3.yAxis * 0.5, radius = 2.3, fill = true })
		end
	end
	local depth, radius = 1.5, 6
	local r = (radius * radius + depth * depth) / (2 * depth)
	table.insert(edits, { pos = center + Vector3.yAxis * (r - depth), radius = r, fill = false })
	return edits
end

-- First drop ever is always full. After that, joining a mission under way, or deploying again, is short.
function DropRules.kind(seenIntro: boolean, reason: Reason, phase: string): Kind
	if not seenIntro then
		return "full"
	end
	if reason == "restart" or phase == "OnPlanet" or phase == "Extracting" then
		return "short"
	end
	return "full"
end

-- Only the very first drop must be watched.
function DropRules.canSkip(seenIntro: boolean): boolean
	return seenIntro
end

-- Lowest free landing spot; wraps to 1 when every spot is taken (or none exist).
function DropRules.landingIndex(taken: { [number]: boolean }, count: number): number
	for i = 1, count do
		if not taken[i] then
			return i
		end
	end
	return 1
end

-- Seconds the order-th pod waits before launching with the group (chance: 0-1, rolled by the
-- server), so two pods never fall in step.
function DropRules.launchDelay(order: number, chance: number): number
	return (order - 1) * (1.2 + 0.8 * chance)
end

export type Variation = { side: number, roll: number, phase: number }

-- How a partner's pod comes in: studs off to one side at the top of the fall, radians of roll it
-- works off, and where its buffeting starts. Seeded by the drop's start time, which every client gets.
function DropRules.variation(seed: number): Variation
	local rng = Random.new(math.floor(seed * 1000))
	local function sign(): number
		return if rng:NextNumber() < 0.5 then -1 else 1
	end
	return { side = sign() * rng:NextNumber(40, 90), roll = sign() * rng:NextNumber(0.6, 1.6), phase = rng:NextNumber(0, 2 * math.pi) }
end

return table.freeze(DropRules)
