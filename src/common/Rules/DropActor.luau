--!strict
-- How the soldier moves in the pod film. Poses are joint degrees about X, Y, Z; the root is moved by PodRide (boarding)
-- and Drop.client (landing). Three things make the rigid blocks read as a body: joints arrive one after another, hits
-- ring through them, and every big move starts with a small one the other way.
local Cine = require(script.Parent.Cine)
local V = Vector3.new

local DropActor = {}
export type Pose = { [string]: Vector3 }
export type Clip = (s: number) -> Pose
type Hit = { at: number, hz: number, damping: number, pose: Pose }

local JOINTS = { "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist", "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle" }
-- seconds each joint trails the hips: the chest pulls the arms, the head comes last
local LATE = { Waist = 0.03, Neck = 0.07, LeftShoulder = 0.05, RightShoulder = 0.05, LeftElbow = 0.09, RightElbow = 0.09, LeftWrist = 0.1, RightWrist = 0.1, LeftKnee = 0.02, RightKnee = 0.02, LeftAnkle = 0.04, RightAnkle = 0.04 }
DropActor.LATE = LATE
-- X range of each joint. The limbs are 0.9-stud blocks: past these they cut into the armour.
local LIMITS = { Waist = { -35, 25 }, Neck = { -30, 30 }, Shoulder = { -60, 120 }, Elbow = { 0, 100 }, Wrist = { -20, 20 }, Hip = { -30, 95 }, Knee = { -115, 0 }, Ankle = { -25, 40 } }
DropActor.LIMITS = LIMITS

function DropActor.limit(joint: string, v: Vector3): Vector3
	local r = (LIMITS :: any)[joint:gsub("^Left", ""):gsub("^Right", "")]
	return V(math.clamp(v.X, r[1], r[2]), v.Y, v.Z)
end

-- keys: { seconds, pose }; hits ring through the body.
function DropActor.clip(keys: { { any } }, hits: { Hit }): Clip
	local tracks: { [string]: Cine.Track } = {}
	for _, j in JOINTS do
		local own = {}
		for i, k in keys do
			own[i] = { k[1], k[2][j] or Vector3.zero }
		end
		tracks[j] = Cine.track(own)
	end
	return function(s)
		local pose: Pose = {}
		for _, j in JOINTS do
			local late = (LATE :: any)[j] or 0
			local v = tracks[j](s - late)
			for _, h in hits do
				local kick = h.pose[j]
				if kick then
					v += kick * Cine.ring(s - late - h.at, h.hz, h.damping)
				end
			end
			pose[j] = DropActor.limit(j, v)
		end
		return pose
	end
end

-- ===== boarding and lock-in, story -6.5 to -2.5 =====
local PLANT: Pose = { Waist = V(-26, 0, 0), Neck = V(12, 0, 0), LeftHip = V(62, 0, 0), RightHip = V(38, 0, 0), LeftKnee = V(-82, 0, 0), RightKnee = V(-74, 0, 0), LeftAnkle = V(20, 0, 0), RightAnkle = V(34, 0, 0), LeftShoulder = V(-24, 0, 0), RightShoulder = V(-30, 0, 0), LeftElbow = V(46, 0, 0), RightElbow = V(46, 0, 0) }
local CLIMB: Pose = { Waist = V(-22, 0, 0), Neck = V(10, 0, 0), LeftHip = V(84, 0, 0), LeftKnee = V(-88, 0, 0), RightHip = V(-14, 0, 0), RightKnee = V(-8, 0, 0), RightAnkle = V(-20, 0, 0), LeftShoulder = V(104, 0, -12), RightShoulder = V(92, 0, 16), LeftElbow = V(24, 0, 0), RightElbow = V(30, 0, 0) }
local TUCK: Pose = { Waist = V(-28, 0, 0), Neck = V(6, 34, 0), LeftHip = V(88, 0, 0), RightHip = V(80, 0, 0), LeftKnee = V(-96, 0, 0), RightKnee = V(-88, 0, 0), LeftShoulder = V(58, 0, -16), RightShoulder = V(52, 0, 16), LeftElbow = V(62, 0, 0), RightElbow = V(62, 0, 0) }
local SIT: Pose = { Waist = V(4, 0, 0), LeftHip = V(87, 0, 0), RightHip = V(87, 0, 0), LeftKnee = V(-87, 0, 0), RightKnee = V(-87, 0, 0), LeftShoulder = V(34, 0, -6), RightShoulder = V(34, 0, 6), LeftElbow = V(52, 0, 0), RightElbow = V(52, 0, 0) }
local BRACE: Pose = { Waist = V(8, 0, 0), Neck = V(-4, 0, 0), LeftHip = V(87, 0, 0), RightHip = V(87, 0, 0), LeftKnee = V(-87, 0, 0), RightKnee = V(-87, 0, 0), LeftShoulder = V(58, 0, 10), RightShoulder = V(58, 0, -10), LeftElbow = V(92, 0, 0), RightElbow = V(92, 0, 0) }

