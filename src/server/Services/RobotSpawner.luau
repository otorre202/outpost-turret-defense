--!strict
-- The rifle troopers. One spawns at the edge of the map and hunts the nearest player or turret: aim, burst, move up (TrooperRules).
-- Rewards and who can be hunted are the caller's (hooks). Its bolts are EnemyFire's; what players see is Outpost/Troopers.client, from
-- its attribute Aiming (the red line is on) and its ObjectValue Target.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Timing = require(Shared:WaitForChild("Rules"):WaitForChild("Timing"))
local TrooperRules = require(Shared.Rules:WaitForChild("TrooperRules"))
local EnemyFire = require(script.Parent:WaitForChild("EnemyFire"))

local RobotSpawner = {}

export type Hooks = {
	onDied: (killer: Player?, elite: boolean) -> (),
	targets: () -> { Model }, -- the characters it may hunt
	hit: EnemyFire.Hit, -- its bolt landed
}
export type Stats = { health: number, damage: number, speed: number, shooters: number }

local GameAudio: any
local clips: Instance
local template: Model
local activeFolder: Folder
local routes: { [number]: { BasePart } } = {}
local routeIndexes: { number } = {}
local frozen: { [Model]: any } = {}
local alive: { [Model]: boolean } = {}
local paused = false
local generation = 0 -- bumped by clear(); stale robot loops exit

local ELITE = { size = 1.3, health = 3, damage = 1.5, tint = Color3.fromRGB(255, 96, 84) } -- red reads as "tougher" at a glance
local MUZZLE = Vector3.new(0.3, 0.7, -2.6) -- from its root; clients draw the bolt from the rifle itself
local LIES = 4 -- seconds the pieces stay (Troopers.client fades them)
-- It comes apart in seven: head, arms, legs, torso and rifle (vault: Enemy break-apart studies)
local SEAMS = { Head = "Neck", RightUpperArm = "RightShoulder", LeftUpperArm = "LeftShoulder", RightUpperLeg = "RightHip", LeftUpperLeg = "LeftHip" }
local aimed: { [Model]: number } = {} -- how many are aiming at it now

-- Waits `seconds` of unpaused time; false if clear() ran meanwhile.
local function activeWait(seconds: number, run: number): boolean
	return (Timing.activeWait(seconds, function()
		return generation ~= run
	end, function()
		return paused
	end))
end

local function shooterOf(humanoid: Humanoid): Player?
	local id = humanoid:GetAttribute("LastHitBy")
	return if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

local function setRobotFrozen(robot: Model, shouldFreeze: boolean)
	local humanoid = robot:FindFirstChildOfClass("Humanoid")
	local root = robot:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	if shouldFreeze and not frozen[robot] then
		local data = { anchored = root.Anchored, speed = humanoid.WalkSpeed, tracks = {} :: { [AnimationTrack]: number }, shield = nil :: ForceField? }
		for _, track in humanoid:GetPlayingAnimationTracks() do
			data.tracks[track] = track.Speed
			track:AdjustSpeed(0)
		end
		local shield = Instance.new("ForceField")
		shield.Visible = false
		shield.Parent = robot
		data.shield = shield
		frozen[robot] = data
		humanoid.WalkSpeed = 0
		root.Anchored = true
	elseif not shouldFreeze and frozen[robot] then
		local data = frozen[robot]
		frozen[robot] = nil
		if data.shield then
			data.shield:Destroy()
		end
		root.Anchored = data.anchored
		humanoid.WalkSpeed = data.speed
		for track, speed in data.tracks do
			pcall(function()
				track:AdjustSpeed(speed)
			end)
		end
	end
end

