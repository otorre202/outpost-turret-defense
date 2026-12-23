--!strict
-- The current robot enemies: stand-ins until the real troopers arrive.
-- A robot spawns at the edge of the map and hunts the nearest player. Rewards and who can be hunted are the caller's (hooks).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Timing = require(Shared:WaitForChild("Rules"):WaitForChild("Timing"))

local RobotSpawner = {}

export type Hooks = {
	onDied: (killer: Player?, elite: boolean) -> (),
	targets: () -> { Model }, -- the characters it may hunt
	hit: (prey: Model, damage: number) -> (), -- its punch landed
}
export type Stats = { health: number, damage: number, speed: number }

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

local REACH = 6 -- studs, root to root
local ELITE = { size = 1.3, health = 3, damage = 1.5 }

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
	template = ServerStorage:WaitForChild("OutpostRobotTemplate") :: Model
	local folder = Instance.new("Folder")
	folder.Name = "ActiveRobots"
	folder.Parent = workspace
	activeFolder = folder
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
	for _, robot in activeFolder:GetChildren() do
		if robot:IsA("Model") then
			setRobotFrozen(robot, value)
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
			if part:IsA("BasePart") then
				part.Color = part.Color:Lerp(Color3.fromRGB(150, 20, 16), 0.65) -- red reads as "tougher" at a glance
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
		task.spawn(function()
			if activeWait(2, run) and robot.Parent then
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

	task.spawn(function()
		local function gone(): boolean
			return not robot.Parent or humanoid.Health <= 0 or not alive[robot]
		end
		-- shortcut: straight at the target with a hop when stuck, fine on open ground. Use pathfinding once the map has walls.
		local lastPos, stuckFor = at, 0
		while not gone() do
			local waitFor = 0.3
			local body = robot:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not body then
				return
			end
			local prey: Model? = nil
			local near = math.huge
			for _, char in hooks.targets() do
				local d = (char:GetPivot().Position - body.Position).Magnitude
				if d < near then
					prey, near = char, d
				end
			end
			if not prey then
				humanoid:MoveTo(body.Position)
			elseif near <= REACH * (if elite then ELITE.size else 1) then
				humanoid:MoveTo(body.Position)
				local animate = robot:FindFirstChild("Animate")
				local play = animate and animate:FindFirstChild("Play")
				if play and play:IsA("BindableFunction") then
					task.spawn(function()
						pcall(function()
							play:Invoke("punch")
						end)
					end)
				end
				if not activeWait(0.35, run) or gone() then
					return
				end
				-- stepping back from the punch dodges it
				if (prey:GetPivot().Position - body.Position).Magnitude <= REACH * 1.3 then
					hooks.hit(prey, damage)
				end
				waitFor = 1.1
			else
				humanoid:MoveTo(prey:GetPivot().Position)
				stuckFor = if (body.Position - lastPos).Magnitude < 0.6 then stuckFor + 1 else 0
				if stuckFor >= 3 then
					humanoid.Jump = true
					stuckFor = 0
				end
				lastPos = body.Position
			end
			if not activeWait(waitFor, run) then
				return
			end
		end
	end)
	return robot
end

-- The mission is over: remove everything at once and stop every robot loop.
function RobotSpawner.clear()
	generation += 1
	paused = false
	table.clear(alive)
	table.clear(frozen)
	for _, robot in activeFolder:GetChildren() do
		robot:Destroy()
	end
end

return RobotSpawner