local B = table.freeze({ start = -6.5, plant = -5.16, over = -4.84, turn = -4.58, sat = -4.28, slam = -3.73, lock = -3.2, release = -2.85 })
DropActor.BOARD = B

local aboard = DropActor.clip({
	{ B.start, {} },
	{ B.plant - 0.2, {} },
	{ B.plant, PLANT }, -- loads down and back before the climb
	{ B.over, CLIMB },
	{ B.turn, TUCK }, -- the head looks round first
	{ B.sat, SIT },
	{ B.slam + 0.1, SIT },
	{ B.lock, BRACE }, -- forearms up on the harness
	{ B.release + 0.6, BRACE },
}, {
	{ at = B.sat, hz = 2.2, damping = 7, pose = { Waist = V(-14, 0, 0), Neck = V(-16, 0, 0), LeftShoulder = V(-12, 0, 0), RightShoulder = V(-12, 0, 0) } },
	{ at = B.slam, hz = 4, damping = 9, pose = { Waist = V(5, 0, 2), Neck = V(9, 4, 5), LeftElbow = V(6, 0, 0), RightElbow = V(6, 0, 0) } },
	{ at = B.lock, hz = 3.4, damping = 8, pose = { Waist = V(10, 0, 0), Neck = V(-13, 0, 0), LeftShoulder = V(-8, 0, 0), RightShoulder = V(-8, 0, 0) } },
	{ at = B.release, hz = 2, damping = 4.5, pose = { Waist = V(16, 0, 0), Neck = V(24, 0, 0), LeftShoulder = V(26, 0, -8), RightShoulder = V(26, 0, 8), LeftElbow = V(-20, 0, 0), RightElbow = V(-20, 0, 0) } },
})

-- strides a second, and how much of the run is left: he brakes into the plant
local CADENCE = 1.8
function DropActor.running(s: number): number
	return 1 - Cine.smooth(B.plant - 0.24, B.plant, s)
end
-- studs the run lifts him, twice a stride
function DropActor.bob(s: number): number
	return 0.24 * math.abs(math.sin(2 * math.pi * CADENCE * (s - B.start))) * DropActor.running(s)
end
function DropActor.board(s: number): Pose
	local pose, k = aboard(s), DropActor.running(s)
	if k > 0 then
		local a = 2 * math.pi * CADENCE * (s - B.start)
		local sin, cos = math.sin(a), math.cos(a)
		local run: Pose = {
			Waist = V(-14, 9 * sin, 0), Neck = V(8, -7 * sin, 0),
			LeftHip = V(16 + 40 * sin, 0, 0), RightHip = V(16 - 40 * sin, 0, 0),
			LeftKnee = V(-44 - 34 * cos, 0, 0), RightKnee = V(-44 + 34 * cos, 0, 0), -- folds as the leg swings through
			LeftShoulder = V(4 - 42 * sin, 0, 0), RightShoulder = V(4 + 42 * sin, 0, 0),
			LeftElbow = V(72 - 14 * sin, 0, 0), RightElbow = V(72 + 14 * sin, 0, 0),
		}
		for _, j in JOINTS do
			pose[j] = DropActor.limit(j, pose[j]:Lerp(run[j] or Vector3.zero, k))
		end
	end
	return pose
end

