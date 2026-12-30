--!strict
-- A trooper's legs (GaitRules): hips, knees and ankles worked out from where its feet stand, so nothing slides. The clip's legs are
-- not used. Also the hips' share: they sink into each step, sway and turn to where it goes. Call it inside Posing.each, after the gun hold.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Posing = require(Shared:WaitForChild("Posing"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("GaitRules"))
local MoveRules = require(Shared.Rules:WaitForChild("MoveRules"))

local Legs = {}

local DROP = 0.24 -- studs the hips are under full stretch, so a knee has something to give
local TOE = 0.55 -- studs from the ankle to the toes it rolls over
local FLAT = Vector3.new(1, 0, 1)

type Foot = {
	hip: any, knee: any, ankle: any, thigh: number, shin: number, sole: number, right: boolean,
	at: Vector3, from: Vector3, aim: number, up: boolean, u: number, look: Vector3, -- at: under the ankle, on the ground. aim: the ground's height where it goes
}
export type Body = {
	robot: Model, root: BasePart, size: number, joints: { [string]: any }, feet: { Foot },
	phase: number, last: Vector3, speed: Vector3, turn: number, dip: number, dipping: number, stood: boolean,
}

local params = RaycastParams.new()
params.FilterType, params.RespectCanCollide, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true, true
local listed = -math.huge
local function ground(at: Vector3, tall: number): number?
	if os.clock() > listed then
		listed = os.clock() + 1
		local list: { Instance } = { Workspace.CurrentCamera :: Instance, Workspace:FindFirstChild("ActiveRobots") :: Instance }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(list, p.Character)
			end
		end
		params.FilterDescendantsInstances = list
	end
	local hit = Workspace:Raycast(at, Vector3.new(0, -tall, 0), params)
	return if hit then hit.Position.Y else nil
end

function Legs.new(robot: Model): Body?
	local root = robot:FindFirstChild("HumanoidRootPart")
	local joints: { [string]: any } = {}
	for _, limb in robot:GetChildren() do
		for _, j in if limb:IsA("BasePart") then limb:GetChildren() else {} do
			if j:IsA("Motor6D") then
				joints[j.Name] = j
			end
		end
	end
	if not (root and root:IsA("BasePart") and joints.Root and joints.Waist) then
		return nil
	end
	local feet = {}
	for _, side in { "Left", "Right" } do
		local hip, knee, ankle, foot = joints[side .. "Hip"], joints[side .. "Knee"], joints[side .. "Ankle"], robot:FindFirstChild(side .. "Foot")
		if not (hip and knee and ankle and foot and foot:IsA("BasePart")) then
			return nil -- still streaming in
		end
		table.insert(feet, {
			hip = hip, knee = knee, ankle = ankle, right = side == "Right",
			thigh = math.abs(hip.C1.Y - knee.C0.Y), shin = math.abs(knee.C1.Y - ankle.C0.Y), sole = ankle.C1.Y + foot.Size.Y / 2,
			at = foot.Position - Vector3.new(0, foot.Size.Y / 2, 0), from = foot.Position, aim = foot.Position.Y, up = false, u = 0, look = root.CFrame.LookVector,
		})
	end
	return { robot = robot, root = root, size = robot:GetScale(), joints = joints, feet = feet, phase = math.random(), last = root.Position, speed = Vector3.zero, turn = 0, dip = 0, dipping = 0, stood = true }
end

local function limb(top: Vector3, bottom: Vector3, front: Vector3, joint: Vector3): CFrame
	local up = (top - bottom).Unit
	local look = front - up * front:Dot(up)
	look = if look.Magnitude > 1e-3 then look.Unit else up:Cross(Vector3.xAxis).Unit
	return CFrame.new(top) * CFrame.fromMatrix(Vector3.zero, look:Cross(up), up) * CFrame.new(-joint)
end

