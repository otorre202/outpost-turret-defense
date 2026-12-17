--!strict
-- The current robot enemies, moved out of OutpostDefense (Phase 3 replaces them).
-- Spawns a robot on a route, walks it node to node, then attacks the Core.
-- Rewards and Core health are decided by the caller through hooks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Timing = require(Shared:WaitForChild("Rules"):WaitForChild("Timing"))

local RobotSpawner = {}

export type Hooks = { onDied: (Player?) -> (), onCoreHit: (number) -> () }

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

local BASE_HEALTH = 70
local HEALTH_PER_WAVE = 12
local WALK_SPEED = 10
local CORE_DAMAGE = 5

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

-- Route nodes for the i-th robot of a wave (round-robin over the entries).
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

function RobotSpawner.spawn(nodes: { BasePart }, wave: number, healthMult: number, hooks: Hooks): Model?
	local robot = template:Clone()
	local humanoid = robot:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		robot:Destroy()
		return nil
	end
	humanoid.MaxHealth = (BASE_HEALTH + math.max(0, wave - 1) * HEALTH_PER_WAVE) * healthMult
	humanoid.Health = humanoid.MaxHealth
	humanoid.WalkSpeed = WALK_SPEED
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
	local pos = nodes[1].Position + Vector3.new(0, bottomOffset + 0.25, 0)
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
			if lastGunner and lastGunner.Parent then
				Net.fireClient(lastGunner, "HitConfirmed")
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
			hooks.onDied(lastGunner or shooterOf(humanoid))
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
		for i = 2, #nodes do
			local node = nodes[i]
			while not gone() do
				if not activeWait(0.1, run) then
					return
				end
				local currentRoot = robot:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not currentRoot then
					break
				end
				local delta = currentRoot.Position - node.Position
				if Vector3.new(delta.X, 0, delta.Z).Magnitude < 4 then
					break
				end
				humanoid:MoveTo(node.Position)
				if not activeWait(0.3, run) then
					return
				end
			end
			if gone() then
				return
			end
		end
		while not gone() do
			if not activeWait(0.1, run) then
				return
			end
			local animate = robot:FindFirstChild("Animate")
			local play = animate and animate:FindFirstChild("Play")
			if play and play:IsA("BindableFunction") then
				task.spawn(function()
					pcall(function()
						play:Invoke("punch")
					end)
				end)
			end
			if not activeWait(0.2, run) or gone() then
				return
			end
			hooks.onCoreHit(CORE_DAMAGE)
			if not activeWait(1.3, run) then
				return
			end
		end
	end)
	return robot
end

-- Wave timer ran out: every live robot fades and sinks over 1 s, then is removed.
-- They stop counting as alive at once, so they give no rewards and deal no damage.
function RobotSpawner.retreatAll()
	for robot in alive do
		alive[robot] = nil
		setRobotFrozen(robot, false)
		local humanoid = robot:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = 0
		end
		for _, d in robot:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				TweenService:Create(d, TweenInfo.new(1), { Transparency = 1, CFrame = d.CFrame - Vector3.new(0, 3, 0) }):Play()
			elseif d:IsA("Decal") then
				TweenService:Create(d, TweenInfo.new(1), { Transparency = 1 }):Play()
			end
		end
		task.delay(1.05, function()
			if robot.Parent then
				robot:Destroy()
			end
		end)
	end
end

-- Defeat or restart: remove everything at once and stop every robot loop.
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
