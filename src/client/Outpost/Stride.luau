--!strict
-- The lower half of a soldier or trooper you look at, after its animation and its gun hold (GunRig.poseHold): the hips turn
-- to where it goes while the chest stays on its target, the body leans into its speed, and it crouches or slides.
-- Joint Transforms don't replicate, so every client runs this for everyone it sees. Call it inside Posing.each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Posing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Posing"))
local MoveRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("MoveRules"))

local Stride = {}

local LEAN = math.rad(9) -- at a full run
local TWIST = math.rad(50) -- the chest goes ahead of the feet no further
local BACK = 24 -- degrees the chest leans back in a slide
type Joint = { Transform: CFrame }
export type Body = { root: BasePart, animator: Animator?, joints: { [string]: Joint }, turn: number, lean: Vector3, low: { [string]: number }, own: number }

function Stride.body(character: Instance): Body?
	local root, humanoid = character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return nil
	end
	local joints = {}
	for _, limb in character:GetChildren() do
		for _, j in if limb:IsA("BasePart") then limb:GetChildren() else {} do
			if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then
				joints[j.Name] = j :: any
			end
		end
	end
	if not (joints.Root and joints.Waist and joints.LeftHip and joints.RightHip and joints.LeftKnee and joints.RightKnee and joints.LeftAnkle and joints.RightAnkle) then
		return nil -- still streaming in
	end
	return { root = root, animator = humanoid:FindFirstChildOfClass("Animator"), joints = joints, turn = 0, lean = Vector3.zero, low = { crouch = 0, slide = 0 }, own = if character:GetAttribute("HighFidelityMotionEnabled") == true then 0 else 1 } -- High-Fidelity clips turn the hips and lean by themselves
end

-- aside: with a gun, how far the target is to the left of the way the body faces (radians); nil without one. The gun hold has
-- just set the waist, so whatever the clip turned the hips by has to be turned back here.
function Stride.pose(b: Body, dt: number, stance: string?, aside: number?)
	if b.animator and b.animator.EvaluationThrottled then
		return -- the animation didn't write the joints this frame: adding to them again would pile up
	end
	local velocity = b.root.CFrame:VectorToObjectSpace(b.root.AssemblyLinearVelocity) * Vector3.new(1, 0, 1)
	local ease = 1 - math.exp(-11 * dt)
	b.turn += (MoveRules.legs(velocity) * b.own - b.turn) * ease
	b.lean = b.lean:Lerp(velocity / MoveRules.RUN * LEAN * b.own, ease)
	for name in b.low do
		b.low[name] += ((if stance == name then 1 else 0) - b.low[name]) * (1 - math.exp(-16 * dt))
	end
	local slide = b.low.slide
	local joints, up = b.joints, 1 - slide -- a slide has its own lean, and its legs point the way it goes
	local swung = 0
	if aside and b.own == 0 then
		local look = joints.Root.Transform.LookVector
		swung = math.atan2(-look.X, -look.Z) - math.clamp(aside, -TWIST, TWIST)
	end
	Posing.set(joints.Root, CFrame.Angles(math.rad(BACK) * slide + b.lean.Z * up, 0, -b.lean.X * up) * CFrame.Angles(0, b.turn, 0) * joints.Root.Transform)
	Posing.set(joints.Waist, CFrame.Angles(math.rad(-BACK) * 0.7 * slide, -b.turn - swung, 0) * joints.Waist.Transform)
	for name, amount in b.low do
		if amount > 0.01 then
			for joint, v in MoveRules.POSES[name] do
				local x = v.X - (if name == "slide" and joint:find("Hip") then BACK else 0)
				local walked = if name == "crouch" then joints[joint].Transform.Rotation:Lerp(CFrame.identity, 0.55) else CFrame.identity -- some of the walk shows through
				Posing.set(joints[joint], joints[joint].Transform:Lerp(CFrame.Angles(math.rad(x), 0, 0) * walked, amount))
			end
		end
	end
end

return Stride
