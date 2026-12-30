--!strict
-- The rifle troopers. One steps off a dropship (Dropships) and hunts the nearest player or turret: aim, burst, get behind something nearer
-- (parts tagged Cover), do it again (TrooperRules).
-- Rewards and who can be hunted are the caller's (hooks). Its bolts are EnemyFire's; what players see is Outpost/Troopers.client, from
-- its attributes Aiming (the red line is on) and Stance (it kneels), and its ObjectValue Target.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Timing = require(Shared:WaitForChild("Rules"):WaitForChild("Timing"))
local TrooperRules = require(Shared.Rules:WaitForChild("TrooperRules"))
local Takes = require(Shared:WaitForChild("Takes"))
local RobotSounds = require(Shared:WaitForChild("RobotSounds"))
local Shots = require(Shared:WaitForChild("Shots"))
local EnemyFire = require(script.Parent:WaitForChild("EnemyFire"))
local JetKit = require(Shared:WaitForChild("JetKit"))

local RobotSpawner = {}

export type Hooks = {
	onDied: (killer: Player?, elite: boolean, robot: Model) -> (),
	targets: () -> { Model }, -- the characters it may hunt
	air: () -> { Model }, -- our Guardians: they draw a share of the fire, nobody walks after them
	hit: EnemyFire.Hit, -- its bolt landed
}
export type Stats = { health: number, damage: number, speed: number, shooters: number }

local template: Model
local activeFolder: Folder
local frozen: { [Model]: any } = {}
local alive: { [Model]: boolean } = {}
local paused = false
local stunned: { [Model]: number } = {} -- frozen by an EMP, or held for a knife: which time
local stuns = 0
local boarded: { [Model]: (wait: number) -> () } = {} -- still in a dropship: what lets it go (RobotSpawner.land)
local startled: { [Model]: () -> () } = {} -- one next to it was just shot down
local generation = 0 -- bumped by clear(); stale robot loops exit

local ELITE = { size = 1.3, health = 3, damage = 1.5, tint = Color3.fromRGB(255, 96, 84) } -- red reads as "tougher" at a glance
local GOLD = Color3.fromRGB(255, 196, 70)
local MUZZLE = Vector3.new(0.3, 0.7, -2.6) -- from its root; clients draw the bolt from the rifle itself
local LIES = 4 -- seconds the pieces stay (Troopers.client fades them)
-- It comes apart in seven: head, arms, legs, torso and rifle (vault: Enemy break-apart studies)
local SEAMS = { Head = "Neck", RightUpperArm = "RightShoulder", LeftUpperArm = "LeftShoulder", RightUpperLeg = "RightHip", LeftUpperLeg = "LeftHip" }
local aimed: { [Model]: number } = {} -- how many are aiming at it now
local covers: { TrooperRules.Box } = {}
local taken: { [number]: Model } = {} -- cover by index: who is behind it, or on the way
local WIDE, KNEE = 1.7, 1.1 -- studs: half a trooper, and how high a thing has to be to stop it
local REPATH = 2.5 -- seconds a way round stays good
-- They stay in their lane: the ways between two lanes are laid with Limestone, and dear, unless their prey is in there.
local AGENT = { AgentRadius = 2.6, AgentHeight = 6, AgentCanJump = false, WaypointSpacing = math.huge, Costs = { Limestone = 6 } }
local solid, hills = RaycastParams.new(), RaycastParams.new()

-- Waits `seconds` of unpaused time; false if clear() ran meanwhile.
-- robot: whose wait it is; a stunned one's stands still too.
local function activeWait(seconds: number, run: number, robot: Model?): boolean
	return (Timing.activeWait(seconds, function()
		return generation ~= run
	end, function()
		return paused or (robot ~= nil and stunned[robot] ~= nil)
	end))
end

