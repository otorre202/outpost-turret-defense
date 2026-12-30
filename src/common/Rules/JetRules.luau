--!strict
-- The jet trooper (owner, 2026-12-28): a jet pack and a sword. It circles over you, stops with its blade up, dives at where you are, and
-- is on the ground for a moment. The dive goes to where you stood when it began, so a dash gets you out of it. Pure. First guesses all.
local JetRules = {}

JetRules.FROM = 2 -- threat level it first comes at
JetRules.HOVER, JetRules.RING = 12, 22 -- studs over the ground, and from its prey
JetRules.FLY, JetRules.DIVE, JetRules.LIFT = 26, 78, 24 -- studs a second
JetRules.CIRCLE_MIN, JetRules.CIRCLE_MAX = 1.6, 3.2 -- seconds between two dives
JetRules.WIND = 0.7 -- seconds you see it coming
JetRules.LONGEST = 0.9 -- seconds a dive lasts at most
JetRules.CUT = 6.5 -- studs: its blade reaches this far
JetRules.REST = 1.5 -- seconds it stands there afterwards
JetRules.RANGE = 60 -- studs it dives from
JetRules.HEALTH, JetRules.HITS = 1.7, 5 -- times a trooper's health, and one of its bolts

function JetRules.most(threat: number): number
	return if threat < JetRules.FROM then 0 elseif threat < 5 then 1 elseif threat < 8 then 2 else 3
end
function JetRules.every(threat: number): number -- seconds until the next one
	return math.max(22, 50 - 4 * threat)
end

-- Where it wants to be: on a ring round its prey, a little further along it.
function JetRules.orbit(at: Vector3, prey: Vector3, side: number): Vector3
	local out = (at - prey) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 1 then out.Unit else Vector3.zAxis
	return prey * Vector3.new(1, 0, 1) + CFrame.Angles(0, 0.55 * side, 0) * out * JetRules.RING
end

-- Where a dive ends: a little past its prey, on its feet. at: its root. stand: how high that is over the prey's middle.
function JetRules.dive(at: Vector3, prey: Vector3): Vector3
	local to = (prey - at) * Vector3.new(1, 0, 1)
	return prey + (if to.Magnitude > 1 then to.Unit * 2.5 else Vector3.zero)
end

return table.freeze(JetRules)
