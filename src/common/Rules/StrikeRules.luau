--!strict
-- The two air strikes. A Guardian comes in from the sea, low over our heads, does one thing and is gone: the strafing run like an A-10
-- (owner, 2026-12-24), and the bombing run. Each is bought once and kept. Nobody draws a line: it takes the one with the most enemies on it.
-- Its path and its hits follow from seconds since it showed up, so the server and every client agree. Pure. All numbers are first guesses.
local Cine = require(script.Parent:WaitForChild("Cine"))

local StrikeRules = {}
local V = Vector3.new
local FROM = -900 -- studs before the spot, where it shows up

export type Kind = {
	word: string, wait: string, every: number, -- wait: the player attribute that says when; every: mission seconds between two
	speed: number, total: number, path: Cine.Track,
	count: number, first: number, beat: number, long: number, aside: number, -- its hits: how many, when, over how many studs, and how far to the sides
	fly: number, -- seconds from the craft to the ground
	radius: number, damage: number, tank: number, rounds: number, -- to troopers, to a tank, and to a dropship on the ground in RL-04 rounds
	unlock: { points: number, xenite: number }, -- its price, once
}

-- keys: studs along (0 is over the spot), height, studs to the right.
local function path(speed: number, keys: { { number } }): (Cine.Track, number)
	local list = {}
	for i, k in keys do
		list[i] = { (k[1] - FROM) / speed, V(k[3], k[2], -k[1]) }
	end
	return Cine.track(list :: any), list[#list][1] :: number
end

-- A shallow dive with the gun on the ground ahead, then up and away in a turn.
local dive, dived = path(190, { { FROM, 230, 0 }, { -548, 150, 0 }, { -244, 82, 0 }, { -60, 58, 0 }, { 150, 95, 10 }, { 500, 210, 90 }, { 1100, 420, 420 } })
-- Level and slower while the bombs leave, then the other way.
local level, passed = path(150, { { FROM, 175, 0 }, { -500, 95, 0 }, { -300, 66, 0 }, { 120, 66, 0 }, { 450, 130, -20 }, { 1000, 330, -260 } })
StrikeRules.G = 60 -- on a bomb

StrikeRules.KINDS = table.freeze({
	Strafe = table.freeze({
		word = "Strafing run", wait = "StrafeWait", every = 120, speed = 190, total = dived, path = dive,
		count = 30, first = 2.3, beat = 0.055, long = 84, aside = 5, fly = 0.4,
		radius = 8, damage = 70, tank = 90, rounds = 0.2,
		unlock = table.freeze({ points = 800, xenite = 0 }),
	}),
	Bomb = table.freeze({
		word = "Bombing run", wait = "BombWait", every = 240, speed = 150, total = passed, path = level,
		count = 8, first = (-50 - FROM) / 150, beat = 100 / 7 / 150, long = 100, aside = 6, fly = math.sqrt(2 * 66 / StrikeRules.G),
		radius = 17, damage = 260, tank = 350, rounds = 1,
		unlock = table.freeze({ points = 1500, xenite = 3 }), -- owner, 2026-12-24
	}),
}) :: { [string]: Kind }
StrikeRules.CALL = 2 -- seconds from the call until it shows up. Only then it picks its line.
StrikeRules.AREA = 175 -- studs from the middle of the map: it leaves those further out alone

-- Everything below is seen from the spot: up is up, and it flies toward -Z.
function StrikeRules.frame(spot: Vector3, way: number): CFrame
	return CFrame.new(spot) * CFrame.Angles(0, way, 0)
end

-- When hit k lands, and where.
function StrikeRules.when(kind: Kind, k: number): number
	return kind.first + (k - 1) * kind.beat
end
function StrikeRules.where(kind: Kind, k: number): Vector3
	return V(kind.aside * math.sin(k * 2.4), 0, kind.long / 2 - kind.long * (k - 1) / (kind.count - 1))
end

function StrikeRules.firing(kind: Kind, t: number): boolean
	return t >= kind.first - kind.fly and t <= StrikeRules.when(kind, kind.count) - kind.fly
end

-- How it stands in the air: nose the way it goes, or on what it is shooting at; it leans into its turn.
function StrikeRules.pose(name: string, t: number): CFrame
	local kind = StrikeRules.KINDS[name]
	local at = kind.path(t)
	local way = kind.path(t + 0.05) - kind.path(t - 0.05)
	way = if way.Magnitude > 0.01 then way.Unit else V(0, 0, -1)
	if name == "Strafe" then
		local from, to = kind.first - kind.fly, StrikeRules.when(kind, kind.count) - kind.fly
		local held = Cine.smooth(from - 0.6, from, t) * (1 - Cine.smooth(to, to + 0.5, t))
		local on = StrikeRules.where(kind, math.clamp((t - from) / kind.beat + 1, 1, kind.count)) * V(0, 1, 1)
		way = way:Lerp((on - at).Unit, held).Unit
	end
	local turn = kind.path(t + 0.4) + kind.path(t - 0.4) - 2 * at -- where it is being pushed
	return CFrame.lookAlong(at, way) * CFrame.Angles(0, 0, math.clamp(-turn.X * 0.09, -0.9, 0.9))
end

-- The line with the most on it: marks are enemies, keep are our own people, whom it doesn't hurt but had better not fly at.
function StrikeRules.best(kind: Kind, marks: { { at: Vector3, worth: number } }, keep: { Vector3 }): (Vector3?, number)
	local spot: Vector3?, way, most = nil, 0, -math.huge
	local half = kind.radius + kind.aside * 0.5
	for _, mark in marks do
		if (mark.at * V(1, 0, 1)).Magnitude > StrikeRules.AREA then
			continue
		end
		for turn = -60, 60, 15 do -- it always comes from the sea
			local frame = StrikeRules.frame(mark.at, math.rad(turn))
			local function on(at: Vector3): number -- 1 in the middle of the line, less toward its sides, 0 off it
				local p = frame:PointToObjectSpace(at)
				return if math.abs(p.X) <= half and math.abs(p.Z) <= kind.long / 2 + 2 then 1 - 0.4 * math.abs(p.X) / half else 0
			end
			local sum = -math.abs(turn) * 0.001
			for _, other in marks do
				sum += on(other.at) * other.worth
			end
			for _, at in keep do
				sum -= on(at) * 6
			end
			if sum > most then
				spot, way, most = mark.at, math.rad(turn), sum
			end
		end
	end
	return spot, way
end

return table.freeze(StrikeRules)