-- For who flies one (server/Jets): false when the mission is over.
function RobotSpawner.wait(seconds: number, robot: Model): boolean
	return activeWait(seconds, generation, robot) and alive[robot] ~= nil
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
	template = ServerStorage:WaitForChild("EnemyTrooper") :: Model -- built by tools/PrepareEnemyTrooper
	local folder = Instance.new("Folder")
	folder.Name = "ActiveRobots"
	folder.Parent = workspace
	activeFolder = folder
	EnemyFire.init(folder)
	local arena = workspace:WaitForChild("OutpostArena")
	solid.FilterType, solid.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { arena }
	solid.RespectCanCollide = true -- what they would walk into: the simple boxes, not the shapes a bolt meets
	hills.FilterType, hills.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { workspace.Terrain }
	hills.IgnoreWater = true
	for _, part in CollectionService:GetTagged("Cover") do
		if part:IsA("BasePart") and part:IsDescendantOf(arena) then
			table.insert(covers, { at = part.CFrame, size = part.Size })
		end
	end
end

-- Something else they would walk into.
function RobotSpawner.obstacle(thing: Instance)
	solid:AddToFilter(thing)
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
		if robot:IsA("Model") and (value or not stunned[robot]) then
			setRobotFrozen(robot, value)
		end
	end
end

-- Stands where it is, sees nothing and does nothing, but can be hurt. Clients show it from the attribute Stunned.
function RobotSpawner.hold(robot: Model, seconds: number)
	local run = generation
	stuns += 1
	local this = stuns
	stunned[robot] = this
	setRobotFrozen(robot, true)
	local data = frozen[robot]
	if data and data.shield then
		data.shield:Destroy()
		data.shield = nil
	end
	task.spawn(function()
		if activeWait(seconds, run) and stunned[robot] == this then
			RobotSpawner.free(robot)
		end
	end)
end
function RobotSpawner.free(robot: Model)
	stunned[robot] = nil
	robot:SetAttribute("Stunned", nil)
	setRobotFrozen(robot, false)
end

-- An EMP: everyone this near stands frozen. elite: the share of the time that works on a big red one.
function RobotSpawner.stun(at: Vector3, radius: number, seconds: number, elite: number)
	for robot in alive do
		local root = robot.PrimaryPart
		if root and (root.Position - at).Magnitude <= radius and not robot:GetAttribute("Knifed") then
			robot:SetAttribute("Stunned", true)
			RobotSpawner.hold(robot, seconds * (if robot:GetScale() > 1.1 then elite else 1))
		end
	end
end

local function fateOf(robot: Model): string
	local humanoid = robot:FindFirstChildOfClass("Humanoid")
	return TrooperRules.fate(humanoid and humanoid:GetAttribute("Zone"), humanoid ~= nil and humanoid:GetAttribute("ByTurret") == true, robot:GetAttribute("Blown") == true, robot:GetAttribute("Jet") ~= nil)
end

