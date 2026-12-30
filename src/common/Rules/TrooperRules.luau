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
TrooperRules.SPACE = 7 -- studs it keeps from the next one
-- Hit by a player: it may spring aside, which also breaks its aim. Elites don't.
TrooperRules.DODGE, TrooperRules.DODGE_REST = 0.55, 2.6 -- chance, and seconds before it can again
TrooperRules.DODGE_FAR, TrooperRules.DODGE_TIME = 9, 0.42
TrooperRules.COVER_FAR = 34 -- studs it will run to get behind something between bursts
TrooperRules.COVER_STAY = 2 -- bursts from behind the same thing, then it moves on
TrooperRules.COVER_LOW = 4.5 -- studs: it kneels behind anything lower
TrooperRules.KNEEL = 0.9 -- how far down that is; MoveRules' crouch
-- At one of our Guardians: the share of its bursts, how far it reaches, and how far up the rifle tilts (Troopers.client: 0.6).
TrooperRules.SKY_SHARE, TrooperRules.SKY = 0.35, 90
local STEEP = 0.58
local COVER_GAP, COVER_BACK = 2.4, 3 -- between it and the cover; the most ground it gives up for one

local FLAT = Vector3.new(1, 0, 1)

TrooperRules.STARTLES = 18 -- studs: this near one that you shoot down, the others may spring aside
-- Reward deliberate fire during the red line. An interrupt spends the dodge cooldown too.
function TrooperRules.interrupt(aiming: boolean, elite: boolean, automated: boolean, zone: string?, share: number, since: number): boolean
	return aiming and not elite and not automated and since >= TrooperRules.DODGE_REST
		and (zone == "head" or share >= 0.25)
end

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

export type Box = { at: CFrame, size: Vector3 }
export type Cover = { index: number, spot: Vector3, low: boolean }

-- Something to hide behind from `prey` that doesn't cost it ground: near, and nearer to its prey is better.
-- taken: boxes (by index) other troopers are behind or running to.
function TrooperRules.cover(from: Vector3, prey: Vector3, boxes: { Box }, taken: { [number]: any }): Cover?
	local best: Cover?, bestCost = nil, math.huge
	local away = ((from - prey) * FLAT).Magnitude
	for i, box in boxes do
		local out = (box.at.Position - prey) * FLAT
		if taken[i] or out.Magnitude < 0.1 then
			continue
		end
		local dir = out.Unit
		local deep = math.abs(dir:Dot(box.at.RightVector)) * box.size.X / 2 + math.abs(dir:Dot(box.at.LookVector)) * box.size.Z / 2
		local far = out.Magnitude + deep + COVER_GAP
		local spot = prey + dir * far
		local walk = ((spot - from) * FLAT).Magnitude
		local cost = walk - (away - far) * 0.8
		if far >= TrooperRules.RING - 4 and far <= TrooperRules.RANGE - 6 and far <= away + COVER_BACK and walk <= TrooperRules.COVER_FAR and cost < bestCost then
			best, bestCost = { index = i, spot = spot, low = box.size.Y < TrooperRules.COVER_LOW }, cost
		end
	end
	return best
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

-- Can it point its rifle at something in the air there?
function TrooperRules.skyward(from: Vector3, at: Vector3): boolean
	local to = at - from
	return to.Magnitude <= TrooperRules.SKY and math.atan2(to.Y, (to * FLAT).Magnitude) <= STEEP
end

-- Does the step from a to b come within `radius` of p?
function TrooperRules.passes(a: Vector3, b: Vector3, p: Vector3, radius: number): boolean
	local ab = b - a
	local along = if ab.Magnitude > 1e-4 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return (a + ab * along - p).Magnitude <= radius
end

-- How one goes down, but for the sword, which leaves its own marks (server/Sword). zone: what the last shot hit; a turret leaves the one
-- from before. blown: a blast was the end of it. The server and every client ask this, from attributes that are there before it dies.
function TrooperRules.fate(zone: any, turret: boolean, blown: boolean, jet: boolean): "Apart" | "Head" | "Down"
	return if blown or jet then "Apart" elseif zone == "head" and not turret then "Head" else "Down"
end

return table.freeze(TrooperRules)
