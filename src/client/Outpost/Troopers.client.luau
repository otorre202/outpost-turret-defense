--!strict
-- Enemy troopers as you see them: rifle at the shoulder and tilted at their target, the red line before a burst, the flash,
-- and the sparks when one comes apart. The server owns them (RobotSpawner); joint Transforms don't replicate, so each client poses them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local Posing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Posing"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local Muzzle = require(script.Parent:WaitForChild("Muzzle"))
local Footfall = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("Footfall"))
local Stride = require(script.Parent:WaitForChild("Stride"))
local Grime = require(script.Parent:WaitForChild("Grime"))

local RED, HEAT = Color3.fromRGB(255, 40, 24), Color3.fromRGB(255, 160, 60)
local NEAR = 220 -- studs from the camera: further out nobody can see how the rifle is held
local STEPS, TALKS = 75, 95 -- studs from the camera: as far as you hear their feet, and their radio
local LIES, FADE = 4, 0.7 -- seconds: RobotSpawner removes it after LIES

type Trooper = {
	robot: Model, humanoid: Humanoid, root: BasePart, rifle: Instance, hold: GunRig.Hold?, body: Stride.Body?, muzzle: Attachment, tip: Attachment, line: Beam, flash: PointLight,
	pitch: number, impact: number, lean: number, reel: number, aiming: number, numb: number, died: number?, meshes: { BasePart },
	last: Vector3?, phase: number, size: number, -- its steps
}
local troopers: { [Instance]: Trooper } = {}

local function burst(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function add(robot: Instance, fresh: boolean?) -- fresh: it steps off a ship now
	local humanoid, root, rifle = robot:WaitForChild("Humanoid", 10), robot:WaitForChild("HumanoidRootPart", 10), robot:WaitForChild("Rifle", 10)
	local muzzle = rifle and (rifle:WaitForChild("MainReceiver", 10) :: any):WaitForChild("Muzzle", 10)
	if not (humanoid and root and rifle and muzzle and robot.Parent) then
		return
	end
	local tip = Instance.new("Attachment") -- the far end of the red line
	tip.Parent = Workspace.Terrain
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1, line.Width0, line.Width1, line.FaceCamera = muzzle, tip, 0.07, 0.07, true
	line.Color, line.LightEmission, line.LightInfluence, line.Enabled, line.Parent = ColorSequence.new(RED), 1, 0, false, muzzle
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness, flash.Parent = RED, 14, 0, muzzle
	local meshes = {}
	for _, part in robot:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(meshes, part)
		end
	end
	local t: Trooper = {
		robot = robot :: Model, humanoid = humanoid :: Humanoid, root = root :: BasePart, rifle = rifle, hold = nil, body = nil, muzzle = muzzle :: Attachment, tip = tip, line = line, flash = flash,
		pitch = 0, impact = 0, lean = 1, reel = 0, aiming = 0, numb = 0, died = nil, meshes = meshes,
		last = nil, phase = math.random(), size = (robot :: Model):GetScale(),
	}
	troopers[robot] = t
	local last = t.humanoid.Health
	t.humanoid.HealthChanged:Connect(function(hp)
		if hp > 0 and hp < last and t.impact < 0.55 then
			t.lean = -t.lean
			t.impact = math.clamp((last - hp) / t.humanoid.MaxHealth * 3, 0.35, 1)
		end
		last = hp
	end)
	robot:GetAttributeChangedSignal("Reeling"):Connect(function() -- you hit him while he aimed: he is thrown back and his shot is gone
		t.reel, t.lean = 1, -t.lean
		burst(t.root, "rbxasset://textures/particles/sparkles_main.dds", {
			Size = NumberSequence.new(0.45, 0), Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(12, 28), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -50, 0),
			Color = ColorSequence.new(HEAT), LightEmission = 1, LightInfluence = 0,
		}):Emit(14)
		SoundRecipes.play("TrooperReel", t.root)
	end)
	robot:GetAttributeChangedSignal("Aiming"):Connect(function()
		if robot:GetAttribute("Aiming") then
			SoundRecipes.play("TrooperAim", t.root)
		end
	end)
	robot:GetAttributeChangedSignal("Stance"):Connect(function()
		SoundRecipes.play("TrooperMoves", t.root)
	end)
	robot:GetAttributeChangedSignal("Stunned"):Connect(function()
		if t.humanoid.Health > 0 then
			SoundRecipes.play(if robot:GetAttribute("Stunned") then "TrooperStunned" else "TrooperMoves", t.root)
		end
	end)
	if fresh then
		SoundRecipes.play("TrooperLands", t.root, t.size ^ 1.5)
	end