-- away: the way the shot that finished it was going.
local function breakUp(robot: Model, away: Vector3)
	if robot:GetAttribute("CutOn") or fateOf(robot) ~= "Apart" then -- every client cuts its own or lets it fall (Outpost/Slicer); this one only holds still
		for _, part in robot:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanCollide, part.CanQuery = false, false -- nobody sees it: shots go through
				part.Anchored = true
			end
		end
		return
	end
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
		local auto = humanoid:GetAttribute("ByTurret") == true
		local now = os.clock()
		if health > 0 and health < before and TrooperRules.interrupt(robot:GetAttribute("Aiming") == true,
			elite, auto, humanoid:GetAttribute("Zone"), (before - health) / humanoid.MaxHealth, now - dodged) then
			-- Invalidate the current volley, including bolts still waiting in its burst.
			dodges, dodged, struck = dodges + 1, now, false
			robot:SetAttribute("Aiming", nil)
			robot:SetAttribute("Reeling", now) -- clients throw him back; he stands there for the rest of the time he would have aimed
		else
			struck = struck or (health < before and not auto)
		end
		before = health
	end)

	startled[robot] = function()
		struck = true
	end
	robot.Destroying:Once(function()
		startled[robot] = nil
	end)

	local function gone(): boolean
		return not robot.Parent or humanoid.Health <= 0 or not alive[robot]
	end
	local goal, corners, corner, found = root.Position, {} :: { Vector3 }, 1, -math.huge -- the way round, and when it was found
	-- Called every tick of a wait: on to the next corner.
	local function walk()
		while corner < #corners and ((corners[corner] - root.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5 do
			corner += 1
		end
		humanoid:MoveTo(corners[corner] or goal)
	end
	-- Straight there if nothing is in between, round it if something is. false: there is no way round.
	local function head(to: Vector3): boolean
		local moved = (to - goal).Magnitude > 8
		goal = to
		local feet = root.Position - Vector3.new(0, (humanoid.HipHeight + root.Size.Y / 2), 0)
		local along = (to - root.Position) * Vector3.new(1, 0, 1)
		if along.Magnitude < 3 or not (Workspace:Spherecast(feet + Vector3.new(0, KNEE + WIDE, 0), WIDE, along, solid) or Workspace:Raycast(feet + Vector3.new(0, 4, 0), along, hills)) then
			corners = {}
			walk()
			return true
		elseif #corners == 0 or moved or os.clock() - found > REPATH then
			local path = PathfindingService:CreatePath(AGENT)
			local floor = Workspace:Raycast(to + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), hills)
			local ok = pcall(path.ComputeAsync, path, feet, if floor then floor.Position else to)
			corners, corner, found = {}, 2, os.clock()
			if ok and path.Status == Enum.PathStatus.Success then
				for _, point in path:GetWaypoints() do
					table.insert(corners, point.Position)
				end
			end
		end
		walk()
		return #corners > 0
	end
	local function kneel(low: boolean)
		if low ~= (robot:GetAttribute("Stance") ~= nil) then
			robot:SetAttribute("Stance", if low then "crouch" else nil)
			humanoid.HipHeight += TrooperRules.KNEEL * size * (if low then -1 else 1)
		end
	end
	local mine: number? = nil -- the cover it holds
	local function leave()
		if mine and taken[mine] == robot then
			taken[mine] = nil
		end
		mine = nil
	end
	robot.Destroying:Once(leave)
	humanoid.Died:Once(leave)
	local function go(to: Vector3)
		local others = {}
		for other in alive do
			local at = if other ~= robot then other.PrimaryPart else nil
			if at then
				table.insert(others, at.Position)
			end
		end
		head(TrooperRules.apart(to, others))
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
	local marching = false -- on its way somewhere while it waits
	-- Waits, turning with the prey. A dodge cuts it short. false: this trooper is finished.
	local function hold(seconds: number, prey: Model): boolean
		while seconds > 0 do
			look(prey)
			if marching then
				walk()
			end
			if not activeWait(math.min(0.1, seconds), run, robot) or gone() then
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
		side, dodges, marching = -side, dodges + 1, false
		robot:SetAttribute("Aiming", nil)
		kneel(false)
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
		marching = false
		kneel(false)
		humanoid:MoveTo(root.Position)
		robot:SetAttribute("Aiming", true)
		local steady = dodges
		local up = hold(TrooperRules.AIM, prey)
		local reach = if prey:HasTag("Guardian") then TrooperRules.SKY * 1.2 else nil
		local share = math.random() * 0.9 -- the whole burst leads you as well, or as badly
		for _ = 1, if up and dodges == steady then TrooperRules.BURST else 0 do
			local from, body = muzzle(), prey.PrimaryPart
			if not EnemyFire.clear(root.Position, from) then -- its rifle sticks through a wall
				break
			end
			local at = TrooperRules.lead(from, EnemyFire.middle(prey), if body then body.AssemblyLinearVelocity else Vector3.zero, share)
			EnemyFire.shoot(robot, from, TrooperRules.scatter(at - from, math.random(), math.sqrt(math.random())), prey, damage, hooks.hit, reach)
			up = hold(TrooperRules.GAP, prey)
			if not up or dodges ~= steady then
				break
			end
		end
		robot:SetAttribute("Aiming", nil)
		return up
	end

	-- Between two bursts: behind the best cover near it, kneeling if that is low, or just nearer when there is none.
	-- Twice behind the same one, then it has to move on.
	local last, stays = 0, 0
	local function rest(prey: Model, seconds: number): boolean
		leave()
		local no = taken
		if stays >= TrooperRules.COVER_STAY then
			no = table.clone(taken)
			no[last] = robot
		end
		local hide = if elite then nil else TrooperRules.cover(root.Position, EnemyFire.middle(prey), covers, no)
		stays = if hide and hide.index == last then stays + 1 else 1
		last = if hide then hide.index else 0
		marching = true
		if not hide then
			go(TrooperRules.step(root.Position, EnemyFire.middle(prey), side))
			local up = hold(seconds, prey)
			marching = false
			return up
		end
		mine, taken[hide.index] = hide.index, robot
		head(hide.spot)
		local before, until_ = dodges, os.clock() + TrooperRules.COVER_FAR / humanoid.WalkSpeed * 1.6
		while os.clock() < until_ and ((hide.spot - root.Position) * Vector3.new(1, 0, 1)).Magnitude > 1.6 do
			if not hold(0.1, prey) then
				return false
			elseif dodges ~= before then
				break
			end
		end
		marching = false
		if dodges ~= before then
			return true
		end
		humanoid:MoveTo(root.Position)
		kneel(hide.low)
		local up = hold(seconds, prey)
		kneel(false)
		return up
	end

	local lastPos, stuckFor, lost = root.Position, 0, -math.huge -- lost: when it last found no way to its prey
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
			local sees = near <= TrooperRules.RANGE and EnemyFire.clear(muzzle(), EnemyFire.middle(prey)) and EnemyFire.clear(root.Position, muzzle())
			local mark = prey
			for _, craft in hooks.air() do
				if TrooperRules.skyward(muzzle(), EnemyFire.middle(craft)) and math.random() < TrooperRules.SKY_SHARE and EnemyFire.clear(muzzle(), EnemyFire.middle(craft)) then
					mark = craft
				end
			end
			if (sees or mark ~= prey) and (aimed[mark] or 0) < shooters then
				aimed[mark] = (aimed[mark] or 0) + 1
				target.Value = mark
				local up = volley(mark)
				if generation ~= run then
					return
				end
				target.Value = prey
				aimed[mark] -= 1
				if not up then
					return
				end
				waitFor = TrooperRules.REST_MIN + math.random() * (TrooperRules.REST_MAX - TrooperRules.REST_MIN)
				if math.random() < 0.3 then
					side = -side
				end
			end
			if sees then
				if not rest(prey, waitFor) then
					return
				end
				if mine and not EnemyFire.clear(muzzle(), EnemyFire.middle(prey)) then -- too tall to shoot over: round the side it likes
					local box = covers[mine]
					local out = (EnemyFire.middle(prey) - root.Position) * Vector3.new(1, 0, 1)
					local across = if out.Magnitude > 0.1 then out.Unit:Cross(Vector3.yAxis) * side else Vector3.xAxis
					marching = true
					head(root.Position + across * (math.max(box.size.X, box.size.Z) / 2 + 3))
					local up = hold(0.9, prey)
					marching = false
					if not up then
						return
					end
				end
				continue
			end
			look(nil)
			leave()
			-- All the way to you by its own lane; a step at a time would pull it over the walls into the next. You may stand on
			-- something no path reaches: then it does come a step at a time.
			local at = EnemyFire.middle(prey)
			if os.clock() - lost > REPATH and not head(at) then
				lost = os.clock()
			end
			if os.clock() - lost <= REPATH then
				go(TrooperRules.step(root.Position, at, 0))
			end
			stuckFor = if (root.Position - lastPos).Magnitude < 0.6 then stuckFor + 1 else 0
			if stuckFor >= 3 then
				humanoid.Jump = true
				stuckFor, found = 0, -math.huge -- and look for another way
			end
			lastPos = root.Position
		end
		if not activeWait(waitFor, run, robot) then
			return
		end
	end
