--!strict
-- Moves your pod and your soldier through the real drop bay (Workspace.LongWatch) for DropRide's shots. The parked pod
-- of your lane steps aside for the cutscene's own; the other lane is left alone. This client only.
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))
local DropRide = require(game:GetService("ReplicatedStorage").Shared.Rules.DropRide)
local T = DropRide.T
local V = Vector3.new

type Pose = { [string]: Vector3 }
export type Ride = {
	ship: CFrame,
	pod: (s: number) -> CFrame,
	hatch: (s: number) -> number, -- 1 open, 0 shut
	soldier: (s: number, seat: CFrame) -> (CFrame, Pose, Pose, number),
	step: (s: number, pod: CFrame) -> (),
	destroy: () -> (),
}

local RUN_A: Pose = { LeftHip = V(48, 0, 0), RightHip = V(-22, 0, 0), LeftKnee = V(-62, 0, 0), RightKnee = V(-18, 0, 0), RightShoulder = V(42, 0, 0), LeftShoulder = V(-32, 0, 0), LeftElbow = V(70, 0, 0), RightElbow = V(70, 0, 0), Waist = V(-12, 0, 0) }
local RUN_B: Pose = { RightHip = V(48, 0, 0), LeftHip = V(-22, 0, 0), RightKnee = V(-62, 0, 0), LeftKnee = V(-18, 0, 0), LeftShoulder = V(42, 0, 0), RightShoulder = V(-32, 0, 0), LeftElbow = V(70, 0, 0), RightElbow = V(70, 0, 0), Waist = V(-12, 0, 0) }
-- one hand on the frame, a leg over the sill
local CLIMB: Pose = { LeftHip = V(80, 0, 0), LeftKnee = V(-85, 0, 0), RightHip = V(-8, 0, 0), LeftShoulder = V(95, 0, -14), RightShoulder = V(85, 0, 18), LeftElbow = V(35, 0, 0), RightElbow = V(40, 0, 0), Waist = V(-20, 0, 0) }
local SIT: Pose = { LeftHip = V(87, 0, 0), RightHip = V(87, 0, 0), LeftKnee = V(-87, 0, 0), RightKnee = V(-87, 0, 0), LeftShoulder = V(35, 0, -8), RightShoulder = V(35, 0, 8), LeftElbow = V(55, 0, 0), RightElbow = V(55, 0, 0) }

