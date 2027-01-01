--!strict
-- The sword (owner, 2026-12-28): three cuts in a row, and it goes through troopers. Pure: who a cut reaches, what it does, where the
-- blade is, and the plane it cuts along, which is where the enemy comes apart. The server decides (server/Sword); every client draws it (Outpost/Sword).
-- Frames look along -Z. An angle round the body is 0 straight ahead, plus to the right.
local SwordRules = {}
local V = Vector3.new

SwordRules.REACH = 11 -- studs to the middle of the enemy
SwordRules.SCRAP = 9 -- and to a piece of one that lies there
SwordRules.WIDE = 65 -- degrees to either side
SwordRules.TALL = 7 -- studs up or down
SwordRules.EVERY = 0.3 -- seconds from one cut to the next
SwordRules.AFTER = 0.55 -- and after the third
SwordRules.CHAIN = 0.75 -- seconds in which the next one still belongs to the row
SwordRules.WIND = 0.045 -- seconds it goes back first
SwordRules.HIT = 0.12 -- seconds until the blade is in front of you
SwordRules.BITE = 0.055 -- seconds it sticks in what it hits
SwordRules.LONG = 0.42 -- seconds a cut takes, with its follow-through
SwordRules.LUNGE = 13 -- studs: an enemy this near pulls you to it
SwordRules.CLOSE = 5 -- studs: where that stops
SwordRules.HULL = 70 -- damage to a tank or the crawler

-- from, to: the angles it sweeps. roll: degrees the sweep is tilted, plus lifts the right side.
export type Cut = { from: number, to: number, roll: number }
SwordRules.CUTS = table.freeze({
	{ from = 115, to = -105, roll = 34 }, -- down from the right shoulder
	{ from = -110, to = 110, roll = -30 }, -- back across, down from the left: the two make an X
	{ from = 120, to = -55, roll = 84 }, -- straight down
}) :: { Cut }

-- What a cut takes, as a share of full health. An ordinary trooper is done with one.
function SwordRules.share(elite: boolean, jet: boolean, gold: boolean): number
	return if gold then 0.26 elseif elite then 0.4 elseif jet then 0.55 else 1
end

-- Which cut comes next. since: seconds from the last one.
function SwordRules.next(last: number, since: number): number
	return if last == 0 or since > SwordRules.CHAIN then 1 else last % #SwordRules.CUTS + 1
end
function SwordRules.rest(cut: number): number
	return if cut == #SwordRules.CUTS then SwordRules.AFTER else SwordRules.EVERY
end

function SwordRules.reaches(at: Vector3, look: Vector3, enemy: Vector3, slack: number?): boolean
	local to, flat = (enemy - at) * V(1, 0, 1), look * V(1, 0, 1)
	if to.Magnitude > SwordRules.REACH + (slack or 0) or math.abs(enemy.Y - at.Y) > SwordRules.TALL then
		return false
	end
	return to.Magnitude < 3 or flat.Magnitude < 0.01 or math.deg(flat:Angle(to)) <= SwordRules.WIDE
end

-- Across the plane a cut goes through, in the frame of whoever makes it.
function SwordRules.normal(cut: number): Vector3
	return CFrame.Angles(0, 0, math.rad(SwordRules.CUTS[cut].roll)).UpVector
end

-- How far the blade is through its sweep, s seconds in: back a little, faster and faster until it is in front of you, and it runs out.
function SwordRules.swept(s: number): number
	if s < SwordRules.WIND then
		return -0.07 * math.sin(math.clamp(s / SwordRules.WIND, 0, 1) * math.pi / 2)
	elseif s < SwordRules.HIT then
		return -0.07 + 0.57 * ((s - SwordRules.WIND) / (SwordRules.HIT - SwordRules.WIND)) ^ 1.8
	end
	local u, on = math.clamp((s - SwordRules.HIT) / 0.12, 0, 1), math.clamp((s - SwordRules.HIT - 0.05) / 0.25, 0, 1)
	return 0.5 + 0.42 * (1 - (1 - u) ^ 3) + 0.08 * on * on * (3 - 2 * on)
end

-- The time to draw a cut at that went into something: the blade sticks for a moment, and is that much later from then on.
function SwordRules.bitten(s: number): number
	local stuck = math.clamp(s - SwordRules.HIT, 0, SwordRules.BITE)
	return s - stuck * 0.8
end

-- The fist and the blade, from the middle of the chest: looking along the blade, its edge down. The hands go first and not as far; the
-- wrists bring the blade after them and past them. The arms are folded first, longest when it counts, and stay long after it. mine: as you see your own,
-- from a point in front of your eyes: the same cut, but the fists stay near that point, go wide rather than far, and the ends are cut short: both arms stay in the picture and out of the blade's way.
function SwordRules.hand(cut: number, s: number, mine: boolean?): CFrame
	local c = SwordRules.CUTS[cut]
	local short = if mine and cut < 3 then 0.78 else 1
	local a = math.rad(c.from + (c.to - c.from) * SwordRules.swept(s)) * short
	local gone = SwordRules.swept(s + 0.018)
	local arms = math.rad(c.from + (c.to - c.from) * gone) * short * (if cut == 3 and not mine then 0.8 else 0.6)
	if mine and cut == 3 then -- it stops with its point at the enemy's chest: any lower and your own fists hide it
		local stop = math.rad(17)
		a, arms = math.max(a, stop + 0.05 * (a - stop)), math.max(arms, 0.65 * arms)
	end
	local long = math.exp(-((s - SwordRules.HIT - 0.01) / 0.07) ^ 2)
	local way = V(math.sin(a), 0, -math.cos(a))
	local onward = V(math.cos(a), 0, math.sin(a)) * math.sign(c.to - c.from)
	local plane = CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(c.roll))
	local out = V(math.sin(arms), 0, -math.cos(arms))
	local fist = if mine then V(out.X * (if cut == 3 then 1 else 2), 0, out.Z) * ((if cut == 3 then 1.05 else 0.75) + 0.35 * long) else V(0.2, 0, -0.25) + out * ((if cut == 3 then 1.3 else 1.1) + 0.35 * gone + 0.2 * long)
	return plane * CFrame.fromMatrix(fist, (-onward):Cross(-way), -onward, -way)
end

-- What the body does for it, a moment before the arms. turn: of the chest, radians, plus to the right. lean: forward. foot: the one in
-- front, 1 right, -1 left. Drawn through a filter (Outpost/Blade), so one cut runs into the next.
function SwordRules.body(cut: number, s: number): (number, number, number)
	local c, p = SwordRules.CUTS[cut], SwordRules.swept(s + 0.045)
	if cut == 3 then
		return math.rad(8) * (1 - 2 * p), math.rad(-10 + 32 * p), 1
	end
	return math.rad(30) * (1 - 2 * p) * math.sign(c.from), math.rad(2 + 10 * p), math.sign(c.from)
end

-- Which side of a cut something is on: more than 0 is the side its normal points to.
function SwordRules.side(at: Vector3, on: Vector3, normal: Vector3): number
	return (at - on):Dot(normal)
end

return table.freeze(SwordRules)