end

-- out: it stands on something above the land at `at` (a dropship's bay), and walks to here before it looks for prey.
-- ship: its model. It stands in there and is nobody yet, until RobotSpawner.land.
-- still: something to shoot at; it only stands there. jet: a jet trooper, and what it starts with (server/Jets).
function RobotSpawner.spawn(at: Vector3, stats: Stats, elite: boolean, hooks: Hooks, out: Vector3?, still: boolean?, jet: string?, ship: Model?): Model?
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
	if jet then
		JetKit.dress(robot)
		robot:SetAttribute("Jet", jet)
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
	local floor = if out then nil else Workspace:Raycast(at + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), hills)
	local pos = (if floor then floor.Position else at) + Vector3.new(0, bottomOffset + 0.25, 0)
	robot:PivotTo(if out then CFrame.lookAlong(pos, (out - at) * Vector3.new(1, 0, 1)) else CFrame.new(pos) * (pivot - pivot.Position))
	local root = robot:FindFirstChild("HumanoidRootPart") :: BasePart?
	if ship and root then
		root.Anchored = true
		humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false) -- held still it "falls over", and takes 2 s to get up
		robot:SetAttribute("Riding", true)
		for _, part in robot:GetDescendants() do
			if part:IsA("BasePart") then
				part.CollisionGroup = Shots.RIDERS
			end
		end
	end
	robot.Parent = ship or activeFolder
	if root and not ship then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	alive[robot] = if ship then nil else true
	local run = generation

	local previousHealth = humanoid.Health
	local lastGunner: Player? = nil
	humanoid.HealthChanged:Connect(function(health)
		if health < previousHealth and generation == run then
			lastGunner = shooterOf(humanoid) or lastGunner
			if lastGunner and lastGunner.Parent and not humanoid:GetAttribute("ByTurret") then -- hit markers are for your own aim
				Net.fireClient(lastGunner, "HitConfirmed", robot, humanoid:GetAttribute("Zone"))
				Net.fireClient(lastGunner, "EnemyDamaged", robot.Name, math.max(0, health), humanoid.MaxHealth, previousHealth - health)
			end
			Takes.play(RobotSounds.STRUCK, { at = root or robot, volume = 0.145, pitch = 1.15, spread = 0.07, every = 0.05 })
		end
		previousHealth = health
	end)
	humanoid.Died:Connect(function()
		if not alive[robot] then
			return
		end
		alive[robot] = nil
		RobotSpawner.free(robot) -- or it comes apart anchored
		if root and not humanoid:GetAttribute("ByTurret") then -- the ones beside it look for somewhere else to stand
			for other, startle in startled do
				local at = if alive[other] then other.PrimaryPart else nil
				if at and (at.Position - root.Position).Magnitude < TrooperRules.STARTLES then
					startle()
				end
			end
		end
		if generation == run then
			hooks.onDied(lastGunner or shooterOf(humanoid), elite, robot)
		end
		local fate = fateOf(robot)
		if fate == "Apart" or robot:GetAttribute("CutOn") then
			Takes.play(RobotSounds.BURST, { at = root or robot, volume = 0.4, pitch = 0.95, spread = 0.08, every = 0.05 })
		end
		if fate ~= "Down" or robot:GetAttribute("CutOn") then
			Takes.play(RobotSounds.TORN, { at = root or robot, volume = 0.13, pitch = 0.85, spread = 0.1, every = 0.05 })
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
		stunned[robot] = nil
		alive[robot] = nil
		boarded[robot] = nil
	end)
	if paused and not ship then
		setRobotFrozen(robot, true)
	end

	if root and not still then
		local function go()
			local left = 4 -- seconds to get off; then it fights from wherever it is
			while out and left > 0 and humanoid.Health > 0 and ((out - root.Position) * Vector3.new(1, 0, 1)).Magnitude > 2.5 do
				humanoid:MoveTo(out)
				if not activeWait(0.1, run, robot) then
					return
				end
				left -= 0.1
			end
			for _, part in if ship then robot:GetDescendants() else {} do
				if part:IsA("BasePart") then
					part.CollisionGroup = "Default"
				end
			end
			fight(robot, humanoid, root, damage, stats.shooters, elite, hooks, run)
		end
		if ship then
			boarded[robot] = function(wait)
				alive[robot] = true
				robot.Parent = activeFolder
				root.Anchored = false
				pcall(function()
					root:SetNetworkOwner(nil)
				end)
				if activeWait(wait, run, robot) and humanoid.Health > 0 then
					robot:SetAttribute("Riding", nil)
					go()
				end
			end
		else
			task.spawn(go)
		end
	end
	return robot