end

local function comeApart(t: Trooper)
	t.line.Enabled = false
	SoundRecipes.play("TrooperDies", t.robot:FindFirstChild("UpperTorso") or t.root)
	for _, name in { "UpperTorso", "Head", "RightUpperArm", "LeftUpperArm", "RightUpperLeg", "LeftUpperLeg" } do -- the torn ends
		local part = t.robot:FindFirstChild(name)
		if part then
			burst(part, "rbxasset://textures/particles/sparkles_main.dds", {
				Size = NumberSequence.new(0.4, 0), Lifetime = NumberRange.new(0.25, 0.8), Speed = NumberRange.new(10, 30), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -50, 0),
				Color = ColorSequence.new(HEAT), LightEmission = 1, LightInfluence = 0,
			}):Emit(if name == "UpperTorso" then 26 else 9)
		end
	end
	local torso = t.robot:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		Grime.burst(torso, t.size)
		burst(torso, "rbxasset://textures/particles/smoke_main.dds", {
			Size = NumberSequence.new(1.2, 4.5), Lifetime = NumberRange.new(0.9, 1.8), Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(180, 180), Drag = 3, Rotation = NumberRange.new(0, 360),
			Color = ColorSequence.new(Color3.fromRGB(44, 41, 43)), LightInfluence = 0.8, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		}):Emit(9)
		local pop = Instance.new("PointLight")
		pop.Color, pop.Range, pop.Brightness, pop.Parent = HEAT, 18, 8, torso
		task.delay(0.12, pop.Destroy, pop)
	end
	for _, part in t.meshes do
		if part.Material == Enum.Material.Neon then
			part.Material, part.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(40, 12, 10) -- its lights go out
		end
	end
end

-- A clunk each time its feet have carried it one stride. A big one is slower and heavier.
local function step(t: Trooper, eye: Vector3)
	local at = t.root.Position
	local last = t.last
	t.last = at
	if not last or (at - eye).Magnitude > STEPS then
		return
	end
	local hit
	t.phase, hit = Footfall.advance(t.phase, ((at - last) * Vector3.new(1, 0, 1)).Magnitude / t.size, "stand")
	if hit then
		SoundRecipes.play("TrooperStep", t.root, t.size ^ 1.5)
	end
end