-- landed: called with the place of every foot that comes down, and how hard (0 to 1).
function Legs.pose(b: Body, dt: number, landed: (Vector3, number) -> ())
	local size, root = b.size, b.root
	local moved = (root.Position - b.last) * FLAT
	b.last = root.Position
	if moved.Magnitude > 6 then
		moved = Vector3.zero -- put somewhere else
		for _, f in b.feet do
			f.at = root.Position
		end
	end
	b.speed = b.speed:Lerp(moved / math.max(dt, 1e-3), 1 - math.exp(-14 * dt))
	local pace = b.speed.Magnitude / size
	local moving = pace > Rules.STILL
	local way = if moving then b.speed.Unit else root.CFrame.LookVector
	local long, down = Rules.cycle(pace)
	if moving then
		if b.stood then -- off on the foot that is behind
			b.phase = if (b.feet[1].at - b.feet[2].at):Dot(way) < 0 then down * 0.98 else (0.5 + down * 0.98) % 1
		end
		b.phase = (b.phase + moved.Magnitude / size / long) % 1
	end
	b.stood = not moving

	-- the hips
	b.turn += (MoveRules.legs(root.CFrame:VectorToObjectSpace(b.speed)) - b.turn) * (1 - math.exp(-9 * dt))
	b.dipping += (-260 * b.dip - 24 * b.dipping) * dt
	b.dip += b.dipping * dt
	local amount = math.clamp(pace / 10, 0, 1)
	local swing = math.sin(2 * math.pi * (b.phase + 0.5 * down)) * amount
	local own = root.CFrame:VectorToObjectSpace(b.speed) / size
	local sway = CFrame.new(0.07 * swing * size, (-DROP + 0.06 * amount * math.cos(4 * math.pi * (b.phase - down / 2) + math.pi) - b.dip) * size, 0)
		* CFrame.Angles(math.clamp(own.Z, -17, 17) * 0.011, 0, -math.clamp(own.X, -17, 17) * 0.009 + 0.045 * swing)
	Posing.set(b.joints.Root, sway * CFrame.Angles(0, b.turn + 0.14 * swing, 0))
	Posing.set(b.joints.Waist, CFrame.Angles(0, -b.turn - 0.24 * swing, 0) * CFrame.Angles(0, 0, -0.06 * swing) * b.joints.Waist.Transform)
	local pelvis = (root.CFrame + moved) * b.joints.Root.C0 * b.joints.Root.Transform * b.joints.Root.C1:Inverse()
	-- moved: these poses are drawn after the body has gone on by another frame
	local front = pelvis.LookVector
	local face = (front * FLAT).Unit
	local tall = b.feet[1].thigh + b.feet[1].shin + b.feet[1].sole
	local kneel = b.robot:GetAttribute("Stance") ~= nil

	for i, f in b.feet do
		local hip = (pelvis * f.hip.C0).Position
		local out = if f.right then 1 else -1
		local function under(ahead: Vector3): Vector3 -- the ground there; y too, when there is some
			local spot = hip + ahead
			return Vector3.new(spot.X, f.aim, spot.Z)
		end
		local function look() -- how high the ground is where it goes
			local to = if moving then hip + way * Rules.ahead(f.u, long, down) * size else hip
			f.aim = ground(Vector3.new(to.X, hip.Y, to.Z), tall + 1.6 * size) or -math.huge
		end
		local function plant(hard: number)
			f.up = false
			if f.aim > -math.huge then
				landed(f.at, hard)
				b.dipping += (0.9 + 1.3 * hard) * amount
			end
		end
		if moving then
			local on, u = Rules.foot(b.phase, f.right, down)
			if on and f.up then
				f.u = 1
				look()
				f.at = under(way * Rules.STANCE / 2 * size)
				f.look = face
				plant(amount)
			elseif not on then
				if not f.up then
					f.up, f.from, f.u = true, f.at, u
					look()
				end
				if f.u < 0.6 and u >= 0.6 then
					f.u = u
					look()
				end
				f.u = u
				local to = under(way * Rules.ahead(u, long, down) * size)
				if f.aim > -math.huge then
					local k = u * u * (3 - 2 * u)
					f.at = f.from:Lerp(to, k) + Vector3.new(0, Rules.lift(u, Rules.HIGH * (0.5 + 0.5 * amount)) * size, 0)
				end
			end
		else -- standing: a foot that is too far from its place takes a step, one at a time
			local home = face * (if kneel then -out * 0.55 else -out * 0.12) * size + pelvis.RightVector * out * 0.08 * size
			local other = b.feet[3 - i]
			if f.up then
				f.u = math.min(1, f.u + dt / Rules.STEP)
				local k = f.u * f.u * (3 - 2 * f.u)
				if f.aim > -math.huge then
					f.at = f.from:Lerp(under(home), k) + Vector3.new(0, Rules.lift(f.u, 0.22) * size, 0)
				end
				if f.u >= 1 then
					f.look = face
					plant(0.25)
				end
			elseif not other.up then
				f.u = 1
				look()
				local spot = under(home)
				if f.aim > -math.huge and ((spot - f.at) * FLAT).Magnitude > Rules.STRAY * size or f.look:Dot(face) < 0.8 or math.abs(spot.Y - f.at.Y) > 0.3 * size then
					f.up, f.from, f.u = true, f.at, 0
				end
			end
		end

		local pitch = 0
		local toe = if f.up then f.look:Lerp(face, f.u) else f.look
		local at = f.at
		if f.aim == -math.huge then -- nothing under it: it hangs, a little behind
			at = hip - Vector3.new(0, tall * 0.93, 0) - face * 0.25 * out * size
			f.at, toe, pitch = at, face, -0.5
		end
		local ankle = at + Vector3.new(0, f.sole, 0)
		local reach = (f.thigh + f.shin) * 0.99
		local flat = ((ankle - hip) * FLAT).Magnitude
		local low = hip.Y - math.sqrt(math.max(0.05, reach * reach - flat * flat))
		if ankle.Y < low then -- the body has gone on: up on its toes
			local rise = math.min(low - ankle.Y, TOE * 0.9 * size)
			pitch = -math.asin(rise / (TOE * size))
			ankle += Vector3.new(0, rise, 0)
		elseif f.up and moving then
			pitch = -0.75 * math.sin(math.pi * math.min(1, f.u * 1.5)) + 0.3 * math.max(0, f.u - 0.6) -- toes down behind, up before they land
		end
		local line = ankle - hip
		local along, off, far = Rules.knee(f.thigh, f.shin, line.Magnitude)
		local dir = line.Unit
		local bend = (front - dir * front:Dot(dir)).Unit
		local knee, heel = hip + dir * along + bend * off, hip + dir * far
		local thigh = limb(hip, knee, front, f.hip.C1.Position)
		local shin = limb(knee, heel, front, f.knee.C1.Position)
		local foot = CFrame.lookAlong(heel, if toe.Magnitude > 0.05 then toe else face) * CFrame.Angles(pitch, 0, 0)
		Posing.set(f.hip, f.hip.C0:Inverse() * pelvis:Inverse() * thigh * f.hip.C1)
		Posing.set(f.knee, f.knee.C0:Inverse() * thigh:Inverse() * shin * f.knee.C1)
		Posing.set(f.ankle, (f.ankle.C0:Inverse() * shin:Inverse() * foot).Rotation * f.ankle.C1.Rotation)
	end
end

return Legs
