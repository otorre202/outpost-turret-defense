--!strict
-- How a soldier moves. Call of Duty's set: run, slide out of a run, jump out of a slide, crouch. Pure: one step per frame,
-- the numbers out. Speeds are studs a second; troopers do 10 to 17 (RunRules.director), so a run always gets you away.
local V = Vector3.new

local MoveRules = {}

export type Stance = "stand" | "run" | "crouch" | "slide"
export type Move = { stance: Stance, speed: number, left: number, rest: number, dir: Vector3 } -- dir: the way a slide goes
export type Input = {
	move: Vector3, look: Vector3, -- flat; move's length is how far the stick is pushed
	run: boolean, low: boolean, -- low: the crouch/slide key went down
	jump: boolean, trigger: boolean, grounded: boolean,
	aim: boolean?, -- on the sights
	dash: boolean?, -- low came from the phone's button: that slides from a walk as well, your thumb has no run key (owner, 2026-12-24)
}

MoveRules.WALK, MoveRules.RUN, MoveRules.CROUCH, MoveRules.CRAWL = 16, 24, 9, 4
MoveRules.KNEES = 1.5 -- studs your eyes, and your shots, are lower when you are down
MoveRules.AIMED = 0.6 -- of any walk, with your eye on the sights
MoveRules.BACK = 0.8 -- of the walk, going backwards
MoveRules.SLIDE, MoveRules.SLIDE_TIME, MoveRules.SLIDE_REST = 36, 0.7, 0.45
local START = 8 -- where a first step begins
local HIPS, BACKING = math.rad(55), math.rad(120) -- a waist turns no further; past this it is walking backwards
local UP, DOWN = 70, 110 -- studs/s^2: the weight in starting and slowing

type Pose = { [string]: Vector3 } -- joint degrees, as in DropActor
-- What others see, and how far the root goes down for it (the hitbox goes with it).
MoveRules.POSES = {
	crouch = { LeftHip = V(86, 0, 0), LeftKnee = V(-122, 0, 0), LeftAnkle = V(36, 0, 0), RightHip = V(78, 0, 0), RightKnee = V(-124, 0, 0), RightAnkle = V(40, 0, 0) } :: Pose,
	slide = { LeftHip = V(88, 0, 0), LeftKnee = V(-6, 0, 0), LeftAnkle = V(6, 0, 0), RightHip = V(120, 0, 0), RightKnee = V(-112, 0, 0), RightAnkle = V(-8, 0, 0) } :: Pose,
}
MoveRules.DROP = { crouch = 0.9, slide = 1.25 } :: { [string]: number }

function MoveRules.new(): Move
	return { stance = "stand", speed = START, left = 0, rest = 0, dir = Vector3.zAxis }
end

-- What the phone's button does now: a slide with the stick pushed ahead or aside, a crouch otherwise.
function MoveRules.dashes(move: Vector3, look: Vector3): boolean
	return move.Magnitude > 0.5 and move.Unit:Dot(look) > -0.1
end

function MoveRules.step(m: Move, i: Input, dt: number)
	local moving = i.move.Magnitude > 0.1
	local ahead = if moving then i.move.Unit:Dot(i.look) else 0
	local canRun = i.run and ahead > 0.5 and not i.trigger and not i.aim
	m.rest = math.max(0, m.rest - dt)
	if m.stance == "slide" then
		m.left -= dt
		if m.left <= 0 or i.jump or not i.grounded then
			m.stance, m.rest = if i.run and ahead > 0.5 then "run" else "stand", MoveRules.SLIDE_REST
		end
	elseif i.low and i.dash and MoveRules.dashes(i.move, i.look) then
		if i.grounded and m.rest == 0 then
			m.stance, m.left, m.dir = "slide", MoveRules.SLIDE_TIME, i.move.Unit
		end
	elseif i.low and canRun then
		if m.stance == "run" and i.grounded and m.rest == 0 then
			m.stance, m.left, m.dir = "slide", MoveRules.SLIDE_TIME, i.move.Unit
		else
			m.stance = "run"
		end
	elseif i.low then
		m.stance = if m.stance == "crouch" then "stand" else "crouch"
	elseif canRun then
		m.stance = "run"
	elseif m.stance == "run" or i.jump then
		m.stance = "stand"
	end

	if m.stance == "slide" then
		local gone = 1 - m.left / MoveRules.SLIDE_TIME
		m.speed = MoveRules.SLIDE + (MoveRules.WALK - MoveRules.SLIDE) * gone * gone
		return
	end
	local want = if not moving then START
		elseif m.stance == "run" then MoveRules.RUN
		elseif m.stance == "crouch" then MoveRules.CROUCH
		elseif ahead < -0.5 then MoveRules.WALK * MoveRules.BACK
		else MoveRules.WALK
	if i.aim and moving then
		want *= MoveRules.AIMED
	end
	m.speed = if m.speed < want then math.min(want, m.speed + UP * dt) else math.max(want, m.speed - DOWN * dt)
end

-- Which way the hips turn (radians, left is positive) for legs that go where the body goes while the chest stays on its
-- target. velocity: in the body's own space. Going backwards they stay forward: it walks backwards.
function MoveRules.legs(velocity: Vector3): number
	if velocity.X * velocity.X + velocity.Z * velocity.Z < 1 then
		return 0
	end
	local a = math.atan2(-velocity.X, -velocity.Z)
	a = if a > BACKING then a - math.pi elseif a < -BACKING then a + math.pi else a
	return math.clamp(a, -HIPS, HIPS)
end

return table.freeze(MoveRules)
