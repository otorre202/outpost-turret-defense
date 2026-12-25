--!strict
-- How the Long Watch's deck crew move, and a soldier who is down. Pure: seconds in, a pose out (joint degrees, as in DropActor).
local DropActor = require(script.Parent.DropActor)
local V = Vector3.new

local Crew = {}
export type Pose = DropActor.Pose

local function wave(t: number, hz: number, shift: number?): number
	return math.sin(2 * math.pi * hz * t + (shift or 0))
end

-- Standing easy: breathing, and the weight going from one leg to the other.
function Crew.stand(t: number): Pose
	local sway = wave(t, 0.07)
	return {
		Waist = V(1.5 * wave(t, 0.27), 3 * sway, 1.5 * sway), Neck = V(-1.5 * wave(t, 0.27), 0, 0),
		LeftHip = V(4 + 2 * sway, 0, 0), RightHip = V(-3 + 2 * sway, 0, 0), LeftKnee = V(-6 - 3 * sway, 0, 0), RightKnee = V(-4 + 3 * sway, 0, 0),
		LeftShoulder = V(4 + 2 * wave(t, 0.27), 0, -3), RightShoulder = V(4 - 2 * wave(t, 0.27), 0, 3), LeftElbow = V(16, 0, 0), RightElbow = V(16, 0, 0),
	}
end

-- At a console: both hands on it, tapping in runs with a pause to read.
function Crew.type(t: number): Pose
	local pose = Crew.stand(t)
	local busy = if t % 7 < 4.6 then 1 else 0
	pose.Waist, pose.Neck = V(-9 + 1.2 * wave(t, 0.27), 5 * wave(t, 0.09), 0), V(-4, 14 * wave(t, 0.11), 0)
	pose.LeftShoulder, pose.RightShoulder = V(44 + 5 * busy * wave(t, 3.1), 0, 5), V(44 + 5 * busy * wave(t, 2.7, 1), 0, -5)
	pose.LeftElbow, pose.RightElbow = V(40 - 6 * busy * wave(t, 3.1), 0, 0), V(40 - 6 * busy * wave(t, 2.7, 1), 0, 0)
	return pose
end

-- Seconds of each welding round: the arc burns, then he leans back and looks at it.
Crew.WELD, Crew.ROUND = 2.4, 5.2
function Crew.welding(t: number): boolean
	return t % Crew.ROUND < Crew.WELD
end
function Crew.weld(t: number): Pose
	local pose = Crew.stand(t)
	local r = t % Crew.ROUND
	local on = math.clamp(math.min(r + 0.25, Crew.WELD + 0.35 - r) / 0.35, 0, 1) -- 1 bent over the arc, 0 looking
	pose.Waist, pose.Neck = V(-6 - 14 * on, 0, 0), V(-8 - 8 * on, 8 * (1 - on), 0)
	pose.LeftShoulder, pose.LeftElbow = V(38, 0, 8), V(46, 0, 0)
	pose.RightShoulder, pose.RightElbow = V(30 + 16 * on + on * wave(t, 1.3), 0, -6), V(58 - 14 * on, 0, 0)
	return pose
end

-- The armorer over a rifle on his counter: he holds it still with one hand and rubs along it with the other, then checks it.
function Crew.clean(t: number): Pose
	local pose = Crew.stand(t)
	local r = t % 9
	local on = math.clamp(math.min(r, 6.4 - r) / 0.7, 0, 1) -- 1 rubbing, 0 looking it over
	local rub = wave(t, 0.9)
	pose.Waist, pose.Neck = V(-10 - 4 * on, 4 * rub * on, 0), V(-14 + 6 * on, 10 * (1 - on) * wave(t, 0.2), 0)
	pose.LeftShoulder, pose.LeftElbow = V(40, 0, 6), V(44, 0, 0)
	pose.RightShoulder, pose.RightElbow = V(42 + 3 * rub * on, 0, -4 + 13 * rub * on), V(40 - 5 * rub * on + 26 * (1 - on), 0, 0)
	return pose
end

-- The deck chief: waves you over to the pods. `calling` 0 to 1.
function Crew.beckon(t: number, calling: number): Pose
	local pose = Crew.stand(t)
	local swing = wave(t, 1.1)
	pose.RightShoulder = pose.RightShoulder:Lerp(V(112 + 10 * swing, 0, 14), calling)
	pose.RightElbow = pose.RightElbow:Lerp(V(46 + 34 * swing, 0, 0), calling)
	pose.LeftShoulder, pose.LeftElbow = pose.LeftShoulder:Lerp(V(8, 0, -14), calling), pose.LeftElbow:Lerp(V(60, 0, 0), calling)
	return pose
end

-- Down on both knees, one hand on the ground, the other over the wound. `along`: studs crawled.
function Crew.downed(t: number, along: number): Pose
	local shuffle, breath = math.sin(2 * math.pi * along / 2.2), wave(t, 0.55)
	return {
		Waist = V(-31 + 2.5 * breath, 4 * shuffle, 0), Neck = V(-14 + 4 * breath, 0, 5),
		LeftHip = V(8 + 15 * shuffle, 0, 0), RightHip = V(8 - 15 * shuffle, 0, 0),
		LeftKnee = V(-98 - 15 * shuffle, 0, 0), RightKnee = V(-98 + 15 * shuffle, 0, 0), LeftAnkle = V(-24, 0, 0), RightAnkle = V(-24, 0, 0),
		LeftShoulder = V(44 + 12 * shuffle, 0, -8), LeftElbow = V(6, 0, 0),
		RightShoulder = V(26 + 2 * breath, 0, -14), RightElbow = V(88, 0, 0),
	}
end

Crew.STRIDE, Crew.SHORT = 3.4, 2.7 -- studs a full cycle covers, and with a load, so the boots don't skate
-- Walking: `along` in studs, `pace` 0 (standing) to 1, `load` 1 when carrying a crate in both arms.
function Crew.walk(t: number, along: number, pace: number, load: number): Pose
	local pose = Crew.stand(t)
	local a = 2 * math.pi * along / (Crew.STRIDE + (Crew.SHORT - Crew.STRIDE) * load)
	local sin, cos = math.sin(a), math.cos(a)
	local swing = 26 - 6 * load
	local step: Pose = {
		-- the chest turns against the hips and rides over the standing leg; under a load it leans back and rolls instead
		Waist = V(-4 + 9 * load + 1.5 * math.cos(2 * a), 6 * sin * (1 - load), (1.5 + 2 * load) * sin), Neck = V(2 - 4 * load, -5 * sin * (1 - load), -1.5 * sin),
		LeftHip = V(3 + swing * sin, 0, 0), RightHip = V(3 - swing * sin, 0, 0),
		LeftKnee = V(-19 - 17 * cos, 0, 0), RightKnee = V(-19 + 17 * cos, 0, 0),
		LeftShoulder = V(-24 * sin, 0, 0), RightShoulder = V(24 * sin, 0, 0), LeftElbow = V(26 - 10 * sin, 0, 0), RightElbow = V(26 + 10 * sin, 0, 0),
	}
	for side, down in { Left = -cos, Right = cos } do -- the boot that carries him lies flat; the other hangs, toes up
		local flat = math.clamp(0.5 + 1.2 * down, 0, 1)
		step[side .. "Ankle"] = V(math.clamp(-(step[side .. "Hip"].X + step[side .. "Knee"].X), -25, 40) * flat + 6 * (1 - flat), 0, 0)
	end
	for j, v in step do
		pose[j] = (pose[j] or Vector3.zero):Lerp(v, pace)
	end
	return pose
end

return table.freeze(Crew)