-- ===== out of the hatch and onto the beach =====
local BRACE: Pose = { Waist = V(-14, 6, 0), Neck = V(5, -10, 0), LeftHip = V(61, 0, 0), RightHip = V(53, 0, 0), LeftKnee = V(-88, 0, 0), RightKnee = V(-84, 0, 0), LeftAnkle = V(27, 0, 0), RightAnkle = V(31, 0, 0) }
local LOAD: Pose = { Waist = V(-24, 0, 0), Neck = V(10, 0, 0), LeftHip = V(78, 0, 0), RightHip = V(66, 0, 0), LeftKnee = V(-104, 0, 0), RightKnee = V(-98, 0, 0), LeftAnkle = V(26, 0, 0), RightAnkle = V(32, 0, 0) }
local LEAP: Pose = { Waist = V(-10, 0, 0), Neck = V(6, 0, 0), LeftHip = V(52, 0, 0), RightHip = V(-6, 0, 0), LeftKnee = V(-66, 0, 0), RightKnee = V(-22, 0, 0), RightAnkle = V(-22, 0, 0) }
local REACH: Pose = { Waist = V(-8, 0, 0), Neck = V(-6, 0, 0), LeftHip = V(22, 0, 0), RightHip = V(18, 0, 0), LeftKnee = V(-26, 0, 0), RightKnee = V(-51, 0, 0), LeftAnkle = V(4, 0, 0), RightAnkle = V(31, 0, 0) }
local CRUSH: Pose = { Waist = V(-30, 0, 0), Neck = V(18, 0, 0), LeftHip = V(88, 0, 0), RightHip = V(72, 0, 0), LeftKnee = V(-104, 0, 0), RightKnee = V(-114, 0, 0), LeftAnkle = V(16, 0, 0), RightAnkle = V(40, 0, 0) }
local RECOVER: Pose = { Waist = V(-23, -5, 3), Neck = V(17, -14, -2), LeftHip = V(78, 0, 0), RightHip = V(59, 0, 0), LeftKnee = V(-98, 0, 0), RightKnee = V(-96, 0, 0), LeftAnkle = V(20, 0, 0), RightAnkle = V(37, 0, 0) }
local STAND: Pose = { LeftHip = V(6, 0, 0), RightHip = V(-5, 0, 0), LeftKnee = V(-7, 0, 0), RightKnee = V(-4, 0, 0), LeftAnkle = V(1, 0, 0), RightAnkle = V(9, 0, 0) }

export type Beats = { jump: number, land: number, rise: number, stand: number }
-- seconds from the boots touching to the bottom of the crouch
function DropActor.sink(T: Beats): number
	return math.min(0.12, (T.rise - T.land) * 0.4)
end
function DropActor.landing(T: Beats): Clip
	local sink = DropActor.sink(T)
	return DropActor.clip({
		{ T.jump - 0.15, BRACE },
		{ T.jump, LOAD },
		{ T.jump + (T.land - T.jump) * 0.42, LEAP },
		{ T.land - 0.02, REACH }, -- the legs go out to meet the ground
		{ T.land + sink, CRUSH },
		{ T.rise, RECOVER },
		{ T.stand, STAND },
	}, {
		{ at = T.land + sink, hz = 2.6, damping = 6, pose = { Waist = V(-8, 0, 0), Neck = V(-14, 0, 0) } },
		{ at = T.stand, hz = 1.8, damping = 5, pose = { Waist = V(5, 0, 0), Neck = V(-6, 0, 0), LeftKnee = V(-6, 0, 0), RightKnee = V(-6, 0, 0) } },
	})
end

-- How far below his root the lower boot reaches in this pose, from the suit's own joints (StarterCharacter, studs).
-- Standing the root this high keeps him on the ground through a crouch instead of sinking into it.
function DropActor.reach(pose: Pose): number
	local deepest = 0
	for _, side in { "Left", "Right" } do
		local function bend(joint: string): number
			local v = pose[side .. joint]
			return if v then math.rad(v.X) else 0
		end
		local thigh = bend("Hip")
		local shin = thigh + bend("Knee")
		local sole = shin + bend("Ankle")
		local toeOrHeel = math.max(-0.68 * math.sin(sole), 0.476 * math.sin(sole))
		deepest = math.max(deepest, 1.088 + 0.834 * math.cos(thigh) + 0.758 * math.cos(shin) + 0.27 * math.cos(sole) + toeOrHeel)
	end
	return deepest
end

-- The pack on his back trails the chest by a tenth of a second: degrees it swings out from the straps.
function DropActor.slack(of: Clip, s: number): number
	return math.clamp((of(s - 0.1).Waist.X - of(s).Waist.X) * 0.4, -3, 8)
end

return table.freeze(DropActor)
