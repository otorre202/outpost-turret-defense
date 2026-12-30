--!strict
-- The troopers' bolts, and the dropship's: real ones with a flight time, so you can sidestep them or put something in between.
-- A shield dome stops them on the way in. They hit players by what they touch; a turret and our Guardian have no solid body for rays, so for those it is how near they pass.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrooperRules = require(Shared:WaitForChild("Rules"):WaitForChild("TrooperRules"))
local AirRules = require(Shared.Rules:WaitForChild("AirRules"))
local Shots = require(Shared:WaitForChild("Shots"))
local Domes = require(Shared:WaitForChild("Domes"))

local TurretService = require(script.Parent:WaitForChild("TurretService"))

local EnemyFire = {}

export type Hit = (prey: Model, damage: number, from: Vector3) -> ()
type Bolt = { from: Vector3, at: Vector3, velocity: Vector3, left: number, prey: Model, damage: number, hit: Hit, by: Model }

local TURRET_SIZE = 2.4 -- studs
local bolts: { [Bolt]: true } = {}
local paused = false
-- Where something on its way meets a dropship in the air, which has no parts here; not `by` itself. Dropships fills it in.
EnemyFire.hull = nil :: ((from: Vector3, to: Vector3, by: Model?) -> Vector3?)?

local params = Shots.params()
params.IgnoreWater = true

-- Where to aim at something they hunt.
function EnemyFire.middle(prey: Model): Vector3
	local part = prey.PrimaryPart
	return if part then part.Position else prey:GetPivot().Position
end

-- Nothing solid between here and there. Players and other troopers don't count. by: the ship that looks.
function EnemyFire.clear(from: Vector3, to: Vector3, by: Model?): boolean
	if EnemyFire.hull and EnemyFire.hull(from, to, by) then
		return false
	end
	local ignore: { Instance } = params.FilterDescendantsInstances
	for _, p in Players:GetPlayers() do
		if p.Character then
			ignore = table.clone(ignore)
			table.insert(ignore, p.Character)
		end
	end
	local see = Shots.params(ignore)
	see.IgnoreWater = true
	return Workspace:Raycast(from, (to - from) * 0.95, see) == nil
end

-- reach: studs it flies, if not a trooper's.
function EnemyFire.shoot(shooter: Model, from: Vector3, dir: Vector3, prey: Model, damage: number, hit: Hit, reach: number?)
	local velocity = dir.Unit * TrooperRules.BOLT
	Net.fireAll("TracerShot", shooter, from, velocity, 0)
	bolts[{ from = from, at = from, velocity = velocity, left = (reach or TrooperRules.RANGE * 1.6) / TrooperRules.BOLT, prey = prey, damage = damage, hit = hit, by = shooter }] = true
end

local function step(b: Bolt, dt: number): boolean -- true: it is over
	local to = b.at + b.velocity * dt
	local touched = Workspace:Raycast(b.at, to - b.at, params)
	local stop = if touched then touched.Position else to
	local hull = if EnemyFire.hull then EnemyFire.hull(b.at, stop, b.by) else nil
	if hull then
		touched, stop = nil, hull
	end
	local _, dome = Domes.stop(b.at, stop)
	if dome then
		TurretService.hit(dome, b.damage)
		return true
	end
	local size = if b.prey:HasTag("Turret") then TURRET_SIZE elseif b.prey:HasTag("Guardian") then AirRules.SIZE else nil
	if size and TrooperRules.passes(b.at, stop, EnemyFire.middle(b.prey), size) then
		b.hit(b.prey, b.damage, b.from)
		return true
	end
	if touched then
		for _, p in Players:GetPlayers() do
			if p.Character and touched.Instance:IsDescendantOf(p.Character) then
				b.hit(p.Character, b.damage, b.from)
				break
			end
		end
		return true
	end
	b.at = to
	b.left -= dt
	return hull ~= nil or b.left <= 0
end

function EnemyFire.setPaused(value: boolean)
	paused = value
end

function EnemyFire.reset()
	table.clear(bolts)
	paused = false
end

function EnemyFire.init(robots: Instance)
	params.FilterDescendantsInstances = { robots }
	RunService.Heartbeat:Connect(function(dt)
		if paused then
			return
		end
		for b in table.clone(bolts) do
			if bolts[b] and step(b, dt) then
				bolts[b] = nil
			end
		end
	end)
end

return EnemyFire
