--!strict
--[[
	GunRig — Motor6D rig for the Plasma Machine Gun held by an R15 character.

	Gun parts (exported from Blender; each origin sits on its real hinge/mount,
	and PrepareGunTool aligns every pivot's axes to the gun: +X gauge side,
	+Y up, +Z toward the stock, muzzle along -Z):

	  UpperTorso ──GunGrip──> MainReceiver ............ gun root
	                          ├─ FeedCover ............ pops up + slides forward on reload
	                          ├─ AmmoBox .............. dumped / new magazine comes in
	                          │   └─ AmmoBelt ......... rides with the box; cycles while firing
	                          ├─ CoverButton .......... pressed to open / close the cover
	                          └─ ChargingHandle ....... spare (not in the reload yet)
	  <Part>_<Material> meshes are welded to <Part>.

	Because the gun hangs off UpperTorso through Motor6Ds, one character
	animation (Animation Editor on the R15 rig) can key the arms AND every
	moving gun part together: pose path HumanoidRootPart > LowerTorso >
	UpperTorso > MainReceiver > FeedCover / AmmoBox > AmmoBelt / CoverButton.

	Server: buildJoints() once per tool clone, attachGrip()/detachGrip() on
	equip/unequip (joints must exist server-side so every client sees the gun
	held). Client: bind() + step()/cycleBelt()/setBeltVisible() for local-only
	visuals (C0/Transparency writes from the client don't replicate).
]]

local GunRig = {}

GunRig.ROOT = "MainReceiver"
GunRig.GRIP = "GunGrip"
-- ===== held pose (what other players and the drop's avatar copy show) =====
-- Shouldered rifle, from the user's reference (2026-12-20): stock in the right
-- shoulder pocket, chest turned right so the left arm reaches under the barrel,
-- head turned back to the target. Tuned on a blocky avatar (UpperTorso
-- 1.85 x 1.62 x 1.43, arms 0.82 + 0.71). Placed from the torso's size, so a deep
-- torso doesn't swallow the stock. The owner's client re-aims GunGrip.C0 to its
-- camera every frame, so anything that needs the held pose reads restC0, never
-- the live C0.
GunRig.BLADE = math.rad(40) -- chest turn; the avatar waist joint limit is about 40
local STOCK_TO_PIVOT = 0.47 -- along the bore: stock butt (MainReceiver z -1.49) to the pivot (z -1.02)

function GunRig.restC0(upperTorso: BasePart): CFrame
	local s = upperTorso.Size
	local bore = Vector3.new(-math.sin(GunRig.BLADE), 0, -math.cos(GunRig.BLADE)) -- body-forward, seen from the turned chest
	local butt = Vector3.new(0.2 * s.X, 0.33 * s.Y, -0.5 * s.Z + 0.12)
	return CFrame.new(butt + bore * STOCK_TO_PIVOT) * CFrame.Angles(0, GunRig.BLADE, 0)
end

-- Pull a target back along the shoulder-to-wrist ray only when needed.
function GunRig.reachCorrection(origin: Vector3, target: Vector3, limit: number): Vector3
	local delta = target - origin
	local distance = delta.Magnitude
	if distance <= limit or distance < 1e-5 then return Vector3.zero end
	return delta * (limit / distance - 1)
end

local motion = require(game:GetService("ReplicatedStorage").Shared.Config.WeaponMotion)
type Sample = {offset: CFrame, elbow: number}

local function sample(clip: {Sample}, progress: number): (CFrame, number)
	local cursor = math.clamp(progress, 0, 1) * (#clip - 1)
	local index = math.min(math.floor(cursor) + 1, #clip - 1)
	local a, b = clip[index], clip[index + 1]
	local fraction = cursor - (index - 1)
	return a.offset:Lerp(b.offset, fraction), a.elbow + (b.elbow - a.elbow) * fraction
end

function GunRig.drawC0(ready: CFrame, progress: number): (CFrame, number)
	local delta, elbow = sample(motion.Raise, progress)
	return ready * delta, elbow
end

function GunRig.kick(seconds: number): (CFrame, number)
	return sample(motion.Kick, seconds / 0.2)
end

function GunRig.breathe(seconds: number): (CFrame, number)
	return sample(motion.Breathe, (seconds % 3.6) / 3.6)
end

-- hand frame: fingers (hand -Y) along `fingers`, hand +X as close to `x` as possible
local function handCF(pos: Vector3, fingers: Vector3, x: Vector3): CFrame
	local y = -fingers.Unit
	return CFrame.fromMatrix(pos, (x - y * x:Dot(y)).Unit, y)
end
-- Hand targets in MainReceiver space (+Z = muzzle, -X = the gun's right side).
-- Right: on the pistol grip at the trigger, palm toward the gun. Left: palm up under
-- the barrel just ahead of the ammo box (further forward is out of R15 arm reach).
GunRig.GRIPS = {
	Right = handCF(Vector3.new(-0.06, -0.26, -0.97), Vector3.new(0.3, -0.35, 0.9), Vector3.new(-1, 0, 0)),
	Left = handCF(Vector3.new(0.04, -0.35, 0.065), Vector3.new(-0.55, 0.1, 0.85), Vector3.new(0, 1, 0)),
}
-- elbow hints in UpperTorso space: right elbow out to the side, left elbow under the gun
GunRig.HOLD_POLES = { Right = Vector3.new(0.28, -1, 0.1), Left = Vector3.new(-0.18, -1, 0.05) }

local JOINT_PARENT: { [string]: string } = {
	FeedCover = "MainReceiver",
	AmmoBox = "MainReceiver",
	CoverButton = "MainReceiver",
	ChargingHandle = "MainReceiver",
	AmmoBelt = "AmmoBox",
}

-- one canister pitch along the belt, studs at 1:1 (24 ref px = 0.0358 m at 0.28 m/stud)
local BELT_PITCH = 0.1279
-- the v12 belt arcs out of the box and enters the feed throat at ~41deg from
-- vertical (toward the receiver), so each feed step slides along that line
local BELT_FEED_DIR = Vector3.new(0.75, 0.66, 0).Unit
local BELT_STEP_MAX = 0.08
local BELT_STEP_MIN = 0.03
local BELT_SHAKE = 0.012
local SHAKE_DECAY_PER_SEC = 10

local function groupOf(name: string): string
	return string.match(name, "^([%w]+)_[%w]+$") or name
end

local function rootOf(container: Instance): BasePart
	local root = container:FindFirstChild(GunRig.ROOT)
	assert(root and root:IsA("BasePart"), "GunRig: no MainReceiver part")
	return root :: BasePart
end

--- Server, once per tool clone (before it's handed to a player): Motor6Ds
--- between the gun parts around each part's hinge, welds for the
--- per-material meshes, and physics flags for a held, massless gun.
function GunRig.buildJoints(container: Instance)
	local root = rootOf(container)
	if root:GetAttribute("GunRigBuilt") then return end
	for side, cf in GunRig.GRIPS do
		local att = root:FindFirstChild(side .. "GripAtt")
		if att and att:IsA("Attachment") then att.CFrame = cf end
	end

	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			d.CastShadow = false
		end
	end

	local jointed: { [BasePart]: boolean } = {}
	for childName, parentName in JOINT_PARENT do
		local child = container:FindFirstChild(childName)
		local parent = container:FindFirstChild(parentName)
		if child and child:IsA("BasePart") and parent and parent:IsA("BasePart") then
			local hinge = child:GetPivot()
			local m = Instance.new("Motor6D")
			m.Name = childName -- Animator matches a pose to the joint whose Part1 has the pose's name
			m.C0 = parent.CFrame:ToObjectSpace(hinge)
			m.C1 = child.CFrame:ToObjectSpace(hinge)
			m.Part0 = parent
			m.Part1 = child
			m.Parent = parent
			jointed[child] = true
		end
	end

	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and not jointed[d] then
			local target = container:FindFirstChild(groupOf(d.Name))
			if not (target and target:IsA("BasePart")) or target == d then target = root end
			local w = Instance.new("WeldConstraint")
			w.Name = "RigWeld"
			w.Part0 = target :: BasePart
			w.Part1 = d
			w.Parent = d
		end
	end
	root:SetAttribute("GunRigBuilt", true)
end

--- Server: joins the gun to the character. gripC0 is the gun pivot in UpperTorso space.
function GunRig.attachGrip(container: Instance, upperTorso: BasePart, gripC0: CFrame): Motor6D
	local root = rootOf(container)
	local grip = root:FindFirstChild(GunRig.GRIP) :: Motor6D?
	if not grip then
		grip = Instance.new("Motor6D")
		;(grip :: Motor6D).Name = GunRig.GRIP
	end
	local g = grip :: Motor6D
	g.C0 = gripC0
	g.C1 = root.CFrame:ToObjectSpace(root:GetPivot())
	g.Part0 = upperTorso
	g.Part1 = root
	g.Parent = root
	return g
end

function GunRig.detachGrip(container: Instance)
	local root = container:FindFirstChild(GunRig.ROOT)
	local grip = root and root:FindFirstChild(GunRig.GRIP)
	if grip then grip:Destroy() end
end

export type Rig = {
	container: Instance,
	root: BasePart,
	grip: Motor6D?,
	gripBaseC0: CFrame,
	motors: { [string]: Motor6D },
	baseC0: { [string]: CFrame },
	beltParts: { BasePart },
	scale: number,
	beltT: number, -- 0..1 progress of the current one-canister feed step (1 = idle)
	beltStep: number,
	shake: number,
	beltVisible: boolean,
	-- per-motor pose offsets (reload animation), composed after the base C0
	offsets: { [string]: CFrame },
}

--- Client: finds the joints the server built (no creation).
function GunRig.bind(container: Instance): Rig
	local root = rootOf(container)
	local motors: { [string]: Motor6D } = {}
	local baseC0: { [string]: CFrame } = {}
	for _, d in container:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 and d.Name ~= GunRig.GRIP then
			motors[d.Name] = d
			baseC0[d.Name] = d.C0
		end
	end
	local beltParts: { BasePart } = {}
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") and groupOf(d.Name) == "AmmoBelt" then table.insert(beltParts, d) end
	end
	local grip = root:FindFirstChild(GunRig.GRIP) :: Motor6D?
	return {
		container = container,
		root = root,
		grip = grip,
		gripBaseC0 = if grip then grip.C0 else CFrame.identity,
		motors = motors,
		baseC0 = baseC0,
		beltParts = beltParts,
		scale = (container:GetAttribute("GunScale") :: number?) or 1,
		beltT = 1,
		beltStep = BELT_STEP_MAX,
		shake = 0,
		beltVisible = true,
		offsets = {},
	}
end

--- One belt feed step: slide up one canister pitch, then snap back (identical
--- canister spacing hides the snap), with a short shake. `interval` = time
--- between shots, so faster fire rates feed faster.
function GunRig.cycleBelt(rig: Rig, interval: number)
	rig.beltStep = math.clamp(interval * 0.6, BELT_STEP_MIN, BELT_STEP_MAX)
	rig.beltT = 0
	rig.shake = 1
end

--- Per-frame belt feed + shake (writes C0, so it layers on top of animations,
--- which write Transform).
function GunRig.step(rig: Rig, dt: number)
	if rig.beltT < 1 then rig.beltT = math.min(1, rig.beltT + dt / rig.beltStep) end
	rig.shake = math.max(0, rig.shake - dt * SHAKE_DECAY_PER_SEC)
	local belt = rig.motors.AmmoBelt
	if belt then
		local t = rig.beltT
		local feed = if t < 1 then BELT_PITCH * rig.scale * (1 - (1 - t) * (1 - t)) else 0
		local s = BELT_SHAKE * rig.scale * rig.shake
		local jitter = if s > 0
			then CFrame.new((math.random() - 0.5) * 2 * s, 0, (math.random() - 0.5) * 2 * s)
				* CFrame.Angles(0, 0, (math.random() - 0.5) * 0.06 * rig.shake)
			else CFrame.identity
		belt.C0 = rig.baseC0.AmmoBelt * (rig.offsets.AmmoBelt or CFrame.identity) * jitter * CFrame.new(BELT_FEED_DIR * feed)
	end
	local box = rig.motors.AmmoBox
	if box then
		local s = BELT_SHAKE * 0.3 * rig.scale * rig.shake
		box.C0 = rig.baseC0.AmmoBox
			* (rig.offsets.AmmoBox or CFrame.identity)
			* CFrame.new((math.random() - 0.5) * 2 * s, (math.random() - 0.5) * 2 * s, 0)
	end
	for _, name in { "FeedCover", "CoverButton" } do
		local m = rig.motors[name]
		if m then m.C0 = rig.baseC0[name] * (rig.offsets[name] or CFrame.identity) end
	end
end

--- Shows/hides the belt locally (an empty magazine has no belt left in it).
function GunRig.setBeltVisible(rig: Rig, visible: boolean)
	if rig.beltVisible == visible then return end
	rig.beltVisible = visible
	for _, p in rig.beltParts do
		p.Transparency = if visible then 0 else 1
	end
end

-- ===== R15 arm solver (first-person hands) =====
-- Analytic two-bone IK: puts an R15 hand exactly on a world CFrame by writing
-- the shoulder/elbow/wrist joint Transforms. Call it every frame AFTER the
-- Animator has run (a RenderStep bound after the camera); the next animation
-- step overwrites the transforms, so nothing has to be restored.
-- R15 joints are Motor6Ds on classic avatars and kinematic AnimationConstraints
-- when the avatar joint upgrade is on. Both expose Transform with
--   Part1 = Part0 * C0 * Transform * C1:Inverse()
-- (for AnimationConstraint C0/C1 are its Attachment0/Attachment1 CFrames).
export type Joint = { inst: Instance, c0: CFrame, c1: CFrame }
export type Arm = {
	torso: BasePart,
	shoulder: Joint,
	elbow: Joint,
	wrist: Joint,
	upperLen: number,
	lowerLen: number,
	side: number, -- +1 right, -1 left
}

local function getJoint(part: Instance?, name: string): Joint?
	local j = part and part:FindFirstChild(name)
	if j and j:IsA("Motor6D") then
		return { inst = j, c0 = j.C0, c1 = j.C1 }
	elseif j and j:IsA("AnimationConstraint") then
		local a0, a1 = j.Attachment0, j.Attachment1
		if a0 and a1 then return { inst = j, c0 = a0.CFrame, c1 = a1.CFrame } end
	end
	return nil
end

local function setTransform(j: Joint, t: CFrame)
	(j.inst :: any).Transform = t
end

function GunRig.getArm(character: Model, side: "Right" | "Left"): Arm?
	local torso = character:FindFirstChild("UpperTorso")
	local shoulder = getJoint(character:FindFirstChild(side .. "UpperArm"), side .. "Shoulder")
	local elbow = getJoint(character:FindFirstChild(side .. "LowerArm"), side .. "Elbow")
	local wrist = getJoint(character:FindFirstChild(side .. "Hand"), side .. "Wrist")
	if not (torso and torso:IsA("BasePart") and shoulder and elbow and wrist) then
		return nil
	end
	return {
		torso = torso,
		shoulder = shoulder,
		elbow = elbow,
		wrist = wrist,
		-- joint-to-joint lengths in each limb's own space (scale-aware)
		upperLen = (elbow.c0.Position - shoulder.c1.Position).Magnitude,
		lowerLen = (wrist.c0.Position - elbow.c1.Position).Magnitude,
		side = if side == "Right" then 1 else -1,
	}
end

-- rotation that takes unit vector a onto unit vector b (shortest arc)
local function rotationBetween(a: Vector3, b: Vector3): CFrame
	local d = math.clamp(a:Dot(b), -1, 1)
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then
		if d > 0 then return CFrame.identity end
		local ortho = if math.abs(a.X) < 0.9 then Vector3.xAxis else Vector3.yAxis
		return CFrame.fromAxisAngle(a:Cross(ortho).Unit, math.pi)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(d))
end

-- limb frame: limb's local -Y runs from `top` to `bottom`, front (-Z) as close
-- to `front` as possible; positioned so the limb's top joint sits on `top`
local function limbCFrame(top: Vector3, bottom: Vector3, front: Vector3, topJointLocal: Vector3): CFrame
	local up = (top - bottom).Unit
	local look = front - up * front:Dot(up)
	if look.Magnitude < 1e-4 then look = up:Cross(Vector3.xAxis) end
	look = look.Unit
	local rot = CFrame.fromMatrix(Vector3.zero, look:Cross(up), up)
	return CFrame.new(top) * rot * CFrame.new(-topJointLocal)
end

-- Places the hand on handGoal (world CFrame of the hand part's centre).
-- pole: world-space direction the elbow should point toward.
-- Returns how far the hand had to be pulled back to stay in reach (0 = exact).
local function solve(arm: Arm, handGoal: CFrame, pole: Vector3, firstPerson: boolean?, passes: number): number
	local torsoCF = arm.torso.CFrame
	local S = (torsoCF * arm.shoulder.c0).Position
	local wristTarget = (handGoal * arm.wrist.c1).Position
	local L1, L2 = arm.upperLen, arm.lowerLen
	-- First person hides the upper arms. Move the virtual shoulder with the camera
	-- when aiming beyond normal reach, keeping the visible forearm and wrist intact.
	if firstPerson then
		S -= GunRig.reachCorrection(S, wristTarget, (L1 + L2) * 0.94)
	end
	local toW = wristTarget - S
	local dist = toW.Magnitude
	local dir = if dist > 1e-4 then toW / dist else -torsoCF.UpVector
	local reach = math.clamp(dist, math.abs(L1 - L2) + 1e-3, L1 + L2 - 1e-3)
	local W = S + dir * reach
	local pulled = dist - reach
	local hand = if pulled ~= 0 then handGoal + (W - wristTarget) else handGoal

	-- elbow in the plane of (dir, pole)
	local perp = pole - dir * pole:Dot(dir)
	if perp.Magnitude < 1e-4 then
		local fallback = if math.abs(dir.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		perp = dir:Cross(fallback)
	end
	perp = perp.Unit
	local cosA = math.clamp((L1 * L1 + reach * reach - L2 * L2) / (2 * L1 * reach), -1, 1)
	local sinA = math.sqrt(1 - cosA * cosA)
	local E = S + dir * (cosA * L1) + perp * (sinA * L1)

	-- Rotate about the grip centre, then refine the changed wrist position.
	-- Share excessive flexion with the forearm without letting the palm slide.
	if passes > 0 then
		local axis = -handGoal.UpVector
		local fore = (W - E).Unit
		local bend = math.acos(math.clamp(axis:Dot(fore), -1, 1))
		local excess = bend - math.rad(24)
		if excess > math.rad(1) then
			local amount = math.min(excess * 0.82, math.rad(42)) / bend
			local correction = CFrame.identity:Lerp(rotationBetween(axis, fore), amount)
			local adjusted = CFrame.new(handGoal.Position) * correction * handGoal.Rotation
			return solve(arm, adjusted, pole, firstPerson, passes - 1)
		end
	end

	-- the inside of the elbow faces back toward the shoulder-wrist line
	local upperCF = limbCFrame(S, E, -perp, arm.shoulder.c1.Position)
	-- forearm twist follows the hand: hand's own -Y bent onto the forearm axis
	local foreAxis = (W - E).Unit
	local handRot = hand.Rotation
	local twist = rotationBetween(-handRot.UpVector, foreAxis) * handRot
	local lowerCF = limbCFrame(E, W, twist.LookVector, arm.elbow.c1.Position)

	setTransform(arm.shoulder, arm.shoulder.c0:Inverse() * torsoCF:Inverse() * upperCF * arm.shoulder.c1)
	setTransform(arm.elbow, arm.elbow.c0:Inverse() * upperCF:Inverse() * lowerCF * arm.elbow.c1)
	setTransform(arm.wrist, arm.wrist.c0:Inverse() * lowerCF:Inverse() * hand * arm.wrist.c1)
	return pulled
end

function GunRig.solveArm(arm: Arm, handGoal: CFrame, pole: Vector3, firstPerson: boolean?): number
	return solve(arm, handGoal, pole, firstPerson, 3)
end

-- ===== the held pose on any R15 rig (other players, the drop's avatar copy) =====
export type Hold = {
	torso: BasePart,
	grip: Motor6D,
	waist: Joint?,
	neck: Joint?,
	right: Arm,
	left: Arm,
	rightAtt: Attachment,
	leftAtt: Attachment,
}

function GunRig.getHold(character: Model, container: Instance): Hold?
	local root = container:FindFirstChild(GunRig.ROOT)
	local grip = root and root:FindFirstChild(GunRig.GRIP)
	local rightAtt = root and root:FindFirstChild("RightGripAtt")
	local leftAtt = root and root:FindFirstChild("LeftGripAtt")
	local right, left = GunRig.getArm(character, "Right"), GunRig.getArm(character, "Left")
	if not (grip and grip:IsA("Motor6D") and rightAtt and rightAtt:IsA("Attachment") and leftAtt and leftAtt:IsA("Attachment") and right and left) then
		return nil
	end
	return {
		torso = right.torso,
		grip = grip,
		waist = getJoint(character:FindFirstChild("UpperTorso"), "Waist"),
		neck = getJoint(character:FindFirstChild("Head"), "Neck"),
		right = right,
		left = left,
		rightAtt = rightAtt,
		leftAtt = leftAtt,
	}
end

-- In an external view the shoulders are fixed. Fit the weapon to both wrists
-- in torso space, starting from the authored pose each frame to prevent drift.
local function fitGrip(arm: Arm, attachment: Attachment, root: CFrame): Vector3
	local wrist = (root * attachment.CFrame * arm.wrist.c1).Position
	return GunRig.reachCorrection(arm.shoulder.c0.Position, wrist, (arm.upperLen + arm.lowerLen) * 0.965)
end

-- Every PreSimulation: chest turned by weight x BLADE and the head turned back (on top of
-- waistBase/neckBase, the rig's own pose for those joints), hands on the grips. Roblox
-- IKControl can't do this: it obeys the avatar joint limits (wrist 30 degrees, shoulder
-- cone) and stops short of the grips.
function GunRig.poseHold(h: Hold, weight: number, waistBase: CFrame?, neckBase: CFrame?, desired: CFrame?, opening: number?)
	local turn = GunRig.BLADE * weight
	if h.waist then setTransform(h.waist, (waistBase or CFrame.identity) * CFrame.Angles(0, -turn, 0)) end
	if h.neck then setTransform(h.neck, (neckBase or CFrame.identity) * CFrame.Angles(0, turn, 0)) end
	local pose = desired
	local flex = opening or 0
	if not pose then
		local breath, elbow = GunRig.breathe(time())
		pose = GunRig.restC0(h.torso) * breath
		flex = elbow
	end
	local root = pose * h.grip.C1:Inverse()
	local shift = fitGrip(h.left, h.leftAtt, root)
	shift += fitGrip(h.right, h.rightAtt, root + shift)
	h.grip.C0 = pose + shift
	local torsoCF = h.torso.CFrame
	local rootCF = torsoCF * h.grip.C0 * h.grip.C1:Inverse()
	GunRig.solveArm(h.right, rootCF * h.rightAtt.CFrame, torsoCF:VectorToWorldSpace(GunRig.HOLD_POLES.Right + Vector3.xAxis * flex))
	GunRig.solveArm(h.left, rootCF * h.leftAtt.CFrame, torsoCF:VectorToWorldSpace(GunRig.HOLD_POLES.Left - Vector3.xAxis * flex))
end

return GunRig
