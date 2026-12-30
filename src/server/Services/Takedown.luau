--!strict
-- The knife (KnifeRules): the server picks the enemy in front of you, puts you next to him, and he dies when the blade goes in. Nothing
-- hurts you meanwhile (PhaseService.onHit asks busy). Clients play it (Outpost/Takedown.client) from the message Takedown.
-- Attributes: Knifing on the player, Knifed on the trooper.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Shots = require(Shared:WaitForChild("Shots"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("KnifeRules"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))

local Takedown = {}
local state = ReplicatedStorage:WaitForChild("GameState")

type Active = { player: Player, root: BasePart, robot: Model, take: typeof(Rules.TAKES.Ghost), t: number, killed: boolean, mine: CFrame?, his: CFrame } -- mine, his: where they are when it is over
local MOVES = 0.3 -- seconds in, both are put where they end up: by then every client draws the bodies from the take, wherever that is
local active: { [Player]: Active } = {}
local ready: { [Player]: number } = {}
local lasts: { [Player]: string } = {} -- the one each did last

function Takedown.busy(player: Player): boolean
	return active[player] ~= nil
end

local function finish(a: Active)
	active[a.player] = nil
	ready[a.player] = os.clock() + Rules.EVERY
	a.player:SetAttribute("Knifing", nil)
	if a.root.Parent then
		a.root.Anchored = false
		a.root.AssemblyLinearVelocity = Vector3.zero
	end
	if not a.killed and a.robot.Parent then -- cut short: he gets away
		a.robot:SetAttribute("Knifed", nil)
		RobotSpawner.free(a.robot)
	end
end

-- The floor here. at: about where somebody's middle is.
local function floor(at: Vector3, ray: RaycastParams): Vector3?
	local hit = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -Rules.TALL - 4, 0), ray)
	return if hit then hit.Position else nil
end

-- Is there room for this one, going at him this way? The floor it starts on, the slope, and what is wrong with it (0: nothing).
local function room(kind: string, at: Vector3, way: Vector3, here: Vector3, ray: RaycastParams): (CFrame?, Vector3, number)
	local take = Rules.TAKES[kind]
	local start = floor(at - way * take.apart, ray)
	if not start or math.abs(start.Y + Rules.TALL - here.Y) > Rules.STEP then
		return nil, Vector3.zero, math.huge
	end
	local base, ground, wrong = CFrame.lookAlong(start, way), {}, 0
	for _, spot in take.room do
		local over = base * (spot + Vector3.new(0, Rules.TALL, 0))
		local under = floor(over, ray)
		if under then
			table.insert(ground, Vector3.new(spot.X, under.Y - start.Y, spot.Z))
		end
		if not under or Workspace:Raycast(at, over - at, ray) then
			wrong += 5 -- a wall, or an edge
		end
	end
	local slope, off = Rules.slope(ground)
	return base, slope, wrong + (if off > Rules.ROUGH then off else 0)
end

-- char: theirs, up and on the planet.
function Takedown.start(player: Player, char: Model)
	local root, humanoid = char.PrimaryPart, char:FindFirstChildOfClass("Humanoid")
	if active[player] or os.clock() < (ready[player] or 0) or not root or not humanoid then
		return
	end
	local robots, spots = {}, {}
	for _, robot in (Workspace:FindFirstChild("ActiveRobots") :: Instance):GetChildren() do
		local target, body = robot:FindFirstChildOfClass("Humanoid"), (robot :: Model).PrimaryPart
		if target and target.Health > 0 and body and not robot:GetAttribute("Knifed") then
			table.insert(robots, robot :: Model)
			table.insert(spots, body.Position)
		end
	end
	local here = root.Position
	local i = Rules.choose(here, root.CFrame.LookVector, spots)
	if not i then
		return
	end
	local robot, body = robots[i], robots[i].PrimaryPart :: BasePart
	local list: { Instance } = { Workspace:FindFirstChild("ActiveRobots") :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local ray = Shots.params(list)
	local way = (body.Position - here) * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 0.2 then way.Unit else root.CFrame.LookVector
	if Workspace:Raycast(here, body.Position - here, ray) then
		return -- a wall in between
	end
	local kind, base, slope, least = nil, nil, Vector3.zero, math.huge
	for _, try in Rules.kinds(way, body.CFrame.LookVector, lasts[player]) do
		for _, degrees in Rules.TURNS do
			local on, lean, wrong = room(try, body.Position, CFrame.Angles(0, math.rad(degrees), 0) * way, here, ray)
			if on and wrong < least then
				kind, base, slope, least = try, on, lean, wrong
			end
			if least == 0 then
				break
			end
		end
		if least == 0 then
			break
		end
	end
	if not kind or not base then
		return
	end
	local take = Rules.TAKES[kind]
	lasts[player] = kind
	robot:SetAttribute("Stunned", nil)
	robot:SetAttribute("Aiming", nil)
	robot:SetAttribute("Knifed", true)
	RobotSpawner.hold(robot, take.ends + 0.5)
	player:SetAttribute("Knifing", true)
	root.Anchored = true
	active[player] = { player = player, root = root, robot = robot, take = take, t = 0, killed = false, mine = Rules.stand(base, slope, take.mine), his = Rules.stand(base, slope, take.his) }
	Net.fireAll("Takedown", player, robot, kind, base, slope)
end

RunService.Heartbeat:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	for player, a in table.clone(active) do
		a.t += dt
		if a.mine and a.t >= MOVES then
			a.root.CFrame, a.mine = a.mine, nil
			if a.robot.PrimaryPart then
				a.robot.PrimaryPart.CFrame = a.his
			end
		end
		if not a.killed and a.t >= a.take.kill then
			a.killed = true
			local target = a.robot:FindFirstChildOfClass("Humanoid")
			if target and target.Health > 0 then
				target:SetAttribute("LastHitBy", player.UserId)
				target:SetAttribute("ByTurret", nil)
				target:SetAttribute("Zone", "knife")
				target.Health = 0
			end
		end
		if a.t >= a.take.ends or not a.root.Parent or player.Parent ~= Players then
			finish(a)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	ready[player], lasts[player] = nil, nil
end)

-- The mission is over.
function Takedown.clear()
	for _, a in table.clone(active) do
		finish(a)
	end
end

return Takedown
