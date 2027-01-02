--!strict
-- The sword (SwordRules). The client says "I cut, looking that way"; the server decides which cut it is, whom it reaches and what it
-- does. Where the blade went through a trooper is left on it as the attributes CutOn and CutWay (a place, and the way across the cut):
-- RobotSpawner doesn't break that one up at its joints then, the clients cut it (Outpost/Slicer).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Shots = require(Shared:WaitForChild("Shots"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("SwordRules"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))
local EnemyFire = require(script.Parent:WaitForChild("EnemyFire"))

local Sword = {}
type Row = { cut: number, at: number }
local rows: { [Player]: Row } = {}
local SLACK = 3 -- studs: what a slow connection may be off
local EARLY = 0.12 -- seconds one cut may come too soon; the next one counts from when it should have come, so a row is never faster

local function strike(player: Player, root: BasePart, look: Vector3, cut: number)
	local here = root.Position
	local frame = CFrame.lookAlong(here, look)
	local across = frame:VectorToWorldSpace(Rules.normal(cut))
	for _, robot in RobotSpawner.near(here, Rules.REACH + SLACK + 4) do
		local body, humanoid = robot.PrimaryPart, robot:FindFirstChildOfClass("Humanoid")
		if not body or not humanoid or robot:GetAttribute("Knifed") or not Rules.reaches(here, look, body.Position, SLACK) or not EnemyFire.clear(here, body.Position) then
			continue
		end
		local on = body.Position + Vector3.new(0, (0.1 + 0.7 * math.random()) * robot:GetScale(), 0)
		robot:SetAttribute("CutOn", on)
		robot:SetAttribute("CutWay", across)
		robot:SetAttribute("CutToo", if cut == #Rules.CUTS then frame:VectorToWorldSpace(Vector3.new(0.35, 1, 0).Unit) else nil) -- the last of the three quarters it
		humanoid:SetAttribute("LastHitBy", player.UserId)
		humanoid:SetAttribute("ByTurret", nil)
		humanoid:SetAttribute("Zone", "blade")
		humanoid.Health -= humanoid.MaxHealth * Rules.share(robot:GetScale() > 1.1, robot:GetAttribute("Jet") ~= nil, robot:GetAttribute("Gold") == true)
		if humanoid.Health > 0 then -- the next thing that hits it may be a bullet
			robot:SetAttribute("CutOn", nil)
		end
	end
	local list = { Workspace:FindFirstChild("ActiveRobots") :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local hit = Workspace:Spherecast(here - frame.LookVector, 1.5, frame.LookVector * (Rules.REACH + 1), Shots.params(list))
	if hit then
		Tanks.struck(player, hit.Instance, Rules.HULL)
	end
end

-- char: theirs, up and on the planet.
function Sword.cut(player: Player, char: Model, look: Vector3)
	local root, now = char.PrimaryPart, os.clock()
	local flat = look * Vector3.new(1, 0, 1)
	if not root or not (flat.Magnitude > 0.05 and flat.Magnitude < 2) then -- this way round also rejects NaN
		return
	end
	local row = rows[player]
	if row and now - row.at < Rules.rest(row.cut) - EARLY then
		return
	end
	local cut = Rules.next(if row then row.cut else 0, if row then now - row.at else math.huge)
	rows[player] = { cut = cut, at = if row then math.max(now, row.at + Rules.rest(row.cut)) else now }
	Net.fireAll("Cut", player, cut, flat.Unit)
	task.delay(Rules.CUTS[cut].hit, function()
		if root.Parent and player:GetAttribute("Downed") == nil then
			strike(player, root, flat.Unit, cut)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	rows[player] = nil
end)

return Sword
