--!strict
-- Turrets on the planet: the pod's fall, the watch, the bolts and the damage they take (spec v1 section 8, ship loop spec).
-- PhaseService decides who may call one and when. A turret is a Model in Workspace.Turrets, tagged "Turret", with an unseen
-- body; clients draw the rest (Outpost/Turret.client) from its attributes: Born (server time), Health, MaxHealth, Dead, and Target.
-- Player attribute TurretWait: 0 = you can call one, more = seconds until you can again, nil = not now (yours is standing).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local Timing = require(Shared.Rules:WaitForChild("Timing"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))

local DataService = require(script.Parent:WaitForChild("DataService"))

local TurretService = {}

local BOLT_SPEED = 550
local CRUSH = 5 -- studs: robots this close to the pod when it lands
local state = ReplicatedStorage:WaitForChild("GameState")
local folder = Instance.new("Folder")
folder.Name = "Turrets"
folder.Parent = Workspace

type Turret = { model: Model, body: BasePart, at: CFrame, owner: Player, warned: number, standing: boolean, damage: number }
local turrets: { [Model]: Turret } = {}

local function wait(t: Turret, seconds: number): (boolean, number)
	return Timing.activeWait(seconds, function()
		return turrets[t.model] ~= t
	end, function()
		return state:GetAttribute("Paused") == true
	end)
end

local function robots(): { Model }
	local list = {}
	local active = Workspace:FindFirstChild("ActiveRobots")
	for _, robot in if active then active:GetChildren() else {} do
		local humanoid = robot:FindFirstChildOfClass("Humanoid")
		if robot:IsA("Model") and robot.PrimaryPart and humanoid and humanoid.Health > 0 then
			table.insert(list, robot)
		end
	end
	return list
end

-- Where to aim: a robot's pivot is at its feet, and the ground hides those.
local function chest(robot: Model): Vector3
	local root = robot:FindFirstChild("HumanoidRootPart")
	return (if root and root:IsA("BasePart") then root.Position else robot:GetBoundingBox().Position) + Vector3.new(0, 0.6, 0)
end

local function strike(t: Turret, robot: Model, damage: number)
	local humanoid = robot:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid:SetAttribute("LastHitBy", t.owner.UserId) -- its kills are yours
	humanoid:SetAttribute("ByTurret", true)
	humanoid:TakeDamage(damage)
end

