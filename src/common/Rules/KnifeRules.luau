--!strict
-- The knife (owner, 2026-12-24: like Call of Duty Warzone, and nothing hurts you while it plays). Two takedowns: face to face and from
-- behind. Both are timed in seconds and placed from the attacker's root, looking along -Z; the two bodies have the same size. Pure.
-- Bodies are joint degrees (DropActor.clip); the attacker's hands are places, and his arms follow (GunRig.solveArm).
local Cine = require(script.Parent:WaitForChild("Cine"))
local DropActor = require(script.Parent:WaitForChild("DropActor"))
local V = Vector3.new

local KnifeRules = {}
KnifeRules.REACH = 9 -- studs to the middle of the enemy
KnifeRules.WIDE = 45 -- degrees off where you look
KnifeRules.STEP = 2.2 -- studs up or down between the two of you: more is a ledge
KnifeRules.CLOSE = 0.16 -- seconds you take to get to him
KnifeRules.EVERY = 3 -- seconds from the end of one to the next
KnifeRules.BLADE = 25 -- degrees the blade stands off the forearm

-- Who it is for: the nearest one in front. eye, look: yours. at: where each stands.
function KnifeRules.choose(eye: Vector3, look: Vector3, at: { Vector3 }): number?
	local best, least = nil, math.huge
	local flat = (look * V(1, 0, 1))
	for i, spot in at do
		local to = (spot - eye) * V(1, 0, 1)
		local away = to.Magnitude
		if away < least and away <= KnifeRules.REACH and math.abs(spot.Y - eye.Y) <= KnifeRules.STEP and (away < 0.5 or math.deg(flat:Angle(to)) <= KnifeRules.WIDE) then
			best, least = i, away
		end
	end
	return best
end

-- From behind if he looks the way you come from.
function KnifeRules.kind(look: Vector3, his: Vector3): "Front" | "Back"
	return if (look * V(1, 0, 1)).Unit:Dot((his * V(1, 0, 1)).Unit) > 0.35 then "Back" else "Front"
end

type Hand = { place: Cine.Track, turn: Cine.Track }
local function hand(keys: { { any } }): Hand
	local place, turn = {}, {}
	for i, k in keys do
		place[i], turn[i] = { k[1], k[2] }, { k[1], k[3] }
	end
	return { place = Cine.track(place), turn = Cine.track(turn) }
