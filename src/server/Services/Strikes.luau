--!strict
-- The air strikes (StrikeRules): a player calls one, it picks its line when it shows up, and what stands on it is hit.
-- Clients draw it (Outpost/Strike.client) from a model in Workspace.FriendlyAir named Strike: Kind, Born (server time it showed up; moves on
-- with every pause), Spot and Way (its line). It hurts no player and no turret, and nothing can shoot it down. The kills are its caller's.
-- Player attributes StrafeWait and BombWait: 0 = you can call it, more = seconds until you can, nil = not now, or not bought.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ClassRules = require(Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("StrikeRules"))
local Dropships = require(script.Parent:WaitForChild("Dropships"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))
local TurretService = require(script.Parent:WaitForChild("TurretService"))

local Strikes = {}
Strikes.squad = nil :: (() -> { Model })? -- PhaseService: our own people on the ground

local TANK, SHIP = 6, 5 -- what one is worth on its line, in troopers

type Run = { kind: Rules.Kind, name: string, owner: Player, t: number, born: number, model: Model?, line: CFrame, k: number } -- t: below 0 it is still on its way; k: hits so far
local runs: { [Run]: true } = {}
local state = ReplicatedStorage:WaitForChild("GameState")
local air = Workspace:WaitForChild("FriendlyAir") -- Guardians made it
local land = RaycastParams.new()
land.FilterType, land.FilterDescendantsInstances, land.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, false

local function owns(player: Player, name: string): boolean
	return player:GetAttribute(name .. "Run") == true
end

function Strikes.arm(player: Player)
	for name, kind in Rules.KINDS do
		player:SetAttribute(kind.wait, if owns(player, name) then 0 else nil)
	end
end
function Strikes.disarm(player: Player)
	for _, kind in Rules.KINDS do
		player:SetAttribute(kind.wait, nil)
	end
end

function Strikes.call(player: Player, name: string)
	local kind = Rules.KINDS[name]
	if not kind then
		return
	elseif not owns(player, name) then
		Net.fireClient(player, "UINotice", `Buy the {kind.word:lower()} in the Turret Workshop first.`)
		return
	elseif player:GetAttribute(kind.wait) ~= 0 then
		return
	end
	player:SetAttribute(kind.wait, kind.every * (ClassRules.of(player).calls or 1))
	runs[{ kind = kind, name = name, owner = player, t = -Rules.CALL, born = 0, model = nil, line = CFrame.identity, k = 0 }] = true
	Net.fireAll("UINotice", `{kind.word} on its way. Stay out of its line.`, "Strike")
end

local function ground(at: Vector3): Vector3
	local hit = Workspace:Raycast(Vector3.new(at.X, 300, at.Z), Vector3.new(0, -400, 0), land)
	return if hit then hit.Position else at
end

-- It is here: where are they now?
local function show(r: Run): boolean
	local marks, keep = {}, {}
	for _, robot in TurretService.robots() do
		local root = robot.PrimaryPart
		local on = if root then root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * r.kind.first * 0.4 else Vector3.zero -- they stop and go
		table.insert(marks, { at = TurretService.chest(robot) + on, worth = 1 })
	end
	local tank = Tanks.course(Vector3.zero)
	if tank then
		table.insert(marks, { at = tank(r.kind.first), worth = TANK })
	end
	for _, ship in Dropships.courses(Vector3.zero) do
		if math.max(ship.at(r.kind.first).Y, ship.at(Rules.when(r.kind, r.kind.count)).Y) < 14 then -- it stays on the ground all through it
			table.insert(marks, { at = ship.at(r.kind.first), worth = SHIP })
		end
	end
	for _, one in if Strikes.squad then Strikes.squad() else {} do
		table.insert(keep, one:GetPivot().Position)
	end
	local spot, way = Rules.best(r.kind, marks, keep)
	if not spot then
		return false
	end
	spot = ground(spot)
	r.line, r.born = Rules.frame(spot, way), Workspace:GetServerTimeNow() - r.t
	local model = Instance.new("Model")
	model.Name = "Strike"
	for name, value in { Kind = r.name, Born = r.born, Spot = spot, Way = way } :: { [string]: any } do
		model:SetAttribute(name, value)
	end
	r.model, model.Parent = model, air
	return true
end

local function step(r: Run, dt: number)
	r.t += dt
	if r.t < 0 then
		return
	end
	local kind, model = r.kind, r.model
	if not model then
		if not show(r) then
			runs[r] = nil
			if r.owner:GetAttribute(kind.wait) ~= nil then
				r.owner:SetAttribute(kind.wait, 0)
			end
			Net.fireAll("UINotice", `{kind.word} called off: nobody down there.`, "Called off")
		end
		return
	end
	local born = Workspace:GetServerTimeNow() - r.t
	if math.abs(born - r.born) > 0.05 then -- there was a pause
		r.born = born
		model:SetAttribute("Born", born)
	end
	while r.k < kind.count and r.t >= Rules.when(kind, r.k + 1) do
		r.k += 1
		local at = ground(r.line * Rules.where(kind, r.k))
		RobotSpawner.blast(r.owner, at, kind.damage, kind.radius, true)
		Tanks.blast(r.owner, at, kind.radius, kind.tank)
		Dropships.blast(r.owner, at, kind.rounds, kind.radius)
	end
	if r.t >= kind.total then
		runs[r] = nil
		model:Destroy()
	end
end

-- Mission seconds, for the waits.
function Strikes.tick(dt: number)
	for _, player in Players:GetPlayers() do
		for _, kind in Rules.KINDS do
			local left = player:GetAttribute(kind.wait)
			if typeof(left) == "number" and left > 0 then
				player:SetAttribute(kind.wait, math.max(0, left - dt))
			end
		end
	end
end

-- The mission is over.
function Strikes.clear()
	for r in runs do
		if r.model then
			r.model:Destroy()
		end
	end
	table.clear(runs)
	for _, player in Players:GetPlayers() do
		Strikes.disarm(player)
	end
end

RunService.Heartbeat:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	for r in table.clone(runs) do
		step(r, math.min(dt, 0.25))
	end
end)

return Strikes
