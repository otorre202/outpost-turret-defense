--!strict
-- The enemy's hover tank: down its lane's road, and a stop to charge and fire whenever it sees somebody (spec v1, sections 7 and 10).
-- Pure. Places on the road are studs along it. All numbers are first guesses.
local TankRules = {}

TankRules.FROM = 3 -- the threat level that brings the first one
TankRules.AGAIN = 110 -- mission seconds from one to the next
TankRules.SPEED, TankRules.PUSH = 12, 9 -- studs a second, and how fast it gets there
TankRules.BACK = 34 -- at the end of the road it goes back this far, and comes again
TankRules.FOLLOW = 10 -- how closely a client's tank follows the server's, a second
TankRules.HOVER = 1.6 -- it only touches the ground when it is finished

TankRules.RANGE = 125
TankRules.YAW = 60 -- degrees a second its turret turns
TankRules.AIMED = 4
TankRules.CHARGE = 1.5 -- the guns glow and a red line shows where; the last FROZEN of it the line stays put: time to jump
TankRules.FROZEN = 0.45
TankRules.EVERY = 6 -- seconds from one salvo to the next charge
TankRules.PAIR = 0.22 -- from the left gun to the right one
TankRules.SHELL = 130 -- studs a second
TankRules.SPLASH = 10
TankRules.DAMAGE = 30 -- a shell, in the middle
TankRules.TO_TURRETS = 1.6 -- times that
TankRules.LIKES = 40 -- studs further away it still picks a turret over a player

-- Rockets do the same wherever they hit, whoever fires them. Everything else scratches it.
TankRules.ROCKET = 400
TankRules.ARMS = 0.25 -- a bolt's share
TankRules.SHELLED, TankRules.SPLASHED = 0.5, 0.15 -- a mortar round's: right on it, or near
TankRules.PLATES = { 0.66, 0.33 } -- the health left when a side plate comes off

local V = Vector3.new
-- Two boxes to shoot at, from the hull's underside: the hull and the turret. Its front is -Z.
TankRules.HULL = { at = V(0, 2, 0.1), size = V(10.6, 4, 19) }
TankRules.TOP = { at = V(0, 5.5, 0.7), size = V(7.4, 3.4, 9.4) }
TankRules.RING = V(0, 3.72, 0.55) -- where the turret turns
TankRules.GUN = V(0.89, 1.3, -3.9) -- the right gun's hinge from there, and how long it is
TankRules.BARREL = 7.45

function TankRules.health(threat: number, coop: number): number
	return (1000 + 40 * (threat - TankRules.FROM)) * coop
end

-- How it goes (owner, 2026-12-25): something big stops it dead and throws its turret, or digs its nose in if it was moving; bolts and grenades cook it off.
function TankRules.fate(damage: number, speed: number): string
	return if damage < TankRules.ROCKET * 0.4 then "Cook" elseif math.abs(speed) > 3 then "Nose" else "Toss"
end

function TankRules.most(threat: number): number
	return if threat >= 7 then 2 elseif threat >= TankRules.FROM then 1 else 0
end

-- ===== the road
function TankRules.length(points: { Vector3 }): number
	local sum = 0
	for i = 2, #points do
		sum += (points[i] - points[i - 1]).Magnitude
	end
	return sum
end

local function on(points: { Vector3 }, s: number): Vector3
	for i = 2, #points do
		local leg = (points[i] - points[i - 1]).Magnitude
		if s <= leg then
			return points[i - 1]:Lerp(points[i], math.max(s, 0) / leg)
		end
		s -= leg
	end
	return points[#points]
end

-- Where it is and which way it faces, corners rounded off.
function TankRules.along(points: { Vector3 }, s: number): (Vector3, Vector3)
	local back, front = on(points, s - 10), on(points, s + 10)
	return (back + on(points, s) * 2 + front) / 4, (front - back).Unit
end

-- One step towards a speed, forwards or back.
function TankRules.drive(speed: number, want: number, dt: number): number
	return speed + math.clamp(want - speed, -TankRules.PUSH * dt, TankRules.PUSH * dt)
end

-- Where a client draws it, on the way to `want`. The server's places come in steps, twenty a second; this is a spring that never
-- overshoots, so its speed runs through them evenly. Returns the place and its speed.
function TankRules.follow(at: Vector3, speed: Vector3, want: Vector3, dt: number): (Vector3, Vector3)
	local ease = math.exp(-TankRules.FOLLOW * dt)
	local off = at - want
	local push = (speed + off * TankRules.FOLLOW) * dt
	return want + (off + push) * ease, (speed - push * TankRules.FOLLOW) * ease
end

-- ===== its guns
-- Degrees the turret is off the hull's front, positive to its left, and degrees the guns tilt up.
function TankRules.aim(hull: CFrame, at: Vector3): (number, number)
	local to = (hull * CFrame.new(TankRules.RING)):PointToObjectSpace(at)
	return math.deg(math.atan2(-to.X, -to.Z)), math.clamp(math.deg(math.atan2(to.Y - TankRules.GUN.Y, math.max(Vector2.new(to.X, to.Z).Magnitude, 1))), -14, 20)
end

function TankRules.turn(yaw: number, want: number, dt: number): number
	local off = (want - yaw + 180) % 360 - 180
	return yaw + math.clamp(off, -TankRules.YAW * dt, TankRules.YAW * dt)
end

-- The mouth of a gun: side 1 is the right one, -1 the left.
function TankRules.muzzle(hull: CFrame, yaw: number, tilt: number, side: number): Vector3
	local gun = CFrame.new(TankRules.RING) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(TankRules.GUN * V(side, 1, 1)) * CFrame.Angles(math.rad(tilt), 0, 0)
	return hull * gun * V(0, 0, -TankRules.BARREL)
end

-- What a shell does this far from where it bursts.
function TankRules.damage(away: number): number
	return if away > TankRules.SPLASH then 0 else TankRules.DAMAGE * (1 - 0.6 * away / TankRules.SPLASH)
end

-- Which of these it goes for, by how far off they are: turrets first.
function TankRules.pick(list: { { away: number, turret: boolean } }): number?
	local best, least = nil, math.huge
	for i, it in list do
		local cost = it.away - (if it.turret then TankRules.LIKES else 0)
		if it.away <= TankRules.RANGE and cost < least then
			best, least = i, cost
		end
	end
	return best
end

-- ===== hitting it. Studs from a place to its boxes.
function TankRules.away(hull: CFrame, at: Vector3): number
	local best = math.huge
	for _, box in { TankRules.HULL, TankRules.TOP } do
		local p = hull:PointToObjectSpace(at) - box.at
		best = math.min(best, (p - p:Max(-box.size / 2):Min(box.size / 2)).Magnitude)
	end
	return best
end

return table.freeze(TankRules)
