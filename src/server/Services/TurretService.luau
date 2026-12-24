--!strict
-- Turrets on the planet: the pod's fall, the watch, the bolts and the damage they take (spec v1 section 8, ship loop spec).
-- PhaseService decides who may call one and when. A turret is a Model in Workspace.Turrets, tagged "Turret", with an unseen
-- body; clients draw the rest (Outpost/Turret.client) from its attributes: Born (server time), Health, MaxHealth, Dead, and Target.
-- Attributes too: Kind (TurretRules.KINDS), and on a mortar AimAt (where its tube points) and ReadyAt (server time).
-- On a shield generator, Dome while its dome is up (Domes, EnemyFire).
-- On a SAM site, Rounds: the missiles in its tubes. Owner: the UserId of who called it (TurretSlots).
-- Player attributes TurretWait, MortarWait, ShieldWait and SamWait: 0 = you can call one, more = seconds until you can again, nil = not now (yours is standing, or it was the only one).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local MortarRules = require(Shared.Rules:WaitForChild("MortarRules"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local ShieldRules = require(Shared.Rules:WaitForChild("ShieldRules"))
local Timing = require(Shared.Rules:WaitForChild("Timing"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local Domes = require(Shared:WaitForChild("Domes"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))

local TurretService = {}
-- What a SAM site shoots at: Dropships. PhaseService hands it over, because Dropships needs RobotSpawner, and that needs this.
TurretService.air = nil :: { course: () -> (((number) -> Vector3)?, number), blast: (Player, Vector3, number, number) -> () }?

local BOLT_SPEED = 550
local CRUSH = 5 -- studs: robots this close to the pod when it lands
local state = ReplicatedStorage:WaitForChild("GameState")
local folder = Instance.new("Folder")
folder.Name = "Turrets"
folder.Parent = Workspace

type Turret = { kind: string, model: Model, body: BasePart, at: CFrame, owner: Player, warned: number, standing: boolean, damage: number }
local turrets: { [Model]: Turret } = {}
local round = 0 -- bumped when a mission is over: shells still in the air then hit nothing

local function wait(t: Turret, seconds: number): (boolean, number)
	return Timing.activeWait(seconds, function()
		return turrets[t.model] ~= t
	end, function()
		return state:GetAttribute("Paused") == true
	end)
end

function TurretService.robots(): { Model }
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

-- These four are the Guardians' too. Where to aim: a robot's pivot is at its feet, and the ground hides those.
function TurretService.chest(robot: Model): Vector3
	local root = robot:FindFirstChild("HumanoidRootPart")
	return (if root and root:IsA("BasePart") then root.Position else robot:GetBoundingBox().Position) + Vector3.new(0, 0.6, 0)
end

function TurretService.strike(by: Player, robot: Model, damage: number)
	local humanoid = robot:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid:SetAttribute("LastHitBy", by.UserId) -- its kills are yours
	humanoid:SetAttribute("ByTurret", true)
	humanoid:TakeDamage(damage)
end

function TurretService.clearShot(from: Vector3, robot: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder, Workspace:FindFirstChild("ActiveRobots") :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return Workspace:Raycast(from, (TurretService.chest(robot) - from) * 0.95, params) == nil
end

-- Unpaused seconds, whatever becomes of the turret meanwhile. False: the mission is over.
local function inFlight(time: number): boolean
	local mine = round
	return (Timing.activeWait(time, function()
		return round ~= mine
	end, function()
		return state:GetAttribute("Paused") == true
	end))
end

-- The SAM site: one missile after another while a ship is in range.
local function guard(t: Turret)
	local rounds, load, lock, flying = SamRules.TUBES, 0, SamRules.LOCK, 0
	while true do
		local alive, dt = wait(t, 0.1)
		if not alive then
			return
		end
		load = if rounds < SamRules.TUBES then load + dt else 0
		if load >= SamRules.RELOAD then
			load -= SamRules.RELOAD
			rounds += 1
			t.model:SetAttribute("Rounds", rounds)
		end
		local from = t.at.Position + Vector3.new(0, TurretLook.SAM.Y, 0)
		local air = TurretService.air
		local course, health = nil, 0
		if air then
			course, health = air.course()
		end
		if not course or ((course(0) - from) * Vector3.new(1, 0, 1)).Magnitude > SamRules.RANGE then
			lock = SamRules.LOCK
			continue
		end
		lock -= dt
		if lock > 0 or rounds == 0 or flying * SamRules.WORTH >= health then -- those on their way will do
			continue
		end
		lock = SamRules.EVERY
		local meet, time = SamRules.meet(from, course)
		local at = meet - (meet - from).Unit * 6 -- on its near side
		Net.fireAll("SamShot", t.model, rounds, at, time)
		rounds -= 1
		flying += 1
		t.model:SetAttribute("Rounds", rounds)
		task.spawn(function()
			local landed = inFlight(time)
			flying -= 1
			if landed then
				(air :: any).blast(t.owner, at, SamRules.WORTH, SamRules.SPLASH)
			end
		end)
	end
end

local function watch(t: Turret)
	if not wait(t, TurretRules.FALL) then
		return
	end
	t.standing, t.body.CanCollide = true, true
	for _, robot in TurretService.robots() do
		if (robot:GetPivot().Position - t.at.Position).Magnitude < CRUSH then
			TurretService.strike(t.owner, robot, 1000)
		end
	end
	if not wait(t, TurretRules.RISE) then
		return
	end
	if t.kind == "Mortar" then -- it does nothing until somebody aims it
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Aim", "Plasma mortar", 0
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = MortarRules.USE, false, t.body
		return
	elseif t.kind == "Shield" then
		t.model:SetAttribute("Dome", true)
		while wait(t, ShieldRules.EVERY) do
			for _, robot in TurretService.robots() do
				if ShieldRules.inside(TurretService.chest(robot), Domes.middle(t.model)) then
					TurretService.strike(t.owner, robot, ShieldRules.BURN * ShieldRules.EVERY)
				end
			end
		end
		return
	end
	if t.kind == "Sam" then
		guard(t)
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
		for _, robot in TurretService.robots() do
			local bearing, away = TurretRules.bearing(t.at, robot:GetPivot().Position)
			local mine = robot == held
			if TurretRules.sees(bearing, away, yaw, mine) and (mine or away < bestAway) and TurretService.clearShot(eye, robot) then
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
			local to = TurretService.chest(best)
			local muzzle = (t.at * CFrame.Angles(0, math.rad(yaw), 0)):PointToWorldSpace(TurretLook.MUZZLE * Vector3.new(side, 1, 1))
			Net.fireAll("TracerShot", t.model, muzzle, (to - muzzle).Unit * BOLT_SPEED, 0)
			TurretService.strike(t.owner, best, t.damage)
		end
	end
end

-- One round where they pointed. Whoever stands at it may fire it, and the kills are theirs.
function TurretService.fire(player: Player, model: Model, spot: Vector3)
	local t = turrets[model]
	local char, now = player.Character, Workspace:GetServerTimeNow()
	if not t or t.kind ~= "Mortar" or not t.body:FindFirstChildOfClass("ProximityPrompt") or not char then
		return
	elseif not ((char:GetPivot().Position - t.at.Position).Magnitude <= MortarRules.USE + 5) or now < (model:GetAttribute("ReadyAt") or 0) :: number then
		return
	elseif not (spot.Magnitude < 1e5) then -- NaN and nonsense
		return
	end
	local over = MortarRules.reach(t.at.Position, spot)
	local ground = RaycastParams.new()
	ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
	ground.IgnoreWater = false
	local hit = Workspace:Raycast(Vector3.new(over.X, t.at.Position.Y + 150, over.Z), Vector3.new(0, -300, 0), ground)
	local at = if hit then hit.Position else over
	model:SetAttribute("ReadyAt", now + MortarRules.RELOAD)
	model:SetAttribute("AimAt", at)
	if not wait(t, MortarRules.AIM) then
		return
	end
	local from, speed, time = MortarRules.solve(t.at.Position + Vector3.new(0, TurretLook.MORTAR.Y, 0), at)
	Net.fireAll("MortarShot", model, from, speed, time)
	if inFlight(time) then -- it lands even if the mortar is lost meanwhile
		for _, robot in TurretService.robots() do
			local damage = MortarRules.damage((TurretService.chest(robot) - at).Magnitude)
			if damage > 0 then
				TurretService.strike(player, robot, damage)
			end
		end
		Tanks.shelled(player, at, MortarRules.damage(0), MortarRules.SPLASH)
	end
end

-- The owner may call one of each: on landing.
function TurretService.arm(player: Player)
	for _, kind in TurretRules.KINDS do
		player:SetAttribute(kind.wait, 0)
	end
end

-- Their run is over. What they built stays for a partner.
function TurretService.disarm(player: Player)
	for _, kind in TurretRules.KINDS do
		player:SetAttribute(kind.wait, nil)
	end
end

function TurretService.ready(player: Player, kind: string): boolean
	local info = TurretRules.KINDS[kind]
	return info ~= nil and player:GetAttribute(info.wait) == 0
end

-- dt: unpaused seconds.
function TurretService.tick(dt: number)
	for _, player in Players:GetPlayers() do
		for _, kind in TurretRules.KINDS do
			local left = player:GetAttribute(kind.wait)
			if typeof(left) == "number" and left > 0 then
				player:SetAttribute(kind.wait, math.max(0, left - dt))
			end
		end
	end
end

local function stat(player: Player, name: string): number
	local d = DataService.get(player)
	return TurretRules.stat(name, if d then d.Turrets.LaserGun[name] else 0)
end

-- Sends the pod. at: a spot TurretSpot has agreed to.
function TurretService.call(player: Player, at: CFrame, kind: string)
	local info = TurretRules.KINDS[kind]
	local health = info.health or stat(player, "Health")
	player:SetAttribute(info.wait, nil)
	local model, body = Instance.new("Model"), Instance.new("Part")
	body.Name, body.Size, body.CFrame, body.Transparency = "Body", Vector3.new(4.2, 6.2, 4.2), at * CFrame.new(0, 3.1, 0), 1
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, false, false, false
	body.Parent = model
	model.Name, model.PrimaryPart = "Turret", body
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Owner", player.UserId)
	model:SetAttribute("Rounds", if kind == "Sam" then SamRules.TUBES else nil)
	model:SetAttribute("Born", Workspace:GetServerTimeNow())
	model:SetAttribute("Health", health)
	model:SetAttribute("MaxHealth", health)
	model:AddTag("Turret")
	local t: Turret = { kind = kind, model = model, body = body, at = at, owner = player, warned = -math.huge, standing = false, damage = stat(player, "Damage") }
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
		local quiet = t.kind == "Shield" and health > (model:GetAttribute("MaxHealth") :: number) * ShieldRules.LOW -- being shot at is its job
		if here and not quiet and os.clock() - t.warned > 10 then
			t.warned = os.clock()
			Net.fireClient(t.owner, "UINotice", if t.kind == "Shield" then "Your shield is failing." else `Your {TurretRules.KINDS[t.kind].name} is under attack.`)
		end
		return
	end
	turrets[model] = nil
	model:RemoveTag("Turret")
	model:SetAttribute("Dome", nil)
	model:SetAttribute("Dead", true)
	t.body.CanCollide = false
	task.delay(4, model.Destroy, model) -- the wreck burns and sinks (Turret.client)
	if here and t.owner:GetAttribute("Haul") ~= nil then
		local info = TurretRules.KINDS[t.kind]
		if info.once then
			Net.fireClient(t.owner, "UINotice", `Your {info.name} is lost. The next one comes with your next drop.`)
			return
		end
		local recall = info.recall or stat(t.owner, "Recall")
		t.owner:SetAttribute(info.wait, recall)
		Net.fireClient(t.owner, "UINotice", `Your {info.name} is lost. You can call another in {recall} seconds.`)
	end
end

-- The mission is over.
function TurretService.clear()
	round += 1
	table.clear(turrets)
	folder:ClearAllChildren()
	for _, player in Players:GetPlayers() do
		TurretService.disarm(player)
	end
end

return TurretService
