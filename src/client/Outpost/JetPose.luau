--!strict
-- A jet trooper as you see it (JetRules; server/Jets says what it does in the attribute Jet): leaning into its flight, the sword up before
-- a dive, the cut, and a moment on one knee. And its engines: flames, light and sound. Called by Outpost/Troopers inside Posing.each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local Posing = require(Shared:WaitForChild("Posing"))
local SwordKit = require(Shared:WaitForChild("SwordKit"))
local MoveRules = require(Shared:WaitForChild("Rules"):WaitForChild("MoveRules"))
local SwordRules = require(Shared.Rules:WaitForChild("SwordRules"))
local Arc = require(script.Parent:WaitForChild("Arc"))
local BotVoice = require(script.Parent:WaitForChild("BotVoice"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local JetPose = {}
local V, rad = Vector3.new, math.rad
type Flame = { fire: ParticleEmitter, smoke: ParticleEmitter }
export type Body = {
	robot: Model, root: BasePart, size: number, joints: { [string]: any }, right: GunRig.Arm, left: GunRig.Arm, flames: { Flame }, glow: PointLight, drive: SoundRecipes.Handle,
	arc: Arc.Arc, was: string, since: number, late: number, tilt: number, legs: number, down: number, power: number, lean: Vector3, hand: CFrame,
}
local CHEST = CFrame.new(0, 0.75, 0)
-- the sword from the chest: hanging back, over the shoulder, trailing in the dive, point on the ground
local READY = CFrame.new(1.25, -0.9, -0.3) * CFrame.Angles(rad(-38), rad(-18), 0)
local HIGH = CFrame.new(0.9, 1.55, 0.2) * CFrame.Angles(rad(118), 0, rad(-14))
local BACK = CFrame.new(1.35, -0.1, 0.7) * CFrame.Angles(rad(160), rad(24), 0)
local REST = CFrame.new(0.85, -0.6, -1.15) * CFrame.Angles(rad(-62), rad(12), 0)

function JetPose.new(robot: Model): Body?
	local root, torso = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChild("UpperTorso")
	local right, left = GunRig.getArm(robot, "Right"), GunRig.getArm(robot, "Left")
	local joints: { [string]: any } = {}
	for _, limb in robot:GetChildren() do
		for _, j in if limb:IsA("BasePart") then limb:GetChildren() else {} do
			if j:IsA("Motor6D") then
				joints[j.Name] = j
			end
		end
	end
	if not (root and root:IsA("BasePart") and torso and right and left and joints.Root and joints.Waist and joints.Neck and joints.LeftAnkle and joints.RightAnkle and joints.LeftKnee and joints.RightKnee and joints.LeftHip and joints.RightHip) then
		return nil -- still streaming in
	end
	local size = robot:GetScale()
	local flames = {}
	for _, nozzle in torso:GetChildren() do
		if nozzle.Name == "Nozzle" then
			local fire = Instance.new("ParticleEmitter")
			fire.Texture, fire.LightEmission, fire.LightInfluence, fire.Rate, fire.Lifetime, fire.Speed = "rbxasset://textures/particles/fire_main.dds", 1, 0, 60, NumberRange.new(0.14, 0.24), NumberRange.new(16, 22)
			fire.Size, fire.Color = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 * size), NumberSequenceKeypoint.new(0.25, 1.15 * size), NumberSequenceKeypoint.new(1, 0.1) }), ColorSequence.new(Color3.fromRGB(190, 230, 255), Color3.fromRGB(255, 110, 30))
			fire.SpreadAngle, fire.Transparency, fire.LockedToPart, fire.Rotation, fire.Parent = Vector2.new(4, 4), NumberSequence.new(0.1, 1), true, NumberRange.new(0, 360), nozzle
			local smoke = Instance.new("ParticleEmitter")
			smoke.Texture, smoke.Rate, smoke.Lifetime, smoke.Speed, smoke.Drag = "rbxasset://textures/particles/smoke_main.dds", 14, NumberRange.new(0.5, 1), NumberRange.new(6, 10), 3
			smoke.Size, smoke.Color, smoke.Transparency = NumberSequence.new(0.5, 2.2), ColorSequence.new(Color3.fromRGB(70, 66, 68)), NumberSequence.new(0.72, 1)
			smoke.SpreadAngle, smoke.Rotation, smoke.Parent = Vector2.new(10, 10), NumberRange.new(0, 360), nozzle
			table.insert(flames, { fire = fire, smoke = smoke })
		end
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = Color3.fromRGB(255, 130, 60), 16, 2, torso
	return {
		robot = robot, root = root, size = size, joints = joints, right = right, left = left, flames = flames, glow = glow, drive = SoundRecipes.play("JetDrive", root, 1, 0.4),
		arc = Arc.new(SwordKit.RED), was = "fly", since = 0, late = 0, tilt = 0, legs = 0, down = 0, power = 1, lean = Vector3.zero, hand = READY,
	}
end

function JetPose.stop(b: Body)
	SoundRecipes.fade(b.drive, 0.35)
	Arc.destroy(b.arc)
	b.glow.Enabled = false
	for _, f in b.flames do
		f.fire.Enabled, f.smoke.Enabled = false, false
	end
