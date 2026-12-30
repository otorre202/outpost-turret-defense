--!strict
-- The Guardians: a player calls one, it flies in, shoots whatever threatens us, and leaves (AirRules). One each.
-- Clients draw it (Outpost/Guardian.client) from a model in Workspace.FriendlyAir, tagged Guardian: Born (server time it was called; moves
-- on with every pause), Side, Owner, Missiles (left), Health, MaxHealth, and the ObjectValue Target. Shot down: Spot, Fall, Way and Down, as on a
-- dropship. Its unseen body is only there for the enemy to aim at: troopers (TrooperRules.skyward) and the dropship's guns.
-- Its guns are for troopers, its missiles for tanks and dropships. The kills are its owner's.
-- Player attribute AirWait: 0 = you can call it, more = seconds until you can, nil = not now.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ClassRules = require(Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("AirRules"))
local DropshipRules = require(Shared.Rules:WaitForChild("DropshipRules"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local TankRules = require(Shared.Rules:WaitForChild("TankRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local Dropships = require(script.Parent:WaitForChild("Dropships"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))
local TurretService = require(script.Parent:WaitForChild("TurretService"))

local Guardians = {}
Guardians.targets = nil :: (() -> { Model })? -- PhaseService: us, whom it keeps them off

type Craft = { model: Model, body: Part, health: number, damage: number, wait: number, down: { over: number, spot: Vector3, hit: boolean }?, owner: Player, side: number, t: number, born: number, yaw: number, aim: ObjectValue, prey: Model?, ready: number, gun: number, missiles: number, rest: number }
local crafts: { [Craft]: true } = {}
local flying: { [{ at: Vector3, left: number, by: Player, ship: Model? }]: true } = {} -- missiles under way; ship: the dropship it is for, nil for a tank
local state = ReplicatedStorage:WaitForChild("GameState")
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "FriendlyAir", Workspace

function Guardians.arm(player: Player)
	player:SetAttribute("AirWait", 0)
end
function Guardians.disarm(player: Player)
	player:SetAttribute("AirWait", nil)
end

-- What this player's is worth at the workshop level they have.
local function stat(player: Player, name: string): number
	return TurretRules.stat(name, player:GetAttribute("Guardian" .. name) or 0, "Guardian")
end

function Guardians.call(player: Player)
	if player:GetAttribute("AirWait") ~= 0 then
		return
	end
	player:SetAttribute("AirWait", nil)
	local side = 1
	for c in crafts do
		side = -c.side
	end
	local model, aim = Instance.new("Model"), Instance.new("ObjectValue")
	model.Name, aim.Name, aim.Parent = "Guardian", "Target", model
	local body = Instance.new("Part")
	body.Name, body.Size, body.Transparency, body.CFrame = "Body", Vector3.one * 2, 1, Rules.pose(0, side, Rules.facing(0, side))
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch, body.CastShadow, body.Parent = true, false, false, false, false, model
	model.PrimaryPart = body
	local born, health = Workspace:GetServerTimeNow(), stat(player, "Health")
	for name, value in { Born = born, Side = side, Owner = player.UserId, Missiles = Rules.MISSILES, Health = health, MaxHealth = health } :: { [string]: number } do
		model:SetAttribute(name, value)
	end
	model:AddTag("Guardian")
	crafts[{
		model = model, body = body, health = health, damage = stat(player, "Damage"), wait = stat(player, "Recall") * (ClassRules.of(player).calls or 1), down = nil, owner = player, side = side, t = 0, born = born, yaw = Rules.facing(0, side), aim = aim, prey = nil,
		ready = 0, gun = 1, missiles = Rules.MISSILES, rest = 0,
	}] = true
	model.Parent = folder
	Net.fireAll("UINotice", "Guardian inbound. Keep your head down.", "Guardian")
end

-- Those the enemy can shoot at.
function Guardians.overhead(): { Model }
	local list = {}
	for c in crafts do
		if not c.down and Rules.hover(c.t) > 0.5 then
			table.insert(list, c.model)
		end
	end
	return list
end

-- extra: seconds on top of its owner's wait.
local function again(c: Craft, extra: number)
	if c.owner.Parent == Players and c.owner:GetAttribute("Haul") ~= nil then
		c.owner:SetAttribute("AirWait", c.wait + extra)
	end
end

local way: string? = nil -- the last one came down
function Guardians.hit(model: Model, damage: number)
	for c in crafts do
		if c.model ~= model or c.down then
			continue
		end
		c.health = math.max(0, c.health - damage)
		model:SetAttribute("Health", c.health)
		if c.health > 0 then
			return
		end
		local from = c.body.Position
		local spot, fall = Dropships.landing(from, Rules.speed(c.t, c.side), from.Y)
		c.down, c.prey, c.aim.Value = { over = c.t + fall, spot = spot, hit = false }, nil, nil
		model:SetAttribute("Spot", spot)
		model:SetAttribute("Fall", fall)
		way = DropshipRules.way(from.Y - spot.Y, way)
		model:SetAttribute("Way", way)
		model:SetAttribute("Down", c.t) -- last: the clients wait for this one
		Net.fireAll("UINotice", "Guardian shot down.", "GuardianDown")
		again(c, Rules.LOST)
		return
	end
end

local function standing(c: Craft): CFrame
	return Rules.pose(c.t, c.side, c.yaw)
end

local function hunt(c: Craft)
	local held = c.prey
	local body = held and held:FindFirstChildOfClass("Humanoid")
	if held and held.Parent and body and body.Health > 0 and TurretService.clearShot(standing(c).Position, held) then
		return -- finishes what it started
	end
	local from = standing(c).Position
	local ours = {}
	for _, one in if Guardians.targets then Guardians.targets() else {} do
		table.insert(ours, one:GetPivot().Position)
	end
	local seen, list = {}, {}
	for _, robot in TurretService.robots() do
		local at = TurretService.chest(robot)
		local near = math.huge
		for _, us in ours do
			near = math.min(near, (us - at).Magnitude)
		end
		if (at - from).Magnitude <= Rules.RANGE and TurretService.clearShot(from, robot) then
			table.insert(seen, robot)
			table.insert(list, { away = (at - from).Magnitude, near = near })
		end
	end
	local i = Rules.pick(list)
	local new = if i then seen[i] else nil
	if new ~= c.prey then
		c.prey, c.aim.Value, c.ready = new, new, Rules.SWITCH
	end
end

local function launch(c: Craft)
	local from = standing(c) * Rules.RAILS[Rules.MISSILES - c.missiles + 1]
	local tank, armor = Tanks.course(from)
	local function coming(ship: Model?): number
		local n = 0
		for m in flying do
			n += if m.ship == ship then 1 else 0
		end
		return n
	end
	local place: ((ahead: number) -> Vector3)?, ship: Model? = nil, nil
	for _, c in Dropships.courses(from) do
		if not place and not Rules.spare(c.health, coming(c.id), SamRules.WORTH) and (c.at(0) - from).Magnitude <= Rules.FAR then
			place, ship = c.at, c.id
		end
	end
	if not place and tank and not Rules.spare(armor, coming(nil), TankRules.ROCKET) and (tank(0) - from).Magnitude <= Rules.FAR then
		place = tank
	end
	if not place then
		return
	end
	local meet, time = SamRules.meet(from, place)
	local at = meet - (meet - from).Unit * (if ship then 6 else 1)
	Net.fireAll("AirShot", c.model, Rules.MISSILES - c.missiles + 1, at, time)
	c.missiles -= 1
	c.rest = Rules.REST
	c.model:SetAttribute("Missiles", c.missiles)
	flying[{ at = at, left = time, by = c.owner, ship = ship }] = true
end

local function shoot(c: Craft, late: number)
	local prey = c.prey :: Model
	c.gun = -c.gun
	local muzzle = Rules.pose(c.t - late, c.side, c.yaw) * (Rules.GUN * Vector3.new(c.gun, 1, 1))
	local to = TurretService.chest(prey)
	Net.fireAll("TracerShot", c.model, muzzle, (to - muzzle).Unit * Rules.BOLT, 0)
	TurretService.strike(c.owner, prey, c.damage)
end

local function step(c: Craft, dt: number)
	c.t += dt
	local born = Workspace:GetServerTimeNow() - c.t
	if math.abs(born - c.born) > 0.05 then -- there was a pause
		c.born = born
		c.model:SetAttribute("Born", born)
	end
	local down = c.down
	if down and not down.hit and c.t >= down.over then
		down.hit = true
		RobotSpawner.blast(c.owner, down.spot, Rules.CRUSH, Rules.CRASH)
	end
	if c.t >= (if down then down.over + 2 else Rules.TOTAL) then -- the clients keep the pieces
		crafts[c] = nil
		c.model:Destroy()
		if not down then
			again(c, 0)
		end
	end
	if down or not crafts[c] then
		return
	end
	c.body.CFrame, c.body.AssemblyLinearVelocity = standing(c), Rules.speed(c.t, c.side) -- the velocity is what the enemy leads by
	local up = Rules.hover(c.t) > 0.95
	if up then
		hunt(c)
	elseif c.prey then
		c.prey, c.aim.Value = nil, nil
	end
	local prey = c.prey
	local want = Rules.facing(c.t, c.side, if prey then TurretService.chest(prey) else nil)
	c.yaw = Rules.turn(c.yaw, want, dt)
	c.ready -= dt
	while prey and c.ready <= 0 and math.abs(Rules.off(c.yaw, want)) <= Rules.AIMED do
		shoot(c, -c.ready)
		c.ready += Rules.EVERY
		local body = prey:FindFirstChildOfClass("Humanoid")
		if not body or body.Health <= 0 then
			c.ready = Rules.SWITCH
		end
	end
	c.ready = math.max(c.ready, 0)
	c.rest -= dt
	if up and c.missiles > 0 and c.rest <= 0 then
		launch(c)
	end
end

-- Mission seconds, for the waits.
function Guardians.tick(dt: number)
	for _, player in Players:GetPlayers() do
		local left = player:GetAttribute("AirWait")
		if typeof(left) == "number" and left > 0 then
			player:SetAttribute("AirWait", math.max(0, left - dt))
		end
	end
end

-- The mission is over.
function Guardians.clear()
	table.clear(crafts)
	table.clear(flying)
	folder:ClearAllChildren()
	for _, player in Players:GetPlayers() do
		Guardians.disarm(player)
	end
end

RunService.Heartbeat:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	for c in table.clone(crafts) do
		step(c, math.min(dt, 0.25))
	end
	for m in table.clone(flying) do
		m.left -= dt
		if m.left <= 0 then
			flying[m] = nil
			Dropships.blast(m.by, m.at, SamRules.WORTH, SamRules.SPLASH)
			Tanks.blast(m.by, m.at, SamRules.SPLASH)
		end
	end
end)

return Guardians
