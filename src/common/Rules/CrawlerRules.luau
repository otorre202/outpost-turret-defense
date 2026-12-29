--!strict
-- The crawler: the enemy's walking machine, three legs round a low armored body, about six minutes in. It crawls down a tank's road, spits
-- shells from its eye and slams a leg down on whoever is close. Bolts bounce off the armor; what glows is where it hurts: the eye, and a
-- reactor at each hip. Pure: numbers, its boxes, how the legs walk, and the two bones of a leg. Its front is -Z; the body's middle is the
-- origin. All numbers are first guesses.
local CrawlerRules = {}
local V = Vector3.new

CrawlerRules.HIGH = 7.6 -- studs from the ground to the middle of its body
CrawlerRules.SPEED, CrawlerRules.PUSH = 9, 8
CrawlerRules.TURN = 40 -- degrees a second
CrawlerRules.BACK = 40

CrawlerRules.ARMOR, CrawlerRules.WEAK, CrawlerRules.CORE = 0.15, 1, 1.3 -- a bolt's share: on the plates, in the eye, in a reactor
CrawlerRules.OPEN = 1.8 -- times that in the eye while it charges
CrawlerRules.ROCKET = 0.6 -- of what a rocket does to a tank
CrawlerRules.REACTOR = 0.13 -- of its full health: what each reactor takes before it blows
CrawlerRules.LOSS = 0.1 -- and what that costs it on top
CrawlerRules.REEL = 3 -- seconds it is down on its belly then
CrawlerRules.RAGE = 0.35 -- the health left when it hurries

CrawlerRules.RANGE = 130
CrawlerRules.CHARGE, CrawlerRules.EVERY = 1.5, 6.5
CrawlerRules.SHOTS, CrawlerRules.GAP, CrawlerRules.SPREAD = 3, 0.28, 7
CrawlerRules.SLAM = { near = 27, wind = 1.2, every = 4, radius = 11, damage = 38 }

function CrawlerRules.health(coop: number): number
	return 5000 * coop
end

-- ===== what can be hit, from the body's middle
CrawlerRules.HIPS = {} :: { Vector3 }
CrawlerRules.WAYS = { math.rad(-55), math.rad(55), math.rad(180) } -- left, right and back, turned from its front
for i, a in CrawlerRules.WAYS do
	CrawlerRules.HIPS[i] = V(math.sin(a) * 6.8, 0.6, -math.cos(a) * 6.8)
end
CrawlerRules.BOXES = {
	Body = { at = V(0, 0.4, 0), size = V(12.6, 5.8, 12.6) },
	Eye = { at = V(0, 0.2, -6.9), size = V(4.8, 4.2, 3) },
} :: { [string]: { at: Vector3, size: Vector3 } }
for i, hip in CrawlerRules.HIPS do
	CrawlerRules.BOXES["Core" .. i] = { at = hip * V(1.12, 1, 1.12) + V(0, 2.1, 0), size = V(4, 4, 4) }
end

-- Studs from a place to its armor, for a blast.
function CrawlerRules.away(body: CFrame, at: Vector3): number
	local box = CrawlerRules.BOXES.Body
	local p = body:PointToObjectSpace(at) - box.at
	return (p - p:Max(-box.size / 2):Min(box.size / 2)).Magnitude
end

function CrawlerRules.slam(away: number): number
	local s = CrawlerRules.SLAM
	return if away > s.radius then 0 else s.damage * (1 - 0.5 * away / s.radius)
end

-- ===== a leg: two bones, the knee always up and out
CrawlerRules.UPPER, CrawlerRules.LOWER = 12, 17
-- Where the knee and the foot are. up: which way the knee points. The foot comes short when it is too far away.
function CrawlerRules.leg(hip: Vector3, foot: Vector3, up: Vector3): (Vector3, Vector3)
	local a, b = CrawlerRules.UPPER, CrawlerRules.LOWER
	local to = foot - hip
	local d = math.clamp(to.Magnitude, b - a + 0.1, a + b - 0.1)
	local way = if to.Magnitude > 1e-3 then to.Unit else -up.Unit
	local along = (a * a + d * d - b * b) / (2 * d)
	local out = up - way * up:Dot(way)
	out = if out.Magnitude > 1e-3 then out.Unit else way:Cross(Vector3.xAxis).Unit
	return hip + way * along + out * math.sqrt(math.max(0, a * a - along * along)), hip + way * d
end

-- ===== walking: feet stay where they are until the body has left them behind, and only one is in the air at a time
CrawlerRules.STAND = 17.5 -- studs from the middle to a foot at rest
CrawlerRules.LEAVE = 2.6 -- how far off a foot may be before it steps
CrawlerRules.STEP, CrawlerRules.LIFT = 0.34, 5 -- seconds and studs
CrawlerRules.LEAD = 0.5 -- seconds ahead of the body it puts its foot
export type Leg = { foot: Vector3, from: Vector3, to: Vector3, u: number } -- u: 1 on the ground
export type Ground = (at: Vector3) -> Vector3

function CrawlerRules.home(body: CFrame, i: number, ground: Ground): Vector3
	local a = CrawlerRules.WAYS[i]
	return ground(body * V(math.sin(a) * CrawlerRules.STAND, 0, -math.cos(a) * CrawlerRules.STAND))
end

function CrawlerRules.legs(body: CFrame, ground: Ground): { Leg }
	local legs = {}
	for i = 1, 3 do
		local at = CrawlerRules.home(body, i, ground)
		legs[i] = { foot = at, from = at, to = at, u = 1 }
	end
	return legs
end

-- Sends a foot to a place. It goes up on the way.
function CrawlerRules.send(leg: Leg, to: Vector3)
	leg.from, leg.to, leg.u = leg.foot, to, 0
end

-- One frame. move: the body's speed. held: a leg that is busy (it slams). Returns the foot that came down.
function CrawlerRules.walk(legs: { Leg }, body: CFrame, move: Vector3, dt: number, ground: Ground, held: number?): number?
	local up, landed = false, nil
	for i, leg in legs do
		if leg.u < 1 and i ~= held then
			leg.u = math.min(1, leg.u + dt / CrawlerRules.STEP)
			local s = leg.u * leg.u * (3 - 2 * leg.u)
			leg.foot = leg.from:Lerp(leg.to, s) + V(0, CrawlerRules.LIFT * math.sin(math.pi * leg.u), 0)
			if leg.u == 1 then
				leg.foot, landed = leg.to, i
			end
		end
		up = up or leg.u < 1
	end
	if up or held then
		return landed
	end
	local worst, most = nil, CrawlerRules.LEAVE
	for i, leg in legs do
		local off = ((CrawlerRules.home(body, i, ground) + move * CrawlerRules.LEAD * 0.5 - leg.foot) * V(1, 0, 1)).Magnitude
		if off > most then
			worst, most = i, off
		end
	end
	if worst then
		CrawlerRules.send(legs[worst], CrawlerRules.home(body + move * CrawlerRules.LEAD, worst, ground))
	end
	return landed
end

return table.freeze(CrawlerRules)