function RobotSpawner.init()
	GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio")) :: any
	clips = ReplicatedStorage:WaitForChild("AgentAudio")
	template = ServerStorage:WaitForChild("EnemyTrooper") :: Model -- built by tools/PrepareEnemyTrooper
	local folder = Instance.new("Folder")
	folder.Name = "ActiveRobots"
	folder.Parent = workspace
	activeFolder = folder
	EnemyFire.init(folder)
	local routesFolder = workspace:WaitForChild("OutpostArena"):WaitForChild("AttackRoutes")
	for _, route in routesFolder:GetChildren() do
		local index = route:GetAttribute("EntryIndex")
		if typeof(index) == "number" then
			local nodes = {}
			for _, node in route:GetChildren() do
				if node:IsA("BasePart") and node:GetAttribute("RouteIndex") then
					table.insert(nodes, node)
				end
			end
			table.sort(nodes, function(a, b)
				return (a:GetAttribute("RouteIndex") :: number) < (b:GetAttribute("RouteIndex") :: number)
			end)
			if #nodes > 0 then
				routes[index] = nodes
			end
		end
	end
	for index in routes do
		table.insert(routeIndexes, index)
	end
	table.sort(routeIndexes)
	if #routeIndexes == 0 then
		warn("[RobotSpawner] No attack routes")
	end
end