end

-- Its ship is down: from now on it is one of them. wait: seconds until it is its turn at the door.
function RobotSpawner.land(robot: Model, wait: number)
	local let = boarded[robot]
	boarded[robot] = nil
	if let and robot.Parent then
		task.spawn(let, wait)
	end
end

-- The golden one: it runs in along these places, has a look, and runs back out. Attribute Gold. gone: it got away.
function RobotSpawner.gold(points: { Vector3 }, stats: Stats, hooks: Hooks, gone: () -> ()): Model?
	local robot = RobotSpawner.spawn(points[1], stats, false, hooks, nil, true)
	local humanoid = robot and robot:FindFirstChildOfClass("Humanoid")
	local root = robot and robot.PrimaryPart
	if not robot or not humanoid or not root then
		return nil
	end
	for _, part in robot:GetDescendants() do
		if part:IsA("SurfaceAppearance") then
			part.Color = GOLD
		end
	end
	robot:SetAttribute("Gold", true)
	local run = generation
	task.spawn(function()
		local way = table.clone(points)
		for i = #points - 1, 1, -1 do
			table.insert(way, points[i])
		end
		for i, at in way do
			local left = 20 -- seconds for one leg of it, should something be in its way
			while left > 0 and ((at - root.Position) * Vector3.new(1, 0, 1)).Magnitude > 3 do
				humanoid:MoveTo(at)
				if not activeWait(0.15, run, robot) or humanoid.Health <= 0 or not robot.Parent then
					return
				end
				left -= 0.15
			end
			if i == #points and not activeWait(1.2, run, robot) then
				return
			end
		end
		if humanoid.Health > 0 and robot.Parent then
			robot:Destroy()
			gone()
		end
	end)
	return robot
