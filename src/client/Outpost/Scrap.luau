--!strict
-- The pieces of an enemy the sword went through (Slicer), from when they come loose until the ground takes them. Real physics, each client's
-- own: every limb is a lump, a box nobody sees with its plates welded on, and hangs on its neighbours by a joint that goes slack as the
-- motors die. Debris throws what nobody cuts again. A lump that has come to rest is anchored and out of the way of feet, shots and rays.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shots"))
local SliceFx = require(script.Parent:WaitForChild("SliceFx"))

local Scrap = {}
local LIFE, SINK = 9, 1.4 -- seconds it lies there, and sinks
local MOST = 96 -- lumps at once: eight troopers; the oldest goes first. A phone has half
local FALLS = 105 -- studs a second, each second: with all of Workspace.Gravity you don't see it come apart
local DENSE = PhysicalProperties.new(1.2, 0.75, 0.12)
local TWITCH = 1.7 -- seconds in which a limb may still jerk

-- rel: from the root. shape, at, scale, hub: what Slicer cuts it by. cap: the face of a cut.
export type Plate = { part: BasePart, rel: CFrame, shape: any?, at: { Vector3 }?, scale: Vector3, hub: Vector3, cap: boolean? }
export type Link = { joint: BallSocketConstraint, a: Attachment, b: Attachment, one: Lump, two: Lump }
export type Lump = { root: Part, plates: { Plate }, links: { Link }, age: number, life: number, slow: number, fell: number, twitch: number, busy: boolean, held: boolean, lies: boolean, spit: ParticleEmitter?, lift: VectorForce }
Scrap.all = {} :: { Lump }

local folder = Instance.new("Folder")
folder.Name, folder.Parent = "Scrap", Workspace

