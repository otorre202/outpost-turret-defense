--!strict
-- The knife (KnifeRules): the server picks the enemy in front of you, puts you next to him, and he dies when the blade goes in. Nothing
-- hurts you meanwhile (PhaseService.onHit asks busy). Clients play it (Outpost/Takedown.client) from the message Takedown.
-- Attributes: Knifing on the player, Knifed on the trooper.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Shots = require(Shared:WaitForChild("Shots"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("KnifeRules"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))

local Takedown = {}
local state = ReplicatedStorage:WaitForChild("GameState")

type Active = { player: Player, root: BasePart, robot: Model, take: Rules.Take, t: number, killed: boolean }
local active: { [Player]: Active } = {}
local ready: { [Player]: number } = {}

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

-- Where his feet would be, at this place.
local function floor(at: Vector3, tall: number, ray: RaycastParams): Vector3?
	local hit = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -tall - 4, 0), ray)
	return if hit then Vector3.new(at.X, hit.Position.Y + tall, at.Z) else nil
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
	local kind = Rules.kind(way, body.CFrame.LookVector)
	local take, size = Rules.TAKES[kind], robot:GetScale()
	local tall = humanoid.HipHeight + root.Size.Y / 2
	local at = floor(body.Position - way * (take.apart + (size - 1) * 0.8), tall, ray)
	if not at or math.abs(at.Y - here.Y) > Rules.STEP then
		return
	end
	local mine = CFrame.lookAlong(at, way)
	local his = CFrame.lookAlong(body.Position, if kind == "Back" then way else -way)
	robot:SetAttribute("Stunned", nil)
	robot:SetAttribute("Aiming", nil)
	robot:SetAttribute("Knifed", true)
	RobotSpawner.hold(robot, take.ends + 0.5)
	player:SetAttribute("Knifing", true)
	root.Anchored = true
	local close = TweenInfo.new(Rules.CLOSE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(root, close, { CFrame = mine }):Play()
	TweenService:Create(body, close, { CFrame = his }):Play()
	active[player] = { player = player, root = root, robot = robot, take = take, t = 0, killed = false }
	Net.fireAll("Takedown", player, robot, kind, mine, his)
end

RunService.Heartbeat:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	for player, a in table.clone(active) do
		a.t += dt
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
	ready[player] = nil
end)

-- The mission is over.
function Takedown.clear()
	for _, a in table.clone(active) do
		finish(a)
	end
end

return Takedown