-- The i-th way in (its first node is where a robot spawns).
function RobotSpawner.routeFor(i: number): { BasePart }?
	if #routeIndexes == 0 then
		return nil
	end
	return routes[routeIndexes[(i - 1) % #routeIndexes + 1]]
end

function RobotSpawner.aliveCount(): number
	local n = 0
	for _ in alive do
		n += 1
	end
	return n
end

function RobotSpawner.setPaused(value: boolean)
	paused = value
	EnemyFire.setPaused(value)
	for _, robot in activeFolder:GetChildren() do
		if robot:IsA("Model") then
			setRobotFrozen(robot, value)
		end
	end
end

-- away: the way the shot that finished it was going.
local function breakUp(robot: Model, away: Vector3)
	local function throw(part: BasePart, up: number)
		part.AssemblyLinearVelocity = away * (8 + 8 * math.random()) + Vector3.new(math.random() * 12 - 6, up * (0.7 + 0.6 * math.random()), math.random() * 12 - 6)
		part.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
	end
	for _, limb in robot:GetChildren() do
		if limb:IsA("BasePart") then
			limb.CanCollide = limb.Transparency == 1 and limb.Name ~= "HumanoidRootPart" -- the body blocks are unseen, the armour hangs on them
			local seam = SEAMS[limb.Name]
			for _, joint in if seam then limb:GetChildren() else {} do
				if joint.Name == seam or joint:IsA("BallSocketConstraint") then
					joint:Destroy()
				end
			end
		end
	end
	local rifle = robot:FindFirstChild("MainReceiver", true) :: BasePart?
	local grip = rifle and rifle:FindFirstChild("GunGrip")
	if rifle and grip then
		grip:Destroy()
		rifle.CanCollide = true
		throw(rifle, 16)
	end
	for name in SEAMS do
		local limb = robot:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			throw(limb, if name == "Head" then 26 else 14)
		end
	end
	local torso = robot:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		throw(torso, 6)
	end
end

local function fight(robot: Model, humanoid: Humanoid, root: BasePart, damage: number, shooters: number, elite: boolean, hooks: Hooks, run: number)
	local size = robot:GetScale()
	local side = if math.random() < 0.5 then 1 else -1
	local target = Instance.new("ObjectValue")
	target.Name, target.Parent = "Target", robot
	local pivot = Instance.new("Attachment")
	pivot.Name, pivot.Parent = "Facing", root
	local face = Instance.new("AlignOrientation") -- keeps it square to its prey while it moves another way
	face.Mode, face.Attachment0, face.MaxTorque, face.Responsiveness = Enum.OrientationAlignmentMode.OneAttachment, pivot, math.huge, 18
	face.Enabled, face.Parent = false, root

	local struck, dodged, dodges, before = false, -math.huge, 0, humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		struck = struck or (health < before and not humanoid:GetAttribute("ByTurret"))
		before = health
	end)

	local function gone(): boolean
		return not robot.Parent or humanoid.Health <= 0 or not alive[robot]
	end
	local function go(to: Vector3)
		local others = {}
		for other in alive do
			local at = if other ~= robot then other.PrimaryPart else nil
			if at then
				table.insert(others, at.Position)
			end
		end
		humanoid:MoveTo(TrooperRules.apart(to, others))
	end
	local function look(prey: Model?)
		local to = if prey then (EnemyFire.middle(prey) - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		local facing = to.Magnitude > 0.5
		humanoid.AutoRotate, face.Enabled = not facing, facing
		if facing then
			face.CFrame = CFrame.lookAlong(Vector3.zero, to)
		end
	end
	local dodge: (Model) -> boolean
	-- Waits, turning with the prey. A dodge cuts it short. false: this trooper is finished.
	local function hold(seconds: number, prey: Model): boolean
		while seconds > 0 do
			look(prey)
			if not activeWait(math.min(0.1, seconds), run) or gone() then
				return false
			end
			if dodge(prey) then
				return not gone()
			end
			seconds -= 0.1
		end
		return true
	end
	-- Just hit by a player? It may spring aside. true: it did.
	function dodge(prey: Model): boolean
		local hit, now = struck, os.clock()
		struck = false
		if not hit or elite or now - dodged < TrooperRules.DODGE_REST then
			return false
		end
		dodged = now -- one roll per rest, or a machine gun always gets its dodge
		if math.random() > TrooperRules.DODGE then
			return false
		end
		side, dodges = -side, dodges + 1
		local pace = humanoid.WalkSpeed
		humanoid.WalkSpeed = TrooperRules.DODGE_FAR / TrooperRules.DODGE_TIME
		humanoid:MoveTo(TrooperRules.dodge(root.Position, EnemyFire.middle(prey), side))
		if hold(TrooperRules.DODGE_TIME, prey) then
			humanoid.WalkSpeed = pace
		end
		return true
	end
	local function muzzle(): Vector3
		return root.CFrame:PointToWorldSpace(MUZZLE * size)
	end
	local function volley(prey: Model): boolean
		humanoid:MoveTo(root.Position)
		robot:SetAttribute("Aiming", true)
		local steady = dodges
		local up = hold(TrooperRules.AIM, prey)
		local share = math.random() * 0.9 -- the whole burst leads you as well, or as badly
		for _ = 1, if up and dodges == steady then TrooperRules.BURST else 0 do
			local from, body = muzzle(), prey.PrimaryPart
			local at = TrooperRules.lead(from, EnemyFire.middle(prey), if body then body.AssemblyLinearVelocity else Vector3.zero, share)
			EnemyFire.shoot(robot, from, TrooperRules.scatter(at - from, math.random(), math.sqrt(math.random())), prey, damage, hooks.hit)
			up = hold(TrooperRules.GAP, prey)
			if not up or dodges ~= steady then
				break
			end
		end
		robot:SetAttribute("Aiming", nil)
		return up
	end

	-- shortcut: straight at the target with a hop when stuck, fine on open ground. Use pathfinding once the map has walls.
	local lastPos, stuckFor = root.Position, 0
	while not gone() do
		local prey: Model? = nil
		local near = math.huge
		for _, other in hooks.targets() do
			local d = (EnemyFire.middle(other) - root.Position).Magnitude
			if d < near then
				prey, near = other, d
			end
		end
		target.Value = prey
		local waitFor = 0.3
		if not prey then
			look(nil)
			humanoid:MoveTo(root.Position)
		else
			local sees = near <= TrooperRules.RANGE and EnemyFire.clear(muzzle(), EnemyFire.middle(prey))
			if sees and (aimed[prey] or 0) < shooters then
				aimed[prey] = (aimed[prey] or 0) + 1
				local up = volley(prey)
				if generation ~= run then
					return
				end
				aimed[prey] -= 1
				if not up then
					return
				end
				waitFor = TrooperRules.REST_MIN + math.random() * (TrooperRules.REST_MAX - TrooperRules.REST_MIN)
				if math.random() < 0.3 then
					side = -side
				end
			end
			if sees then
				go(TrooperRules.step(root.Position, EnemyFire.middle(prey), side))
				if not hold(waitFor, prey) then
					return
				end
				continue
			end
			look(nil)
			go(TrooperRules.step(root.Position, EnemyFire.middle(prey), side * TrooperRules.FLANK))
			stuckFor = if (root.Position - lastPos).Magnitude < 0.6 then stuckFor + 1 else 0
			if stuckFor >= 3 then
				humanoid.Jump = true
				stuckFor = 0
			end
			lastPos = root.Position
		end
		if not activeWait(waitFor, run) then
			return
		end
	end
end

function RobotSpawner.spawn(at: Vector3, stats: Stats, elite: boolean, hooks: Hooks): Model?
	local robot = template:Clone()
	local humanoid = robot:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		robot:Destroy()
		return nil
	end
	local damage = stats.damage * (if elite then ELITE.damage else 1)
	humanoid.MaxHealth = stats.health * (if elite then ELITE.health else 1)
	humanoid.Health = humanoid.MaxHealth
	humanoid.WalkSpeed = stats.speed
	if elite then
		robot:ScaleTo(ELITE.size)
		for _, part in robot:GetDescendants() do
			if part:IsA("SurfaceAppearance") then
				part.Color = ELITE.tint
			end
		end
	end
	for _, part in robot:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = part
		end
	end
	local pivot = robot:GetPivot()
	local box, size = robot:GetBoundingBox()
	local bottomOffset = pivot.Position.Y - (box.Position.Y - size.Y / 2)
	local pos = at + Vector3.new(0, bottomOffset + 0.25, 0)
	robot:PivotTo(CFrame.new(pos) * (pivot - pivot.Position))
	robot.Parent = activeFolder
	local root = robot:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	alive[robot] = true
	local run = generation

	local previousHealth = humanoid.Health
	local lastGunner: Player? = nil
	humanoid.HealthChanged:Connect(function(health)
		if health < previousHealth and generation == run then
			lastGunner = shooterOf(humanoid) or lastGunner
			if lastGunner and lastGunner.Parent and not humanoid:GetAttribute("ByTurret") then -- hit markers are for your own aim
				Net.fireClient(lastGunner, "HitConfirmed", robot)
				Net.fireClient(lastGunner, "EnemyDamaged", robot.Name, math.max(0, health), humanoid.MaxHealth, previousHealth - health)
			end
			local hit = clips:FindFirstChild("EnemyHit")
			if hit then
				GameAudio.play(hit, { at = root or robot, cooldown = 0.05 })
			end
		end
		previousHealth = health
	end)
	humanoid.Died:Connect(function()
		if not alive[robot] then
			return
		end
		alive[robot] = nil
		if generation == run then
			hooks.onDied(lastGunner or shooterOf(humanoid), elite)
		end
		local clip = clips:FindFirstChild("RobotBurst")
		if clip then
			GameAudio.play(clip, { at = root or robot })
		end
		if root then
			local from = lastGunner and lastGunner.Character and lastGunner.Character:GetPivot().Position
			local away = if from then (root.Position - from) * Vector3.new(1, 0, 1) else Vector3.zero
			breakUp(robot, if away.Magnitude > 0.1 then away.Unit else Vector3.zero)
		end
		task.spawn(function()
			if activeWait(LIES, run) and robot.Parent then
				robot:Destroy()
			end
		end)
	end)
	robot.Destroying:Connect(function()
		frozen[robot] = nil
		alive[robot] = nil
	end)
	if paused then
		setRobotFrozen(robot, true)
	end

	if root then
		task.spawn(fight, robot, humanoid, root, damage, stats.shooters, elite, hooks, run)
	end
	return robot
end

-- The mission is over: remove everything at once and stop every robot loop.
function RobotSpawner.clear()
	generation += 1
	paused = false
	table.clear(alive)
	table.clear(frozen)
	table.clear(aimed)
	EnemyFire.reset()
	for _, robot in activeFolder:GetChildren() do
		robot:Destroy()
	end
end

return RobotSpawner