local function smooth(a: number, b: number, s: number): number
	local u = math.clamp((s - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- nil if the ship isn't in the place: the drop then opens outside.
local function PodRide(parent: Instance, side: DropRide.Side, low: boolean): Ride?
	local ship = ShipLight.present(true)
	local parked = ship and ship:FindFirstChild(if side == "left" then "Pod1" else "Pod2", true)
	if not (ship and ship:IsA("Model") and parked and parked:IsA("Model")) then
		return nil
	end
	local O = ship:GetPivot()
	local fit = DropRide.frame(side, 0):ToObjectSpace(O:ToObjectSpace(parked:GetPivot())) -- the pivot isn't at the tip, and the hatch is turned to the bridge
	local x = if side == "left" then -1 else 1
	local hidden = {}
	for _, d in parked:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		end
	end

	-- light and sparks that ride with the pod: the tunnel has none of its own
	local rig = Instance.new("Part")
	rig.Name, rig.Anchored, rig.CanCollide, rig.CanQuery, rig.CanTouch, rig.Transparency, rig.Size = "RideRig", true, false, false, false, 1, Vector3.one
	local function lamp(y: number, color: Color3, range: number, brightness: number): PointLight
		local a = Instance.new("Attachment")
		a.Position, a.Parent = V(0, y, 0), rig
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Enabled, l.Parent = color, range, brightness, false, a
		return l
	end
	local lamps = { lamp(-5, Color3.fromRGB(255, 170, 90), 26, 2.2), lamp(20, Color3.fromRGB(110, 200, 255), 30, 2.4) }
	local sparks = {}
	for _, i in { -1, 1 } do -- the shoes grinding down the two rails
		local a = Instance.new("Attachment")
		a.Position, a.Parent = V(i * 3, 9, -4.6), rig
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.LightEmission, e.LightInfluence, e.Brightness = "rbxasset://textures/particles/smoke_main.dds", 0, 1, 0, 6
		e.Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 110, 30))
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.2, 0.5), NumberRange.new(18, 40), Vector2.new(28, 28)
		e.EmissionDirection, e.Orientation, e.Squash = Enum.NormalId.Top, Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(-2.6)
		e.Size, e.Parent = NumberSequence.new(0.22, 0), a
		table.insert(sparks, e)
	end
	-- the clamps let go: pressure vents out of the pit
	local pit = Instance.new("Attachment")
	pit.Position = V(0, 1, 0)
	pit.Parent = rig
	local vent = Instance.new("ParticleEmitter")
	vent.Texture, vent.Rate, vent.LightInfluence = "rbxasset://textures/particles/smoke_main.dds", 0, 1
	vent.Lifetime, vent.Speed, vent.SpreadAngle, vent.Drag = NumberRange.new(0.7, 1.5), NumberRange.new(9, 20), Vector2.new(80, 80), 3
	vent.Color, vent.Rotation = ColorSequence.new(Color3.fromRGB(215, 228, 240)), NumberRange.new(0, 360)
	vent.Size, vent.Transparency = NumberSequence.new(1.2, 6), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	vent.Parent = pit
	rig.Parent = parent

	local vented = false
	local self = {} :: Ride
	self.ship = O
	self.pod = function(s)
		-- a shiver as the clamps strain, then gone
		local strain = smooth(T.release - 0.5, T.release, s) * (if s < T.release then 1 else 0)
		return O * DropRide.frame(side, DropRide.travel(s) + 0.05 * strain * math.sin(s * 90)) * fit
	end
	self.hatch = function(s)
		return 1 - smooth(T.seal, T.seal + 0.5, s) ^ 2 -- slow to start, then it slams
	end
	self.soldier = function(s, seat)
		local pod = self.pod(math.min(s, T.release))
		local out = pod.LookVector -- the way the hatch faces
		local sill = (pod * CFrame.new(0, 6.3, -4.6)).Position
		local bridge = Vector3.new(sill.X, 0, sill.Z) + out * 2.6
		local floor = O.Position.Y + 6.2 -- his root, standing on the platform
		bridge = Vector3.new(bridge.X, floor, bridge.Z)
		local from = (O * CFrame.new(x * 0.2, 6.2, -7.4)).Position
		local run = math.clamp((s + 6.35) / 1.25, 0, 1)
		if run < 1 then
			local at = from:Lerp(bridge, run)
			local stride = run * 4.5
			local cf = CFrame.lookAt(at, at + ((bridge - from) * V(1, 0, 1)).Unit) + V(0, 0.22 * math.abs(math.sin(stride * math.pi)), 0)
			return cf, RUN_A, RUN_B, 0.5 - 0.5 * math.cos(stride * math.pi)
		end
		local facingIn = CFrame.lookAt(bridge, bridge - out * V(1, 0, 1))
		local inside = CFrame.lookAt(sill, sill - out)
		if s < -4.72 then -- up and over the sill
			local u = smooth(-5.1, -4.72, s)
			return facingIn:Lerp(inside, u) + V(0, 0.35 * math.sin(u * math.pi), 0), RUN_A, CLIMB, math.min(1, u * 2)
		end
		local u = smooth(-4.72, -4.25, s) -- turns and drops into the seat, facing out
		local turn = inside.Rotation * CFrame.Angles(0, math.pi * u * -x, 0)
		return CFrame.new(inside.Position:Lerp(seat.Position, u)) * (if u < 1 then turn else seat.Rotation), CLIMB, SIT, u
	end
	self.step = function(s, pod)
		rig.CFrame = pod
		local riding = s >= T.release
		for i, l in lamps do
			l.Enabled = riding and (i == 1 or not low)
		end
		local rub = math.clamp(DropRide.speed(s) / 30, 0, 1)
		for _, e in sparks do
			e.Rate = if riding then (if low then 30 else 90) * rub else 0
		end
		if riding and not vented then
			vented = true
			vent:Emit(if low then 8 else 22)
		end
	end
	self.destroy = function()
		rig:Destroy()
		for _, d in hidden do
			d.LocalTransparencyModifier = 0
		end
		ShipLight.present(false) -- outside now: the beach shot looks up at the sky
	end
	return self
end

return PodRide