end

-- Who is within `radius` studs, nearest first.
function RobotSpawner.near(at: Vector3, radius: number): { Model }
	local found: { { robot: Model, away: number } } = {}
	for robot in alive do
		local root, humanoid = robot.PrimaryPart, robot:FindFirstChildOfClass("Humanoid")
		local away = if root and humanoid and humanoid.Health > 0 then (root.Position - at).Magnitude else math.huge
		if away <= radius then
			table.insert(found, { robot = robot, away = away })
		end
	end
	table.sort(found, function(a, b)
		return a.away < b.away
	end)
	local out = {}
	for i, it in found do
		out[i] = it.robot
	end
	return out
end

-- Something of `by`'s bursts: every robot takes its share.
-- quiet: no hit markers, as for a turret's (they are for your own aim).
function RobotSpawner.blast(by: Player, at: Vector3, damage: number, radius: number, quiet: boolean?)
	for robot in alive do
		local target, root = robot:FindFirstChildOfClass("Humanoid"), robot:FindFirstChild("HumanoidRootPart")
		local share = if target and target.Health > 0 and root and root:IsA("BasePart") then Arsenal.burst(damage, (root.Position - at).Magnitude, radius) else 0
		if target and share > 0 then
			target:SetAttribute("LastHitBy", by.UserId)
			target:SetAttribute("ByTurret", quiet)
			target:SetAttribute("Zone", nil)
			robot:SetAttribute("Blown", if share >= target.Health then true else nil)
			target:TakeDamage(share)
			if target.Health > 0 then
				robot:SetAttribute("Blown", nil)
			end
		end
	end
end

-- The mission is over: remove everything at once and stop every robot loop.
function RobotSpawner.clear()
	generation += 1
	paused = false
	table.clear(alive)
	table.clear(frozen)
	table.clear(stunned)
	table.clear(aimed)
	table.clear(taken)
	table.clear(boarded)
	EnemyFire.reset()
	for _, robot in activeFolder:GetChildren() do
		robot:Destroy()
	end
end

return RobotSpawner