end

function JetPose.pose(b: Body, dt: number)
	local size, root = b.size, b.root
	local now = (b.robot:GetAttribute("Jet") :: string?) or "fly"
	if now == "cut" and b.was == "dive" and b.since < b.late then
		now = "dive" -- the server is ahead of what you see: the blade waits until it is really there
	end
	if now ~= b.was then
		b.was, b.since = now, 0
		if now == "wind" then
			SoundRecipes.play("JetWarns", root)
			BotVoice.say(root, "Dive")
		elseif now == "dive" then
			SoundRecipes.play("JetDives", root)
			b.late = math.huge
		elseif now == "cut" then
			SoundRecipes.play("Slash", root, 2)
		end
	end
	b.since += dt
	if b.was == "dive" and b.robot:GetAttribute("Jet") ~= "dive" and b.late == math.huge then
		b.late = b.since + 0.12
	end
	local function to(rate: number): number
		return 1 - math.exp(-rate * dt)
	end
	local own = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	b.lean = b.lean:Lerp(own, to(6))
	local grounded = now == "rest" or now == "cut" and b.since > 0.3
	local tilt = if now == "dive" then -1.05 elseif now == "wind" then 0.22 elseif grounded then -0.12 else math.clamp(b.lean.Z * 0.02, -0.55, 0.35)
	b.tilt += (tilt - b.tilt) * to(if now == "dive" then 20 else 8)
	b.down += ((if grounded then 1 else 0) - b.down) * to(12)
	b.legs += ((if now == "dive" then 1 elseif grounded then 0 else 0.55) - b.legs) * to(9)
	b.power += ((if now == "dive" then 1.7 elseif now == "wind" then 1.25 elseif grounded then 0.12 else 1) - b.power) * to(10)
	for _, f in b.flames do
		f.fire.Rate, f.smoke.Rate = 85 * b.power, 14 * b.power
		f.fire.Speed = NumberRange.new(16 * b.power, 23 * b.power)
	end
	b.glow.Brightness = 2 * b.power * (0.85 + 0.15 * math.noise(os.clock() * 14, root.Position.X))
	for i, p in b.drive.players do
		if p.Parent then
			p.PlaybackSpeed = (if i == 1 then 1.5 else 2.8) * (0.75 + 0.3 * b.power)
		end
	end

	local bob = 0.12 * math.sin(os.clock() * 3.1) * (1 - b.down)
	Posing.set(b.joints.Root, CFrame.new(0, (bob - MoveRules.DROP.crouch * b.down) * size, 0) * CFrame.Angles(b.tilt, 0, math.clamp(-b.lean.X * 0.014, -0.3, 0.3)))
	local swing = if now == "cut" then (SwordRules.body(1, b.since)) else 0
	Posing.set(b.joints.Waist, CFrame.Angles(-0.1 * b.tilt, -swing, 0))
	Posing.set(b.joints.Neck, CFrame.Angles(-b.tilt * 0.75, swing * 0.7, 0)) -- it keeps looking at you
	for _, side in { "Left", "Right" } do
		local more = if side == "Left" then 1 else 0.55
		local kneel = MoveRules.POSES.crouch
		local function set(joint: string, air: number)
			Posing.set(b.joints[side .. joint], CFrame.Angles(rad(air * (1 - b.down) + kneel[side .. joint].X * b.down), 0, 0))
		end
		set("Hip", 14 * more - 26 * b.legs)
		set("Knee", -22 - 38 * more * (1 - b.legs * 0.6))
		set("Ankle", -34)
	end

	local chest = root.CFrame * CFrame.new(0, (bob - MoveRules.DROP.crouch * b.down) * size, 0) * CFrame.Angles(b.tilt * (if now == "cut" then 0.4 else 1), 0, 0) * CFrame.new(CHEST.Position * size)
	local goal: CFrame
	local function at(swept: number): CFrame
		local hand = SwordRules.pose(1, swept)
		return chest * (hand.Rotation + hand.Position * size)
	end
	if now == "cut" then
		goal = SwordRules.pose(1, SwordRules.swept(1, b.since))
		b.hand = goal
		Arc.set(b.arc, 1, b.since, size, at)
	else
		Arc.set(b.arc, 1, 9, size, at)
		b.hand = b.hand:Lerp(if now == "wind" then HIGH elseif now == "dive" then BACK elseif now == "rest" then REST else READY, to(if now == "wind" then 14 else 10))
		goal = b.hand
	end
	GunRig.solveArm(b.right, chest * (goal.Rotation + goal.Position * size), chest:VectorToWorldSpace(V(1, -0.6, 0.4)))
	local off = if now == "wind" then CFrame.new(-1.1, 0.2, -1.5) elseif now == "dive" then CFrame.new(-1.3, -0.3, 0.8) elseif b.down > 0.5 then CFrame.new(-0.8, -0.9, -0.7) else CFrame.new(-1.6, -0.55, -0.35)
	GunRig.solveArm(b.left, chest * (off.Rotation + off.Position * size), chest:VectorToWorldSpace(V(-1, -0.6, 0.3)))
end

return JetPose
