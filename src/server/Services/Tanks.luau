--!strict
-- The enemy's hover tanks: they come down a lane's road, stop to charge and fire at turrets and players, and push on to the edge of
-- the landing zone. Clients draw them (Outpost/Tank.client) from a model in Workspace.EnemyArmor: two unseen boxes to shoot at (Body is
-- the hull), Health (its share left), Charge (server time its next salvo leaves, nil otherwise), Spot (where, once the line holds still),
-- Target (ObjectValue), Stunned, Fate (how it goes) and Dead.
-- Rockets do the same wherever they hit; bolts and mortar shells scratch it (TankRules).
-- The crawler is armor too: what is asked here about being hit goes on to it (Crawler).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Domes = require(Shared:WaitForChild("Domes"))
local Shots = require(Shared:WaitForChild("Shots"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Roads = require(Shared.Config:WaitForChild("TankRoads"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("TankRules"))

local Crawler = require(script.Parent:WaitForChild("Crawler"))

local Tanks = {}
Tanks.onLost = nil :: ((by: Player, at: Vector3, target: Model) -> ())? -- PhaseService pays for it, and hurts who stood by

export type Hooks = { targets: () -> { Model }, hit: (prey: Model, damage: number, from: Vector3) -> () }

local TICK = 1 / 20 -- seconds between two places it tells the clients
local WRECKED = 3 -- seconds its model stays: the clients keep the pieces
local state = ReplicatedStorage:WaitForChild("GameState")

type Tank = {
	model: Model, body: BasePart, top: BasePart, road: number, points: { Vector3 }, far: number, s: number, speed: number, goal: number, at: CFrame,
	yaw: number, tilt: number, prey: Model?, aim: Vector3, charge: number?, frozen: boolean, rest: number, look: number, stun: number, health: number, most: number, aimed: ObjectValue,
}
type Shell = { from: Vector3, at: Vector3, left: number, dome: Model? }

local tanks: { [Tank]: true } = {}
local shells: { [Shell]: true } = {}
local hooks: Hooks
local folder: Folder

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances, ground.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, true

local function floorAt(at: Vector3): number
	local hit = Workspace:Raycast(Vector3.new(at.X, 60, at.Z), Vector3.new(0, -120, 0), ground)
	return if hit then hit.Position.Y else 0
end

-- Over the ground at this place on its road, tilted with it.
local function stand(t: Tank): CFrame
	local at, way = Rules.along(t.points, t.s)
	local side = way:Cross(Vector3.yAxis)
	local front, back = floorAt(at + way * 7), floorAt(at - way * 7)
	local right, left = floorAt(at + side * 4.5), floorAt(at - side * 4.5)
	local ahead = (way * 14 + Vector3.new(0, front - back, 0)).Unit
	local across = (side * 9 + Vector3.new(0, right - left, 0)).Unit
	local place = Vector3.new(at.X, (front + back + right + left) / 4 + Rules.HOVER, at.Z)
	return CFrame.fromMatrix(place, across, across:Cross(ahead).Unit, -ahead):Orthonormalize()
end

local function middle(prey: Model): Vector3
	local part = prey.PrimaryPart
	return if part then part.Position else prey:GetPivot().Position
end

-- Nothing solid in between. People, troopers, turrets and other tanks don't count.
local function sight(): RaycastParams
	local params = Shots.params()
	params.IgnoreWater = true
	local ignore: { Instance } = { folder }
	for _, name in { "ActiveRobots", "Turrets" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(ignore, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

local function choose(t: Tank)
	local eye, params = t.at * Vector3.new(0, 6, 0), sight()
	local seen, list = {}, {}
	for _, prey in hooks.targets() do
		local to = middle(prey)
		local away = (to - eye).Magnitude
		if away <= Rules.RANGE and not Workspace:Raycast(eye, (to - eye) * 0.97, params) then
			table.insert(seen, prey)
			table.insert(list, { away = away, turret = prey:HasTag("Turret") })
		end
	end
	local i = Rules.pick(list)
	t.prey = if i then seen[i] else nil
	t.aimed.Value = t.prey
end

local function setHealth(t: Tank, health: number)
	t.health = health
	t.model:SetAttribute("Health", math.max(0, health) / t.most)
end

local function lose(t: Tank, by: Player, damage: number)
	tanks[t] = nil
	t.body.CanQuery, t.top.CanQuery = false, false
	t.model:SetAttribute("Charge", nil)
	t.model:SetAttribute("Fate", Rules.fate(damage, t.speed))
	t.model:SetAttribute("Dead", true) -- last: the clients wait for this one
	task.delay(WRECKED, t.model.Destroy, t.model)
	if Tanks.onLost then
		Tanks.onLost(by, t.at.Position, t.model)
	end
end

-- least: what it leaves the tank at worst (a mortar never finishes one).
local function harm(t: Tank, by: Player, damage: number, least: number)
	local before = t.health
	setHealth(t, math.max(math.min(least, before), before - damage))
	if by.Parent == Players then
		Net.fireClient(by, "HitConfirmed", t.model)
		Net.fireClient(by, "EnemyDamaged", "Hover tank", math.max(0, t.health), t.most, before - t.health)
	end
	if t.health <= 0 then
		lose(t, by, damage)
	end
end

-- A bolt met this part. true: it was a tank's.
function Tanks.struck(by: Player, part: Instance, damage: number): boolean
	if Crawler.struck(by, part, damage) then
		return true
	end
	for t in tanks do
		if part == t.body or part == t.top then
			harm(t, by, damage * Rules.ARMS, 0)
			return true
		end
	end
	return false
end

-- A rocket burst here.
-- damage: a rocket's when not given.
function Tanks.blast(by: Player, at: Vector3, radius: number, damage: number?)
	Crawler.blast(by, at, radius, damage or Rules.ROCKET)
	for t in table.clone(tanks) do
		local share = Arsenal.burst(damage or Rules.ROCKET, Rules.away(t.at, at), radius)
		if share > 0 then
			harm(t, by, share, 0)
		end
	end
end

-- An EMP went off here: they stand still, and what they were charging is lost.
function Tanks.stun(at: Vector3, radius: number, seconds: number)
	Crawler.stun(at, radius, seconds)
	for t in tanks do
		if Rules.away(t.at, at) <= radius then
			t.stun, t.charge, t.frozen = math.max(t.stun, seconds), nil, false
			t.model:SetAttribute("Charge", nil)
			t.model:SetAttribute("Spot", nil)
			t.model:SetAttribute("Stunned", true)
		end
	end
end

-- A mortar round landed here: damage in its middle, and how far it reaches.
function Tanks.shelled(by: Player, at: Vector3, damage: number, radius: number)
	Crawler.blast(by, at, radius, damage, 1)
	for t in table.clone(tanks) do
		local away = Rules.away(t.at, at)
		if away <= radius then
			harm(t, by, damage * (if away < 2 then Rules.SHELLED else Rules.SPLASHED), 1)
		end
	end
end

-- For a Guardian's missiles: where the middle of the nearest one will be, this many seconds from now, and its health.
function Tanks.course(from: Vector3): (((ahead: number) -> Vector3)?, number)
	local best: Tank?, least = nil, math.huge
	for t in tanks do
		local away = (t.at.Position - from).Magnitude
		if away < least then
			best, least = t, away
		end
	end
	local t = best
	local walks, left, on = Crawler.course()
	if walks and (on - from).Magnitude < least then
		return walks, left
	elseif not t then
		return nil, 0
	end
	return function(ahead)
		local on = Rules.along(t.points, math.clamp(t.s + t.speed * ahead, 0, t.far))
		return Vector3.new(on.X, t.at.Y + 3, on.Z)
	end, t.health
end

-- A road nobody is on, for the crawler.
function Tanks.road(): (string, { Vector3 })
	for _ = 1, 20 do
		local i, free = math.random(#Roads), true
		for t in tanks do
			free = free and t.road ~= i
		end
		if free then
			return Roads[i].lane, Roads[i].points
		end
	end
	return Roads[1].lane, Roads[1].points
end

function Tanks.count(): number
	local n = 0
	for _ in tanks do
		n += 1
	end
	return n
end

-- Sends one down a road no other tank is on. Returns its lane. only: down this one, which isn't on the map's list.
function Tanks.call(threat: number, coop: number, only: { Vector3 }?): (string?, Model?)
	local free = {}
	for i in Roads do
		table.insert(free, i)
	end
	for t in tanks do
		local taken = table.find(free, t.road)
		if taken then
			table.remove(free, taken)
		end
	end
	if #free == 0 then
		return nil, nil
	end
	local i = free[math.random(#free)]
	local model, health = Instance.new("Model"), Rules.health(threat, coop)
	model.Name, model.ModelStreamingMode = "Tank", Enum.ModelStreamingMode.Persistent
	local function box(name: string, size: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency, p.CastShadow, p.Anchored = name, size, 1, false, true
		p.CanCollide, p.CanTouch, p.CanQuery, p.Parent = false, false, true, model -- each client makes it solid for its own player
		return p
	end
	local body, top = box("Body", Rules.HULL.size), box("Top", Rules.TOP.size)
	model.PrimaryPart = body
	local aimed = Instance.new("ObjectValue")
	aimed.Name, aimed.Parent = "Target", model
	model:SetAttribute("Health", 1)
	local points = only or Roads[i].points
	local far = Rules.length(points)
	local t: Tank = {
		model = model, body = body, top = top, road = if only then 0 else i, points = points, far = far, s = 0, speed = 0, goal = far, at = CFrame.identity,
		yaw = 0, tilt = 0, prey = nil, aim = Vector3.zero, charge = nil, frozen = false, rest = 0, look = 0, stun = 0, health = health, most = health, aimed = aimed,
	}
	t.at = stand(t)
	body.CFrame, top.CFrame = t.at * CFrame.new(Rules.HULL.at), t.at * CFrame.new(Rules.TOP.at)
	model.Parent = folder
	tanks[t] = true
	return Roads[i].lane, model
end

-- ===== driving and shooting
-- own: it doesn't come out of a tank's gun, so the clients have to be told where it starts.
local function launch(model: Model, side: number, from: Vector3, to: Vector3, own: boolean?)
	local hit = Workspace:Raycast(from, (to - from) * 1.02, sight())
	local at = if hit then hit.Position else to
	local stop, dome = Domes.stop(from, at)
	at = stop or at
	local time = (at - from).Magnitude / Rules.SHELL
	Net.fireAll("TankShot", model, side, at, time, if own then from else nil)
	shells[{ from = from, at = at, left = time, dome = dome }] = true
end

local function fire(t: Tank)
	for _, side in { -1, 1 } do
		task.delay(if side == 1 then Rules.PAIR else 0, function()
			if not tanks[t] then
				return
			end
			local from = Rules.muzzle(t.at, t.yaw, t.tilt, side)
			local to = t.aim + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 3
			launch(t.model, side, from, to)
		end)
	end
end

local function burst(s: Shell)
	if s.dome then
		if s.dome.Parent then
			hooks.hit(s.dome, Rules.DAMAGE * Rules.TO_TURRETS, s.from)
		end
		return
	end
	for _, prey in hooks.targets() do
		local turret = prey:HasTag("Turret")
		local away = (middle(prey) - s.at).Magnitude - (if turret then 2.5 else 1)
		local damage = Rules.damage(math.max(away, 0)) * (if turret then Rules.TO_TURRETS else 1)
		if damage > 0 then
			hooks.hit(prey, damage, s.from)
		end
	end
end

-- Somebody right in front of it, the way it is going: it waits.
local function blocked(t: Tank): boolean
	local ahead = if t.goal >= t.s then -1 else 1
	for _, prey in hooks.targets() do
		local p = t.at:PointToObjectSpace(middle(prey))
		if math.abs(p.X) < 7.5 and p.Z * ahead > 0 and math.abs(p.Z) < 17 then
			return true
		end
	end
	return false
end

local function step(t: Tank, dt: number)
	if t.stun > 0 then
		t.stun -= dt
		t.speed = 0
		if t.stun <= 0 then
			t.model:SetAttribute("Stunned", nil)
		end
		return
	end
	t.look -= dt
	t.rest -= dt
	if t.look <= 0 and not t.charge then
		t.look = 0.4
		choose(t)
	end
	local prey = t.prey
	if prey and (not prey.Parent or prey:GetAttribute("Dead")) then
		prey, t.prey, t.aimed.Value = nil, nil, nil
	end
	if prey and not t.frozen then
		t.aim = middle(prey)
	end
	local yaw, tilt = 0, 0
	if prey or t.frozen then
		yaw, tilt = Rules.aim(t.at, t.aim)
	end
	local on = math.abs((yaw - t.yaw + 180) % 360 - 180) < Rules.AIMED
	if not t.frozen then
		t.yaw = Rules.turn(t.yaw, yaw, dt)
	end
	t.tilt += (tilt - t.tilt) * math.min(1, dt * 5)

	if t.charge then
		t.charge -= dt
		if not prey and not t.frozen then -- lost it: no shot
			t.charge = nil
			t.model:SetAttribute("Charge", nil)
		elseif t.charge <= Rules.FROZEN and not t.frozen then
			t.frozen = true
			t.model:SetAttribute("Spot", t.aim)
		elseif t.charge <= 0 then
			t.charge, t.frozen, t.rest = nil, false, Rules.EVERY
			t.model:SetAttribute("Charge", nil)
			t.model:SetAttribute("Spot", nil)
			fire(t)
		end
	elseif prey and t.rest <= 0 and on and math.abs(t.speed) < 1 then
		t.charge = Rules.CHARGE
		t.model:SetAttribute("Charge", Workspace:GetServerTimeNow() + Rules.CHARGE)
	end

	local halt = t.charge ~= nil or (prey ~= nil and t.rest <= 0) or blocked(t)
	if math.abs(t.goal - t.s) < 1 then -- at the end of its road: back a bit, and again
		t.goal = if t.goal == t.far then t.far - Rules.BACK else t.far
	end
	local left = t.goal - t.s
	local want = if halt then 0 else math.sign(left) * math.min(Rules.SPEED, math.sqrt(2 * Rules.PUSH * math.abs(left)) + 0.5)
	t.speed = Rules.drive(t.speed, want, dt)
	t.s = math.clamp(t.s + t.speed * dt, 0, t.far)
	t.at = stand(t)
	Workspace:BulkMoveTo({ t.body, t.top }, { t.at * CFrame.new(Rules.HULL.at), t.at * CFrame.new(Rules.TOP.at) }, Enum.BulkMoveMode.FireCFrameChanged)
end

function Tanks.init(given: Hooks)
	hooks = given
	folder = Instance.new("Folder")
	folder.Name, folder.Parent = "EnemyArmor", Workspace
	Crawler.init({
		folder = folder, targets = given.targets, hit = given.hit, middle = middle, floor = floorAt, sight = sight,
		launch = function(model, from, to)
			launch(model, 1, from, to, true)
		end,
	})
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		if state:GetAttribute("Paused") then
			return
		end
		for s in table.clone(shells) do
			s.left -= dt
			if s.left <= 0 then
				shells[s] = nil
				burst(s)
			end
		end
		since += dt
		if since >= TICK then
			for t in table.clone(tanks) do
				step(t, math.min(since, 0.25))
			end
			Crawler.step(math.min(since, 0.25))
			since = 0
		end
	end)
end

function Tanks.clear()
	table.clear(tanks)
	table.clear(shells)
	Crawler.clear()
	folder:ClearAllChildren()
end

return Tanks