end
-- The hand hangs at zero; 90 about X points the arm ahead, Y turns it to the left.
function KnifeRules.hand(h: Hand, s: number): CFrame
	local r = h.turn(s)
	return CFrame.new(h.place(s)) * CFrame.fromOrientation(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

export type Take = {
	apart: number, -- studs between the two
	stabs: { number }, kill: number, ends: number, -- seconds
	actor: DropActor.Clip, victim: DropActor.Clip, right: Hand, left: Hand,
	eye: Cine.Track, look: Cine.Track, -- the camera, on the right side; mirrored when there is no room
}

local R0, L0 = V(1.38, -0.94, -0.1), V(-1.38, -0.94, -0.1)
local EASY = { LeftHip = V(8, 0, 0), RightHip = V(-6, 0, 0), LeftKnee = V(-10, 0, 0), RightKnee = V(-6, 0, 0), RightAnkle = V(8, 0, 0) }
local LUNGE = { Waist = V(-14, 14, 0), Neck = V(6, -10, 0), LeftHip = V(44, 0, 0), LeftKnee = V(-46, 0, 0), LeftAnkle = V(4, 0, 0), RightHip = V(-24, 0, 0), RightKnee = V(-14, 0, 0), RightAnkle = V(26, 0, 0) }
local DRIVE = { Waist = V(-18, -12, 0), Neck = V(8, 10, 0), LeftHip = V(52, 0, 0), LeftKnee = V(-58, 0, 0), LeftAnkle = V(6, 0, 0), RightHip = V(-28, 0, 0), RightKnee = V(-10, 0, 0), RightAnkle = V(28, 0, 0) }
local WIND = { Waist = V(-4, -26, 0), Neck = V(2, 22, 0), LeftHip = V(38, 0, 0), LeftKnee = V(-40, 0, 0), RightHip = V(-18, 0, 0), RightKnee = V(-16, 0, 0), RightAnkle = V(24, 0, 0) }

KnifeRules.TAKES = table.freeze({
	Front = {
		apart = 2.7, stabs = { 0.42, 1.1 }, kill = 1.24, ends = 1.7,
		actor = DropActor.clip({ { 0, EASY }, { 0.2, WIND }, { 0.42, LUNGE }, { 0.7, DRIVE }, { 0.92, WIND }, { 1.1, LUNGE }, { 1.26, DRIVE }, { 1.7, EASY } }, {
			{ at = 0.42, hz = 5, damping = 11, pose = { Waist = V(-5, 5, 0), Neck = V(-7, 0, 3) } },
			{ at = 1.1, hz = 5, damping = 10, pose = { Waist = V(-7, 6, 0), Neck = V(-9, 0, -3) } },
		}),
		victim = DropActor.clip({
			{ 0, { Waist = V(-4, 0, 0) } },
			{ 0.2, { Waist = V(16, 8, 0), Neck = V(-10, 0, 0), LeftShoulder = V(48, 0, -18), RightShoulder = V(40, 0, 18), LeftElbow = V(62, 0, 0), RightElbow = V(66, 0, 0), LeftHip = V(-8, 0, 0), RightHip = V(12, 0, 0) } },
			{ 0.42, { Waist = V(20, 6, 0), Neck = V(-14, 0, 0), LeftShoulder = V(66, 0, -26), RightShoulder = V(58, 0, 26), LeftElbow = V(40, 0, 0), RightElbow = V(46, 0, 0) } },
			{ 0.62, { Waist = V(-26, -6, 0), Neck = V(18, 0, 6), LeftShoulder = V(74, 0, 6), RightShoulder = V(64, 0, -6), LeftElbow = V(30, 0, 0), RightElbow = V(24, 0, 0), LeftHip = V(30, 0, 0), RightHip = V(26, 0, 0), LeftKnee = V(-34, 0, 0), RightKnee = V(-30, 0, 0) } }, -- folds over the blade
			{ 1.0, { Waist = V(-14, -4, 0), Neck = V(-12, 0, 10), LeftShoulder = V(34, 0, -8), RightShoulder = V(26, 0, 10), LeftElbow = V(34, 0, 0), RightElbow = V(20, 0, 0), LeftHip = V(34, 0, 0), RightHip = V(30, 0, 0), LeftKnee = V(-46, 0, 0), RightKnee = V(-42, 0, 0) } },
			{ 1.2, { Waist = V(16, 12, 6), Neck = V(22, 0, -18), LeftShoulder = V(20, 0, -30), RightShoulder = V(10, 0, 34), LeftElbow = V(20, 0, 0), RightElbow = V(14, 0, 0), LeftHip = V(40, 0, 0), RightHip = V(38, 0, 0), LeftKnee = V(-60, 0, 0), RightKnee = V(-58, 0, 0) } },
		}, { { at = 0.42, hz = 4, damping = 9, pose = { Waist = V(-9, 0, 0), Neck = V(-14, 0, 4), LeftElbow = V(-16, 0, 0), RightElbow = V(-16, 0, 0) } } }),
		right = hand({
			{ 0, R0, V(0, 0, 0) }, { 0.18, V(1.62, -0.62, 0.62), V(28, 0, 0) }, { 0.32, V(1.2, -0.55, -0.35), V(74, 6, 0) }, { 0.42, V(0.55, -0.3, -1.62), V(97, 12, 0) }, { 0.72, V(0.5, -0.12, -1.52), V(106, 14, 0) },
			{ 0.86, V(1.4, 0.35, -0.35), V(104, -6, 0) }, { 0.98, V(1.62, 0.98, 0.1), V(118, -12, 0) }, { 1.1, V(0.62, 0.98, -1.6), V(98, 20, 0) }, { 1.24, V(0.58, 0.9, -1.55), V(96, 26, 0) }, { 1.42, V(1.3, -0.1, -0.7), V(62, 0, 0) }, { 1.7, R0, V(6, 0, 0) },
		}),
		left = hand({
			{ 0, L0, V(0, 0, 0) }, { 0.2, V(-0.85, 0.72, -1.62), V(96, -6, 0) }, { 0.72, V(-0.8, 0.62, -1.5), V(94, -4, 0) }, { 1.1, V(-0.72, 0.8, -1.45), V(98, -4, 0) }, { 1.24, V(-0.8, 0.5, -1.75), V(92, -4, 0) }, { 1.45, V(-1.2, -0.2, -0.9), V(50, 0, 0) }, { 1.7, L0, V(4, 0, 0) },
		}),
		eye = Cine.track({ { 0, V(4.4, 1.5, 3.2) }, { 0.3, V(5.7, 1.1, 0.1) }, { 1.1, V(5.2, 0.4, -2.3) }, { 1.7, V(5.0, 0.9, -1.2) } }),
		look = Cine.track({ { 0, V(0, 0.6, -1.6) }, { 0.3, V(0, 0.45, -1.35) }, { 1.1, V(0, 0.55, -1.5) }, { 1.7, V(0, 0.6, -1.6) } }),
	},
	Back = {
		apart = 1.55, stabs = { 0.5 }, kill = 1.04, ends = 1.5,
		actor = DropActor.clip({ { 0, EASY }, { 0.22, WIND }, { 0.5, LUNGE }, { 0.8, DRIVE }, { 0.98, WIND }, { 1.5, EASY } }, {
			{ at = 0.5, hz = 5, damping = 11, pose = { Waist = V(-5, 5, 0), Neck = V(-7, 0, 3) } },
		}),
		victim = DropActor.clip({
			{ 0, { Waist = V(-4, 0, 0) } },
			{ 0.24, { Waist = V(16, -6, 0), Neck = V(26, 0, 8), LeftShoulder = V(60, 0, -14), RightShoulder = V(-6, 0, 14), LeftElbow = V(86, 0, 0), RightElbow = V(24, 0, 0), LeftHip = V(16, 0, 0), RightHip = V(8, 0, 0), LeftKnee = V(-18, 0, 0), RightKnee = V(-12, 0, 0) } }, -- pulled back by the head
			{ 0.5, { Waist = V(20, -8, 0), Neck = V(28, 0, 14), LeftShoulder = V(96, 0, -10), RightShoulder = V(-22, 0, 24), LeftElbow = V(78, 0, 0), RightElbow = V(12, 0, 0), LeftHip = V(18, 0, 0), RightHip = V(12, 0, 0), LeftKnee = V(-22, 0, 0), RightKnee = V(-18, 0, 0) } },
			{ 0.82, { Waist = V(8, -4, 4), Neck = V(20, 0, 20), LeftShoulder = V(46, 0, -20), RightShoulder = V(-6, 0, 12), LeftElbow = V(50, 0, 0), RightElbow = V(10, 0, 0), LeftHip = V(34, 0, 0), RightHip = V(30, 0, 0), LeftKnee = V(-48, 0, 0), RightKnee = V(-44, 0, 0) } },
			{ 1.1, { Waist = V(-20, 0, 0), Neck = V(-10, 0, 20), LeftHip = V(48, 0, 0), RightHip = V(44, 0, 0), LeftKnee = V(-70, 0, 0), RightKnee = V(-66, 0, 0) } },
		}, { { at = 0.5, hz = 4.5, damping = 9, pose = { Waist = V(6, 0, 0), Neck = V(8, 0, -8), LeftElbow = V(-16, 0, 0), RightElbow = V(-16, 0, 0) } } }),
		right = hand({
			{ 0, R0, V(0, 0, 0) }, { 0.22, V(1.75, 0.4, 0.4), V(70, 10, 0) }, { 0.38, V(1.75, 0.9, -0.3), V(96, 24, 0) }, { 0.5, V(1.18, 0.86, -1.02), V(96, 66, 0) }, { 0.82, V(1.1, 0.8, -1.08), V(92, 74, 0) }, { 1.0, V(1.12, 0.8, -1.05), V(92, 82, 0) },
			{ 1.1, V(1.6, 0.7, -0.6), V(92, 30, 0) }, { 1.26, V(1.6, -0.3, -0.3), V(50, 0, 0) }, { 1.5, R0, V(6, 0, 0) },
		}),
		left = hand({
			{ 0, L0, V(0, 0, 0) }, { 0.22, V(-0.98, 1.3, -1.15), V(110, -10, 0) }, { 0.5, V(-0.95, 1.25, -0.98), V(112, -10, 0) }, { 0.84, V(-0.9, 1.15, -1.02), V(108, -10, 0) }, { 1.02, V(-0.8, 0.6, -1.5), V(94, -6, 0) }, { 1.24, V(-1.2, -0.2, -0.8), V(50, 0, 0) }, { 1.5, L0, V(4, 0, 0) },
		}),
		eye = Cine.track({ { 0, V(4.4, 1.5, 3.2) }, { 0.3, V(5.2, 1.5, -2.6) }, { 0.98, V(4.3, 1.1, -4.2) }, { 1.5, V(4.8, 1, -2.4) } }),
		look = Cine.track({ { 0, V(0, 0.6, -1) }, { 0.3, V(0, 0.65, -0.8) }, { 0.98, V(0, 0.7, -0.9) }, { 1.5, V(0, 0.6, -1) } }),
	},
}) :: { [string]: Take }

return table.freeze(KnifeRules)
