--!strict
-- How a rifle trooper fights: aims (you see its red line), fires a short burst, moves up, does it again.
-- It opens fire from far out but always pushes in to its ring, where turrets reach it. Pure. The numbers are first guesses.
local TrooperRules = {}

TrooperRules.RANGE = 60 -- studs: opens fire inside this, if it can see you
TrooperRules.RING = 18 -- how close it wants to be
TrooperRules.ADVANCE = 14 -- studs gained between two bursts
TrooperRules.AIM = 0.7 -- seconds the red line shows before the first bolt
TrooperRules.BURST = 3
TrooperRules.GAP = 0.16
TrooperRules.REST_MIN, TrooperRules.REST_MAX = 1.3, 2.4 -- on the move between bursts
TrooperRules.BOLT = 170 -- studs a second: slow enough to sidestep from range
TrooperRules.SPREAD = 2.2 -- degrees
TrooperRules.FLANK = 0.3 -- of a full circling step, while it is still coming: they arrive from different sides
TrooperRules.SPACE = 7 -- studs it keeps from the next one
-- Hit by a player: it may spring aside, which also breaks its aim. Elites don't.
TrooperRules.DODGE, TrooperRules.DODGE_REST = 0.55, 2.6 -- chance, and seconds before it can again
TrooperRules.DODGE_FAR, TrooperRules.DODGE_TIME = 9, 0.42

local FLAT = Vector3.new(1, 0, 1)

-- Where it goes after a burst. side: -1 or 1 circles that way, 0 comes straight in.
function TrooperRules.step(from: Vector3, prey: Vector3, side: number): Vector3
	local out = (from - prey) * FLAT
	local away = out.Magnitude
	local dir = if away > 0.1 then out / away else Vector3.zAxis
	local turned = CFrame.Angles(0, math.rad(22) * side, 0) * dir
	return prey + turned * math.max(TrooperRules.RING, away - TrooperRules.ADVANCE)
end

-- Beside the line between you: side -1 or 1.
function TrooperRules.dodge(from: Vector3, prey: Vector3, side: number): Vector3
	local to = (prey - from) * FLAT
	local across = if to.Magnitude > 0.1 then to.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	return from + across * TrooperRules.DODGE_FAR * side
end

-- The same goal, moved off any of the others (positions) it would end up beside.
function TrooperRules.apart(goal: Vector3, others: { Vector3 }): Vector3
	for _, o in others do
		local off = (goal - o) * FLAT
		if off.Magnitude < TrooperRules.SPACE then
			local dir = if off.Magnitude > 0.05 then off.Unit else Vector3.xAxis
			goal += dir * (TrooperRules.SPACE - off.Magnitude)
		end
	end
	return goal
end

-- a: which way it strays, b: how far, both 0 to 1.
function TrooperRules.scatter(dir: Vector3, a: number, b: number): Vector3
	local aim = CFrame.lookAlong(Vector3.zero, dir, if math.abs(dir.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
	return (aim * CFrame.Angles(0, 0, a * 2 * math.pi) * CFrame.Angles(math.rad(TrooperRules.SPREAD) * b, 0, 0)).LookVector
end

-- Where to shoot at something that moves. share: 0 aims at where it is, 1 at where it will be.
function TrooperRules.lead(from: Vector3, at: Vector3, velocity: Vector3, share: number): Vector3
	return at + velocity * FLAT * ((at - from).Magnitude / TrooperRules.BOLT * share)
end

-- Does the step from a to b come within `radius` of p?
function TrooperRules.passes(a: Vector3, b: Vector3, p: Vector3, radius: number): boolean
	local ab = b - a
	local along = if ab.Magnitude > 1e-4 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return (a + ab * along - p).Magnitude <= radius
end

return table.freeze(TrooperRules)
