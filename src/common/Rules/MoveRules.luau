--!strict
-- How a soldier moves. Run, crouch, and a dash: a blink of an eye and you are 21 studs on (owner, 2026-12-28; it took the slide's place, which didn't work on phones). Pure: one step per frame,
-- the numbers out. Speeds are studs a second; troopers do 10 to 17 (RunRules.director), so a run always gets you away.
local V = Vector3.new

local MoveRules = {}

export type Stance = "stand" | "run" | "crouch" | "dash"
export type Move = { stance: Stance, speed: number, left: number, rest: number, dir: Vector3 } -- left: of a dash. rest: until the next one. dir: the way it goes
export type Input = {
	move: Vector3, look: Vector3, -- flat; move's length is how far the stick is pushed
	run: boolean, low: boolean, -- low: the crouch key went down
	dash: boolean, -- somebody wants to dash (Movement: which key, or the button and the stick)
	jump: boolean, trigger: boolean,
	aim: boolean?, -- on the sights
}

MoveRules.WALK, MoveRules.RUN, MoveRules.CROUCH, MoveRules.CRAWL = 16, 24, 9, 4
MoveRules.KNEES = 1.5 -- studs your eyes, and your shots, are lower when you are down
MoveRules.AIMED = 0.6 -- of any walk, with your eye on the sights
MoveRules.BACK = 0.8 -- of the walk, going backwards
MoveRules.DASH, MoveRules.DASH_TIME, MoveRules.DASH_REST = 21, 0.1, 1.2 -- studs, seconds it takes, seconds until the next one
local START = 8 -- where a first step begins
local HIPS, BACKING = math.rad(55), math.rad(120) -- a waist turns no further; past this it is walking backwards
local UP, DOWN = 70, 110 -- studs/s^2: the weight in starting and slowing

type Pose = { [string]: Vector3 } -- joint degrees, as in DropActor
-- What others see, and how far the root goes down for it (the hitbox goes with it).
MoveRules.POSES = {
	crouch = { LeftHip = V(86, 0, 0), LeftKnee = V(-122, 0, 0), LeftAnkle = V(36, 0, 0), RightHip = V(78, 0, 0), RightKnee = V(-124, 0, 0), RightAnkle = V(40, 0, 0) } :: Pose,
}
MoveRules.DROP = { crouch = 0.9 } :: { [string]: number }

function MoveRules.new(): Move
	return { stance = "stand", speed = START, left = 0, rest = 0, dir = Vector3.zAxis }
end

-- One button for both (a phone's and a controller's): a dash with the stick pushed, a crouch otherwise.
function MoveRules.dashes(move: Vector3): boolean
	return move.Magnitude > 0.5
end

function MoveRules.step(m: Move, i: Input, dt: number)
	local moving = i.move.Magnitude > 0.1
	local ahead = if moving then i.move.Unit:Dot(i.look) else 0
	local canRun = i.run and ahead > 0.5 and not i.trigger and not i.aim
	m.rest = math.max(0, m.rest - dt)
	if m.stance == "dash" then
		m.left -= dt
		if m.left > 0 then
			return
		end
		m.stance = if canRun then "run" else "stand"
	elseif i.dash and m.rest == 0 then -- in the air too, and any way you push; without a push, where you look
		m.stance, m.left, m.rest, m.speed = "dash", MoveRules.DASH_TIME, MoveRules.DASH_REST, MoveRules.RUN
		m.dir = if moving then i.move.Unit else i.look
		return
	elseif i.low and not canRun then
		m.stance = if m.stance == "crouch" then "stand" else "crouch"
	elseif canRun then
		m.stance = "run"
	elseif m.stance == "run" or i.jump then
		m.stance = "stand"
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