local function pose(t: Trooper, dt: number, eye: Vector3)
	local aim = t.robot:FindFirstChild("Target")
	local prey = if aim and aim:IsA("ObjectValue") then aim.Value else nil
	local at = if prey and prey:IsA("Model") then (if prey.PrimaryPart then prey.PrimaryPart.Position else prey:GetPivot().Position) else nil
	local want = 0
	if at then
		local to = at - t.muzzle.WorldPosition
		want = math.clamp(math.atan2(to.Y, math.max(Vector2.new(to.X, to.Z).Magnitude, 1)), -0.6, 0.6)
	end
	local numb = t.robot:GetAttribute("Stunned") == true -- an EMP: he hangs in his own armour (Outpost/Emp has the arcs)
	local on = at ~= nil and t.robot:GetAttribute("Aiming") == true and not numb
	t.pitch += ((if numb then -0.75 else want) - t.pitch) * math.min(1, dt * (if numb then 6 else 10))
	t.numb += ((if numb then 1 else 0) - t.numb) * math.min(1, dt * 8)
	t.aiming = if on then math.min(1, t.aiming + dt * 2) else 0
	t.line.Enabled = on
	if on and at then
		t.tip.WorldPosition = at
		t.line.Transparency = NumberSequence.new(0.75 - 0.6 * t.aiming, 0.9 - 0.5 * t.aiming) -- brighter just before it fires
	end
	t.impact *= math.exp(-dt * 9)
	t.reel = math.max(0, t.reel - dt / 0.7)
	if (t.root.Position - eye).Magnitude > NEAR then
		return
	end
	local hold = t.hold
	if not hold then
		hold = GunRig.getHold(t.robot, t.rifle) -- nil until every joint has streamed in
		t.hold = hold
	end
	if hold then
		local shiver = 0.05 * t.numb * math.noise(os.clock() * 22, t.root.Position.X)
		local back = math.sin(math.pi * math.sqrt(1 - t.reel)) * (1 - t.numb) -- a quick jerk back, then slowly up again
		local kick = (t.impact + 2.6 * back) * (1 - t.numb)
		local twist = t.lean * kick
		GunRig.poseHold(hold, 1, CFrame.Angles(t.pitch + 0.16 * kick, shiver + twist * 0.11, shiver + twist * 0.07),
			if t.numb + kick > 0.01 then CFrame.Angles(-0.45 * t.numb - 0.12 * kick, 0, shiver * 2 - twist * 0.08) else nil)
	end
	local body = t.body or Stride.body(t.robot)
	t.body = body
	if body then
		Stride.pose(body, dt, t.robot:GetAttribute("Stance") :: string?)
	end
end

Posing.each(function(dt)
	local camera = Workspace.CurrentCamera
	local eye = (game:GetService("Players").LocalPlayer:GetAttribute("LiveSpot") :: Vector3?) or (if camera then camera.CFrame.Position else Vector3.zero) -- LiveSpot: seen on the ship's screen (Outpost/Spectate)
	for robot, t in troopers do
		t.flash.Brightness *= math.exp(-dt * 30)
		if t.died then
			local left = (LIES - (os.clock() - t.died)) / FADE
			if left < 1 then
				for _, part in t.meshes do
					part.LocalTransparencyModifier = 1 - math.max(0, left)
				end
			end
		elseif t.humanoid.Health <= 0 then
			t.died = os.clock()
			comeApart(t)
		elseif t.root.Parent and not t.robot:GetAttribute("Knifed") then -- Outpost/Takedown poses that one
			step(t, eye)
			pose(t, dt, eye)
		end
	end
end)

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter: any)
	local t = if typeof(shooter) == "Instance" then troopers[shooter] else nil
	if t then
		t.flash.Brightness = 6
		Muzzle.fire(t.muzzle, "Needle", 1, RED, Color3.fromRGB(255, 190, 165))
	end
end)

local folder = Workspace:WaitForChild("ActiveRobots")
folder.ChildAdded:Connect(function(robot)
	add(robot, true)
end)
-- One of those near you says something now and then.
task.spawn(function()
	while true do
		task.wait(3.5 + 5 * math.random())
		local camera = Workspace.CurrentCamera
		local near = {}
		for robot, t in troopers do
			if camera and t.humanoid.Health > 0 and not robot:GetAttribute("Stunned") and (t.root.Position - camera.CFrame.Position).Magnitude < TALKS then
				table.insert(near, t)
			end
		end
		if near[1] then
			SoundRecipes.play("TrooperTalks", near[math.random(#near)].root)
		end
	end
end)
for _, robot in folder:GetChildren() do
	task.spawn(add, robot)
end
folder.ChildRemoved:Connect(function(robot)
	local t = troopers[robot]
	if t then
		troopers[robot] = nil
		t.tip:Destroy()
	end
end)
