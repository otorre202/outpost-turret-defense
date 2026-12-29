--!strict
-- The enemy's dropships: the only way their troopers get here (owner, 2026-12-24). One at a time for each landing field (parts tagged
-- LandingField), it drops its squad and leaves.
-- Clients draw it (Outpost/Dropship.client) from a model in Workspace.EnemyAir: Field (where, and which way home is), From and Mirror (which way it comes: DropshipRules.Flight), Born (server time it was called; moves on
-- with every pause), Health (its share left), Circles (it goes round the beachhead before it leaves). A roof gun about to fire: Gun
-- (which), Aim (where), Fires (when, seconds into its visit). Shot down: Spot (where it will hit), Fall (seconds until it does), Down (when, seconds
-- into its visit). Here it is only a box to shoot at, a floor, and two ramps the troopers walk off.
-- Only what bursts hurts it (Dropships.blast): the RL-04 and the SAM site. Whoever is still aboard goes down with it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("DropshipRules"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local EnemyFire = require(script.Parent:WaitForChild("EnemyFire"))

local Dropships = {}
Dropships.onLost = nil :: ((by: Player, target: Model) -> ())? -- PhaseService pays for it
Dropships.hooks = nil :: { targets: () -> { Model }, air: () -> { Model }, hit: EnemyFire.Hit }? -- PhaseService: whom its guns hunt

local DRIFT = 110 -- studs it can still cover on the way down
local CLEAR = 34 -- never this close to a player
local FEET = Vector3.new(0, 2.5, 0) -- from somebody's middle to the ground: the row of bolts runs along it
local SOON = 0.25 -- seconds: a little over PhaseService's step, so no bolt waits for the next one

type Ship = {
	model: Model, field: BasePart, at: CFrame, t: number, ticked: number, born: number, squad: number, off: number, floor: { BasePart },
	flight: Rules.Flight, gun: number, next: number, burst: { prey: Model, spot: Vector3, fires: number, shot: number }?, -- next: when it looks for somebody again
	health: number, most: number, down: { by: Player, spot: Vector3, over: number, hit: boolean }?, -- over: when it hits the ground
}
export type Step = (from: Vector3, to: Vector3) -> () -- a trooper leaves: from the bay, down the ramp to here

local ships: { Ship } = {}
local lastField: BasePart? = nil
local air: Folder

local function floor(at: CFrame, size: Vector3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = "Floor", size, at, 1
	p.Anchored, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false
	p.Parent = parent
	return p
end

-- Seconds into its visit, right now: a tick is a fifth of a second, and it can do 20 studs in that.
local function clock(s: Ship): number
	return s.t + math.clamp(Workspace:GetServerTimeNow() - s.ticked, 0, 0.3)
end

local function clearFloor(s: Ship)
	for _, p in s.floor do
		p:Destroy()
	end
	table.clear(s.floor)
end

local function gone(s: Ship)
	s.model:Destroy()
	table.remove(ships, table.find(ships, s))
end

-- Troopers still up there, on their way down.
function Dropships.aboard(): number
	local n = 0
	for _, s in ships do
		n += if s.down then 0 else s.squad - s.off
	end
	return n
end

-- Sends one with this many aboard. circles: it stays a while and fires. Returns the lane it is bound for, or nil if every field is taken.
-- At first they only land in front of you; from threat 2 on also at your side and your back (fields with the attribute Flank).
-- only: to this place, which isn't one of the map's. age: seconds of its visit it already has behind it.
function Dropships.call(squad: number, threat: number, circles: boolean, only: BasePart?, age: number?): (string?, Model?)
	local fields = {}
	for _, f in if only then { only :: Instance } else CollectionService:GetTagged("LandingField") do
		if threat > 1 or not f:GetAttribute("Flank") then
			table.insert(fields, f)
		end
	end
	for _, s in ships do
		local taken = if s.t < Rules.LEAVES + 2 then table.find(fields, s.field) else nil
		if taken then
			table.remove(fields, taken)
		end
	end
	if #fields == 0 then
		return nil, nil
	end
	local again = if #fields > 1 and lastField then table.find(fields, lastField) else nil -- never the same lane twice running
	if again then
		table.remove(fields, again)
	end
	if threat == 1 then -- while there are few of them, near you: no waiting for them to walk over
		local function away(f: Instance): number
			local least = math.huge
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character.PrimaryPart
				least = if root then math.min(least, ((f :: BasePart).Position - root.Position).Magnitude) else least
			end
			return least
		end
		table.sort(fields, function(a, b)
			return away(a) < away(b)
		end)
		fields = { fields[1] }
	end
	local field = fields[math.random(#fields)] :: BasePart
	lastField = field
	if not air then
		air = Instance.new("Folder")
		air.Name, air.Parent = "EnemyAir", Workspace
	end
	local from, mirror = Rules.WAYS[math.random(#Rules.WAYS)], math.random() < 0.5
	local model, health = Instance.new("Model"), Rules.health(threat)
	local now, t = Workspace:GetServerTimeNow(), age or 0
	model.Name = "Dropship"
	model:SetAttribute("Field", field.CFrame)
	model:SetAttribute("From", from)
	model:SetAttribute("Mirror", mirror)
	model:SetAttribute("Born", now - t)
	model:SetAttribute("Circles", circles)
	model:SetAttribute("Health", 1)
	model.Parent = air
	table.insert(ships, {
		model = model, field = field, at = field.CFrame, t = t, ticked = now, born = now - t, squad = squad, off = 0, floor = {},
		flight = Rules.flight(field.CFrame, from, mirror, circles), gun = 1, next = Rules.circling(), burst = nil, health = health, most = health, down = nil,
	})
	return field:GetAttribute("Lane"), model
end

-- ===== shooting at it
-- Where something on its way from -> to meets the first hull.
function Dropships.struck(from: Vector3, to: Vector3): Vector3?
	local first: number? = nil
	for _, s in ships do
		local share = if s.down then nil else Rules.struck(s.at * Rules.at(clock(s), s.flight), from, to)
		if share and (first == nil or share < first) then
			first = share
		end
	end
	return if first then from:Lerp(to, first) else nil
end

-- For what shoots at them: where the middle of each hull will be, this many seconds from now, the RL-04 rounds it can still take, and
-- which one it is. The nearest to `from` first.
export type Course = { at: (ahead: number) -> Vector3, health: number, id: Model }
function Dropships.courses(from: Vector3): { Course }
	local list: { Course } = {}
	for _, s in ships do
		if not s.down then
			table.insert(list, { health = s.health, id = s.model, at = function(ahead)
				return s.at * Rules.at(clock(s) + ahead, s.flight) * Rules.HULL_AT
			end })
		end
	end
	table.sort(list, function(a, b)
		return (a.at(0) - from).Magnitude < (b.at(0) - from).Magnitude
	end)
	return list
end

-- Where something shot down comes to the ground, and how long that takes: on along its way, but not on top of anybody.
function Dropships.landing(from: Vector3, speed: Vector3, high: number): (Vector3, number)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, false
	local function land(at: Vector3): Vector3
		local hit = Workspace:Raycast(Vector3.new(at.X, 300, at.Z), Vector3.new(0, -400, 0), params)
		return Vector3.new(at.X, if hit then hit.Position.Y else 0, at.Z)
	end
	local drift = speed * Vector3.new(1, 0, 1) * Rules.fall(high) * 0.7
	local at = from + (if drift.Magnitude > DRIFT then drift.Unit * DRIFT else drift)
	if high > 6 then -- on the ground it goes up where it stands
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local off = if char then (at - char:GetPivot().Position) * Vector3.new(1, 0, 1) else Vector3.zero
			if char and off.Magnitude < CLEAR then
				at += (if off.Magnitude > 1 then off.Unit else Vector3.xAxis) * (CLEAR - off.Magnitude)
			end
		end
	end
	local spot = land(at)
	return spot, Rules.fall(from.Y - spot.Y)
end

local function shake(s: Ship, by: Player, at: Vector3, rounds: number, radius: number)
	if s.down then
		return
	end
	local t = clock(s)
	local share = Arsenal.burst(rounds, Rules.away(s.at * Rules.at(t, s.flight), at), radius)
	if share <= 0 then
		return
	end
	s.health = math.max(0, s.health - share)
	s.model:SetAttribute("Health", s.health / s.most)
	if by.Parent == Players then -- a SAM site outlives whoever called it
		Net.fireClient(by, "HitConfirmed", s.model)
		Net.fireClient(by, "EnemyDamaged", "Dropship", s.health, s.most, share)
	end
	if s.health > 0 then
		return
	end
	local from = s.at * Rules.at(t, s.flight).Position
	local spot, fall = Dropships.landing(from, s.at:VectorToWorldSpace(Rules.speed(t, s.flight)), from.Y - s.at.Y)
	s.down = { by = by, spot = spot, over = t + fall, hit = false }
	clearFloor(s)
	s.model:SetAttribute("Spot", spot)
	s.model:SetAttribute("Fall", fall)
	s.model:SetAttribute("Down", t) -- last: the clients wait for this one
	if Dropships.onLost then
		Dropships.onLost(by, s.model)
	end
end
-- Something burst at `at`: every ship near it takes its share. rounds: how many of the RL-04's it is worth.
function Dropships.blast(by: Player, at: Vector3, rounds: number, radius: number)
	for _, s in table.clone(ships) do
		shake(s, by, at, rounds, radius)
	end
end

-- ===== its roof guns
-- Somebody gun i can turn to and see: anyone of them, so it isn't always the same.
local function prey(s: Ship, i: number): Model?
	local hooks, found = Dropships.hooks, {}
	local at = s.at * Rules.at(s.t + Rules.WARN, s.flight) -- it has moved on by the time it fires
	local list = if hooks then hooks.targets() else {}
	for _, craft in if hooks then hooks.air() else {} do
		table.insert(list, craft)
	end
	for _, one in list do
		local spot = EnemyFire.middle(one)
		local yaw, tilt, can = Rules.aim(at, i, spot)
		if can and EnemyFire.clear(Rules.muzzle(at, i, yaw, tilt), spot) then
			table.insert(found, one)
		end
	end
	return if #found > 0 then found[math.random(#found)] else nil
end

local function shoot(s: Ship, one: Model, spot: Vector3, i: number, k: number, t: number)
	local hooks = Dropships.hooks
	if not table.find(ships, s) or s.down or not hooks then
		return
	end
	local at = s.at * Rules.at(t, s.flight)
	local to = Rules.row(at.Position, spot, k) + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.6
	local yaw, tilt = Rules.aim(at, i, to)
	local muzzle = Rules.muzzle(at, i, yaw, tilt)
	EnemyFire.shoot(s.model, muzzle, to - muzzle, one, Rules.DAMAGE, hooks.hit, Rules.REACH)
end

local function guns(s: Ship)
	local _, over = Rules.circling()
	local burst = s.burst
	if not burst and s.t >= s.next and s.t < over - Rules.WARN then
		s.gun = 3 - s.gun
		local one = prey(s, s.gun)
		s.next = s.t + (if one then Rules.REST else 0.4)
		if one then
			local spot, fires = EnemyFire.middle(one) - FEET, s.t + Rules.WARN
			if one:HasTag("Guardian") then -- the row crosses where it will be
				spot += FEET + (one.PrimaryPart :: BasePart).AssemblyLinearVelocity * (Rules.WARN + Rules.BURST * Rules.BEAT / 2 + 0.5)
			end
			burst = { prey = one, spot = spot, fires = fires, shot = 0 }
			s.burst = burst
			s.model:SetAttribute("Gun", s.gun)
			s.model:SetAttribute("Aim", spot)
			s.model:SetAttribute("Fires", fires) -- last: the clients wait for this one
		end
	end
	while burst do
		local due = burst.fires + burst.shot * Rules.BEAT
		if due > s.t + SOON then
			break
		end
		burst.shot += 1
		task.delay(math.max(0, due - s.t), shoot, s, burst.prey, burst.spot, s.gun, burst.shot, due)
		if burst.shot == Rules.BURST then
			s.burst, burst = nil, nil
		end
	end
end

local function fly(s: Ship, dt: number, step: Step)
	s.t += dt
	s.ticked = Workspace:GetServerTimeNow()
	if math.abs(s.ticked - s.t - s.born) > 0.05 then -- there was a pause
		s.born = s.ticked - s.t
		s.model:SetAttribute("Born", s.born)
	end
	local down = s.down
	if down then
		if not down.hit and s.t >= down.over then
			down.hit = true
			RobotSpawner.blast(down.by, down.spot, Rules.CRUSH, Rules.CRASH)
		elseif s.t >= down.over + 2 then -- the clients keep the pieces
			gone(s)
		end
		return
	end
	local keel = s.at * Rules.at(Rules.LANDED)
	if #s.floor == 0 and s.t >= Rules.LANDED and s.t < Rules.LEAVES then
		table.insert(s.floor, floor(keel * CFrame.new(0, Rules.FLOOR - 0.5, 0), Vector3.new(18, 1, 9), s.model))
		for _, side in { 1, -1 } do
			local hinge = keel * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0) * CFrame.new(Rules.HINGE) * CFrame.Angles(0, 0, -math.rad(Rules.OPEN))
			table.insert(s.floor, floor(hinge * CFrame.new(3, -0.5, 0), Vector3.new(7, 1, 9), s.model))
		end
	end
	while s.off < s.squad do
		local at, side = Rules.leaves(s.off + 1)
		if s.t < at then
			break
		end
		s.off += 1
		local aside = (math.random() - 0.5) * 5
		step(keel * Vector3.new(side * 4, Rules.FLOOR, aside), keel * Vector3.new(side * 19, -Rules.HOVER, aside * 1.6))
	end
	if s.t >= Rules.LEAVES then
		clearFloor(s)
	end
	if s.flight.tour then
		guns(s)
	end
	if s.t >= Rules.total(s.flight) then
		gone(s)
	end
end

-- dt: unpaused seconds.
function Dropships.tick(dt: number, step: Step)
	for _, s in table.clone(ships) do
		fly(s, dt, step)
	end
end

function Dropships.clear()
	for _, s in table.clone(ships) do
		gone(s)
	end
end

return Dropships