-- It goes through whoever walks, and through the body nobody sees any more that the server still has there: a head came to rest on that.
-- Their group is one on this client only. Before each cut.
function Scrap.stepAside()
	local bodies: { Instance } = {}
	for _, p in Players:GetPlayers() do
		table.insert(bodies, p.Character)
	end
	local robots = Workspace:FindFirstChild("ActiveRobots")
	if robots then
		table.move(robots:GetChildren(), 1, #robots:GetChildren(), #bodies + 1, bodies)
	end
	for _, body in bodies do
		for _, part in body:GetDescendants() do
			if part:IsA("BasePart") and part.CollisionGroup == "Default" then
				part.CollisionGroup = Shots.SOLDIERS
			end
		end
	end
end

-- plates: where they are now, from `frame`. Held still until Scrap.free.
function Scrap.make(frame: CFrame, plates: { Plate }): Lump
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, plate in plates do
		local r, h = plate.rel, plate.part.Size / 2
		local reach = Vector3.new(
			math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
			math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
			math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
		)
		low, high = low:Min(r.Position - reach), high:Max(r.Position + reach)
	end
	local middle = CFrame.new((low + high) / 2)
	local root = Instance.new("Part")
	root.Name, root.Size, root.CFrame, root.Transparency, root.CastShadow = "Lump", ((high - low) * 0.88):Max(Vector3.one * 0.25), frame * middle, 1, false
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.CollisionGroup, root.CustomPhysicalProperties = true, false, false, false, Shots.SCRAP, DENSE
	for _, plate in plates do
		local part = plate.part
		plate.rel = middle:Inverse() * plate.rel
		local old = part:FindFirstChild("Hold")
		if old then
			old:Destroy()
		end
		part.CFrame = root.CFrame * plate.rel
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
		local weld = Instance.new("Weld")
		weld.Name, weld.Part0, weld.Part1, weld.C0, weld.Parent = "Hold", root, part, plate.rel, part
		part.Parent = root
	end
	local centre = Instance.new("Attachment")
	centre.Parent = root
	local lift = Instance.new("VectorForce")
	lift.Attachment0, lift.RelativeTo, lift.ApplyAtCenterOfMass, lift.Enabled, lift.Parent = centre, Enum.ActuatorRelativeTo.World, true, false, root
	root.Parent = folder
	lift.Force = Vector3.yAxis * root:GetMass() * math.max(0, Workspace.Gravity - FALLS) -- the plates weigh nothing; AssemblyMass is infinite while it is anchored
	local lump: Lump = { root = root, plates = plates, links = {}, age = 0, life = LIFE + math.random(), slow = 0, fell = 0, twitch = 0.25 + 0.8 * math.random(), busy = false, held = true, lies = false, spit = nil, lift = lift }
	table.insert(Scrap.all, lump)
	return lump
end

-- lasts: seconds until its motors have given out.
function Scrap.link(one: Lump, two: Lump, at: Vector3, stiff: number, lasts: number?)
	local way = two.root.Position - at
	way = if way.Magnitude > 0.05 then way.Unit else Vector3.yAxis
	local pose = CFrame.fromMatrix(at, way, way:Cross(if math.abs(way.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit)
	local a, b, joint = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("BallSocketConstraint")
	a.CFrame, b.CFrame = one.root.CFrame:ToObjectSpace(pose), two.root.CFrame:ToObjectSpace(pose)
	a.Parent, b.Parent = one.root, two.root
	joint.Attachment0, joint.Attachment1, joint.LimitsEnabled, joint.UpperAngle, joint.TwistLimitsEnabled, joint.TwistLowerAngle, joint.TwistUpperAngle = a, b, true, 62, true, -35, 35
	joint.MaxFrictionTorque, joint.Parent = stiff, a
	TweenService:Create(joint, TweenInfo.new(lasts or 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { MaxFrictionTorque = 4 }):Play() -- its motors give out
	local link: Link = { joint = joint, a = a, b = b, one = one, two = two }
	table.insert(one.links, link)
	table.insert(two.links, link)
end

local function unlink(link: Link)
	for _, lump in { link.one, link.two } do
		local i = table.find(lump.links, link)
		if i then
			table.remove(lump.links, i)
		end
	end
	link.a:Destroy()
	link.b:Destroy()
end

-- What still hangs on it stays where it is: plates that moved to another lump are not its own any more.
function Scrap.remove(lump: Lump)
	while lump.links[1] do
		unlink(lump.links[1])
	end
	local i = table.find(Scrap.all, lump)
	if i then
		table.remove(Scrap.all, i)
	end
	lump.root:Destroy()
end

-- Let go of, or knocked loose again where it lay.
function Scrap.free(lump: Lump, speed: Vector3, spin: Vector3)
	local root = lump.root
	lump.held, lump.lies, lump.slow, lump.fell = false, false, 0, 0
	root.Anchored, root.CanCollide, lump.lift.Enabled = false, true, true
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = speed, spin
	lump.life = math.max(lump.life, lump.age + 6) -- while you play with it, it stays
end

local function settle(lump: Lump)
	lump.lies, lump.root.Anchored, lump.root.CanCollide = true, true, false
end

local function step(lump: Lump, dt: number)
	lump.age += dt
	if lump.held or lump.busy then
		return
	end
	local root = lump.root
	if not lump.lies then
		local speed, spin = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
		if lump.fell < -15 and speed.Y > lump.fell * 0.4 then
			SliceFx.land(root.Position, root.Size.Magnitude, math.min(1, -lump.fell / 45))
		end
		lump.fell = speed.Y
		if lump.twitch > 0 and lump.age > lump.twitch then -- what is left of the current: it jerks, and it spits where it was cut
			lump.twitch = if lump.spit and lump.age < TWITCH then lump.age + 0.35 + 0.6 * math.random() else 0
			if lump.spit then
				SliceFx.spit(lump.spit)
			end
			root.AssemblyAngularVelocity = spin + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 11
		end
		lump.slow = if speed.Magnitude < 1.5 and spin.Magnitude < 1.5 then lump.slow + dt else 0
		if lump.slow > 0.4 and lump.age > TWITCH or lump.age > lump.life then
			settle(lump)
		end
	end
	if lump.age > lump.life then
		local far = root.Size.Magnitude + 0.5
		root.CFrame -= Vector3.new(0, far * 2 * (lump.age - lump.life) / SINK * dt / SINK, 0)
		if lump.age > lump.life + SINK then
			Scrap.remove(lump)
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	dt = math.min(dt, 0.05)
	local over = #Scrap.all - MOST * (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1)
	for _, lump in table.clone(Scrap.all) do
		if over > 0 and not lump.held and not lump.busy then
			over -= 1
			lump.life = math.min(lump.life, lump.age)
		end
		step(lump, dt)
	end
end)

return Scrap
