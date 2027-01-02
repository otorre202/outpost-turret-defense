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
SwordRules.CHAIN = 0.75 -- seconds in which the next one still belongs to the row
SwordRules.LUNGE = 13 -- studs: an enemy this near pulls you to it
SwordRules.CLOSE = 5 -- studs: where that stops
SwordRules.HULL = 70 -- damage to a tank or the crawler

-- from, to: the angles it sweeps. roll: degrees the sweep is tilted, plus lifts the right side. Then seconds: it goes back until wind, the
-- blade is in front of you at hit, all of it takes long, the next one can start after rest, and bite is how long it sticks in what it hits.
-- Where one ends the next begins: low left, up to the right, and down with everything.
export type Cut = { from: number, to: number, roll: number, wind: number, hit: number, long: number, rest: number, bite: number }
SwordRules.CUTS = table.freeze({
	{ from = 115, to = -105, roll = 34, wind = 0.06, hit = 0.14, long = 0.46, rest = 0.32, bite = 0.06 }, -- down from the right shoulder
	{ from = -110, to = 110, roll = 14, wind = 0.05, hit = 0.13, long = 0.46, rest = 0.32, bite = 0.06 }, -- back across, and up
	{ from = 120, to = -55, roll = 64, wind = 0.11, hit = 0.2, long = 0.62, rest = 0.6, bite = 0.1 }, -- the heavy one, from above
}) :: { Cut }
-- The same as you see your own, from your eyes: the blade's angles, the arms' (they swing from the shoulder, so the fists cross the whole
-- picture), and how far the cut is tipped up: it crosses the picture instead of pointing away from you.
local OWN = {
	{ from = 84, to = -85, armsFrom = 40, armsTo = -46, tip = 36 },
	{ from = -92, to = 92, armsFrom = -46, armsTo = 48, tip = 36 },
	{ from = 102, to = -30, armsFrom = 56, armsTo = -20, tip = 14 },
}
local SHOULDER = V(0.3, -1.9, -1.9) -- what your arms swing round, from your eyes

-- What a cut takes, as a share of full health. An ordinary trooper is done with one.
function SwordRules.share(elite: boolean, jet: boolean, gold: boolean): number
	return if gold then 0.26 elseif elite then 0.4 elseif jet then 0.55 else 1
end

-- Which cut comes next. since: seconds from the last one.
function SwordRules.next(last: number, since: number): number
	return if last == 0 or since > SwordRules.CHAIN then 1 else last % #SwordRules.CUTS + 1
end
function SwordRules.rest(cut: number): number
	return SwordRules.CUTS[cut].rest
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
function SwordRules.swept(cut: number, s: number): number
	local c = SwordRules.CUTS[cut]
	if s < c.wind then
		return -0.1 * math.sin(math.clamp(s / c.wind, 0, 1) * math.pi / 2)
	elseif s < c.hit then
		return -0.1 + 0.6 * ((s - c.wind) / (c.hit - c.wind)) ^ 1.8
	end
	local u, on = math.clamp((s - c.hit) / 0.12, 0, 1), math.clamp((s - c.hit - 0.05) / 0.25, 0, 1)
	return 0.5 + 0.42 * (1 - (1 - u) ^ 3) + 0.08 * on * on * (3 - 2 * on)
end

-- The time to draw a cut at that went into something: the blade sticks for a moment, and is that much later from then on.
function SwordRules.bitten(cut: number, s: number): number
	local c = SwordRules.CUTS[cut]
	return s - math.clamp(s - c.hit, 0, c.bite) * 0.8
end

-- The fist and the blade when it is that far through its sweep, from the middle of the chest: looking along the blade, its edge down. The
-- hands go first and not as far; the wrists bring the blade after them and past them. The arms are folded first, longest when it counts,
-- and stay long after it. mine: your own, from your eyes (OWN).
function SwordRules.pose(cut: number, swept: number, mine: boolean?): CFrame
	local c, own = SwordRules.CUTS[cut], OWN[cut]
	local from, to = if mine then own.from else c.from, if mine then own.to else c.to
	local a = math.rad(from + (to - from) * swept)
	local gone = swept + 0.16 * math.sin(math.pi * math.clamp(swept, 0, 1)) -- the hands
	local long = math.exp(-((swept - 0.5) / 0.26) ^ 2)
	local way = V(math.sin(a), 0, -math.cos(a))
	local onward = V(math.cos(a), 0, math.sin(a)) * math.sign(to - from)
	local plane, fist
	if mine then
		local arms = math.rad(own.armsFrom + (own.armsTo - own.armsFrom) * gone)
		plane = CFrame.new(SHOULDER) * CFrame.Angles(math.rad(own.tip), 0, 0)
		fist = V(math.sin(arms), 0, -math.cos(arms)) * (3 + 0.55 * long)
	else
		local arms = math.rad(from + (to - from) * gone) * (if cut == 3 then 0.8 else 0.6)
		plane = CFrame.new(0, 0.15, 0)
		fist = V(0.2, 0, -0.25) + V(math.sin(arms), 0, -math.cos(arms)) * ((if cut == 3 then 1.3 else 1.1) + 0.35 * gone + 0.2 * long)
	end
	return plane * CFrame.Angles(0, 0, math.rad(c.roll)) * CFrame.fromMatrix(fist, (-onward):Cross(-way), -onward, -way)
end

-- What the body does for it, a moment before the arms. turn: of the chest, radians, plus to the right. lean: forward. foot: the one in
-- front, 1 right, -1 left. Drawn through a filter (Outpost/Blade), so one cut runs into the next.
function SwordRules.body(cut: number, s: number): (number, number, number)
	local c, p = SwordRules.CUTS[cut], SwordRules.swept(cut, s + 0.045)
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
