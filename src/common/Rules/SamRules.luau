--!strict
-- The AA-01 SAM site: four missiles that only go for aircraft, loaded again one at a time. Pure. All numbers are first guesses.
-- Together a full load brings down any dropship (DropshipRules.health): three missiles early on, all four from threat 5. Yours or a
-- partner's rocket saves it one or two.
local SamRules = {}

SamRules.RANGE = 200 -- studs along the ground, all the way round
SamRules.TUBES = 4
SamRules.LOCK = 1.2 -- seconds on a target before the first one leaves
SamRules.EVERY = 1.5 -- and from one to the next
SamRules.RELOAD = 12 -- seconds for one missile: a ship comes every 18 or so, it takes a share of them
SamRules.WORTH = 0.71 -- of an RL-04 round, each
SamRules.SPLASH = 10
SamRules.SPEED = 105 -- studs a second, on average
SamRules.LOW, SamRules.HIGH = 5, 48 -- degrees the box can tilt: above that its tail meets the ring
SamRules.IDLE = 16

-- When and where a missile that leaves now meets it. place: where it is, this many seconds from now.
function SamRules.meet(from: Vector3, place: (ahead: number) -> Vector3): (Vector3, number)
	local time = 0.8
	for _ = 1, 8 do
		time = math.max(0.8, (place(time) - from).Magnitude / SamRules.SPEED)
	end
	return place(time), time
end

-- Its way there, u from 0 to 1: out along the tube (`out`, a unit vector), then bending over, faster and faster, corkscrewing a little.
function SamRules.flight(from: Vector3, out: Vector3, to: Vector3, u: number, turn: number): Vector3
	local s = 0.45 * u + 0.55 * u * u
	local lead = from + out * (to - from).Magnitude * 0.3
	local place = from:Lerp(lead, s):Lerp(lead:Lerp(to, s), s)
	local side = out:Cross(Vector3.yAxis).Unit
	local wide = 0.9 * math.sin(math.pi * s)
	return place + side * math.cos(turn + 9 * s) * wide + Vector3.yAxis * math.sin(turn + 9 * s) * wide
end

return table.freeze(SamRules)