local function clearShot(from: Vector3, robot: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder, Workspace:FindFirstChild("ActiveRobots") :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return Workspace:Raycast(from, (chest(robot) - from) * 0.95, params) == nil
end

local function watch(t: Turret)
	if not wait(t, TurretRules.FALL) then
		return
	end
	t.standing, t.body.CanCollide = true, true
	for _, robot in robots() do
		if (robot:GetPivot().Position - t.at.Position).Magnitude < CRUSH then
			strike(t, robot, 1000)
		end
	end
	if not wait(t, TurretRules.RISE) then
		return
	end
	local aim = Instance.new("ObjectValue")
	aim.Name, aim.Parent = "Target", t.model
	local eye = t.at.Position + Vector3.new(0, TurretLook.MUZZLE.Y, 0)
	local yaw, age, shotIn, side = 0, 0, 0, 1
	while true do
		local alive, dt = wait(t, 0.1)
		if not alive then
			return
		end
		age += dt
		shotIn -= dt
		local held = aim.Value :: Model?
		local best, bestAway, bestBearing = nil :: Model?, math.huge, 0
		for _, robot in robots() do
			local bearing, away = TurretRules.bearing(t.at, robot:GetPivot().Position)
			local mine = robot == held
			if TurretRules.sees(bearing, away, yaw, mine) and (mine or away < bestAway) and clearShot(eye, robot) then
				best, bestAway, bestBearing = robot, away, bearing
				if mine then
					break -- finishes what it started
				end
			end
		end
		aim.Value = best
		yaw = TurretRules.turn(yaw, if best then bestBearing else TurretRules.sweep(age), dt)
		if best and shotIn <= 0 and math.abs(yaw - bestBearing) <= TurretRules.AIMED then
			shotIn = TurretRules.EVERY
			side = -side
			local to = chest(best)
			local muzzle = (t.at * CFrame.Angles(0, math.rad(yaw), 0)):PointToWorldSpace(TurretLook.MUZZLE * Vector3.new(side, 1, 1))
			Net.fireAll("TracerShot", t.model, muzzle, (to - muzzle).Unit * BOLT_SPEED, 0)
			strike(t, best, t.damage)
		end
	end
end

-- The owner may call one: on landing.
function TurretService.arm(player: Player)
	player:SetAttribute("TurretWait", 0)
end

-- Their run is over. What they built stays for a partner.
function TurretService.disarm(player: Player)
	player:SetAttribute("TurretWait", nil)
end

function TurretService.ready(player: Player): boolean
	return player:GetAttribute("TurretWait") == 0
end

-- dt: unpaused seconds.
function TurretService.tick(dt: number)
	for _, player in Players:GetPlayers() do
		local left = player:GetAttribute("TurretWait")
		if typeof(left) == "number" and left > 0 then
			player:SetAttribute("TurretWait", math.max(0, left - dt))
		end
	end
end

local function stat(player: Player, name: string): number
	local d = DataService.get(player)
	return TurretRules.stat(name, if d then d.Turrets.LaserGun[name] else 0)
end

-- Sends the pod. at: a spot TurretSpot has agreed to.
function TurretService.call(player: Player, at: CFrame)
	player:SetAttribute("TurretWait", nil)
	local model, body = Instance.new("Model"), Instance.new("Part")
	body.Name, body.Size, body.CFrame, body.Transparency = "Body", Vector3.new(4.2, 5.4, 4.2), at * CFrame.new(0, 2.7, 0), 1
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, false, false, false
	body.Parent = model
	model.Name, model.PrimaryPart = "Turret", body
	model:SetAttribute("Born", Workspace:GetServerTimeNow())
	model:SetAttribute("Health", stat(player, "Health"))
	model:SetAttribute("MaxHealth", stat(player, "Health"))
	model:AddTag("Turret")
	local t: Turret = { model = model, body = body, at = at, owner = player, warned = -math.huge, standing = false, damage = stat(player, "Damage") }
	turrets[model] = t
	model.Parent = folder
	task.spawn(watch, t)
end

-- What robots may attack.
function TurretService.standing(): { Model }
	local list = {}
	for model, t in turrets do
		if t.standing then
			table.insert(list, model)
		end
	end
	return list
end

function TurretService.hit(model: Model, damage: number)
	local t = turrets[model]
	if not t then
		return
	end
	local health = (model:GetAttribute("Health") :: number) - damage
	model:SetAttribute("Health", math.max(0, health))
	local here = t.owner.Parent == Players
	if health > 0 then
		if here and os.clock() - t.warned > 10 then
			t.warned = os.clock()
			Net.fireClient(t.owner, "UINotice", "Your turret is under attack.")
		end
		return
	end
	turrets[model] = nil
	model:RemoveTag("Turret")
	model:SetAttribute("Dead", true)
	t.body.CanCollide = false
	task.delay(4, model.Destroy, model) -- the wreck burns and sinks (Turret.client)
	if here and t.owner:GetAttribute("Haul") ~= nil then
		local recall = stat(t.owner, "Recall")
		t.owner:SetAttribute("TurretWait", recall)
		Net.fireClient(t.owner, "UINotice", `Turret lost. You can call another in {recall} seconds.`)
	end
end

-- The mission is over.
function TurretService.clear()
	table.clear(turrets)
	folder:ClearAllChildren()
	for _, player in Players:GetPlayers() do
		TurretService.disarm(player)
	end
end

return TurretService
