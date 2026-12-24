--!strict
-- Mission flow (spec: docs/superpowers/specs/2026-12-19-ship-extraction-loop-design.md):
--   Ship -> Deploying -> OnPlanet <-> Extracting -> Ship, once nobody is left on the planet.
-- Every player down there has their own run (haul, XP, Xenite), settled exactly once: through the portal, by dying (alone, or down with no help in
-- time), or by leaving. A settled player stays aboard until the mission is over, while a partner may still be fighting.
-- GameState attributes the clients read: Phase, Threat, RunTime (s), PortalWait (s until it can be called),
--   PortalAt (Vector3, nil when there is none), PortalCharge (0 to PORTAL_HOLD), Paused.
--   Drill (everyone down there is in training: an easy mission that nobody can lose).
-- Player attributes while on a run: Haul, RunXP, RunXenite. Going down and being helped up: DownService.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local PhaseRules = require(Shared:WaitForChild("Rules"):WaitForChild("PhaseRules"))
local RunRules = require(Shared.Rules:WaitForChild("RunRules"))
local DropRules = require(Shared.Rules:WaitForChild("DropRules"))
local Timing = require(Shared.Rules:WaitForChild("Timing"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local DropService = require(script.Parent:WaitForChild("DropService"))
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService"))
local DownService = require(script.Parent:WaitForChild("DownService"))
local TurretService = require(script.Parent:WaitForChild("TurretService"))
local Dropships = require(script.Parent:WaitForChild("Dropships"))
local Guardians = require(script.Parent:WaitForChild("Guardians"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))
local TrainingService = require(script.Parent:WaitForChild("TrainingService"))
local DropshipRules = require(Shared.Rules:WaitForChild("DropshipRules"))
local TankRules = require(Shared.Rules:WaitForChild("TankRules"))
local TrainingRules = require(Shared.Rules:WaitForChild("TrainingRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local TurretSpot = require(Shared:WaitForChild("TurretSpot"))

local PhaseService = { Priority = 50 }

local STEP = 0.2

local state: Folder
local ready: { [number]: boolean } = {}
local runs: { [Player]: RunRules.Run } = {} -- on the planet, not settled yet
local beenDown: { [Player]: boolean } = {} -- settled in this mission
local mission = 0 -- bumped when a mission starts or ends
local elapsed = 0 -- unpaused seconds since the first landing
local lastPortalClosed: number? = nil
local charge = 0
local drill: { TrainingRules.State }? = nil -- how far each of them is, while they are all in training

local function phase(): string
	return state:GetAttribute("Phase") :: string
end

local function paused(): boolean
	return state:GetAttribute("Paused") == true
end

local function threatNow(): number
	return if drill then 1 else RunRules.threatAt(elapsed)
end

local function portalWait(): number
	if drill and not TrainingRules.portalOpen(drill) then
		return RunRules.PORTAL_UNLOCK
	end
	return RunRules.portalWait(if drill then elapsed + RunRules.PORTAL_UNLOCK else elapsed, if drill then nil else lastPortalClosed)
end

local function notifyAll(msg: string)
	Net.fireAll("UINotice", msg)
end

-- Standing on the planet and able to act.
local function fighting(player: Player): Model?
	if not runs[player] or DropService.dropping(player) or DownService.isDown(player) then
		return nil
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	return if char and humanoid and humanoid.Health > 0 and char.PrimaryPart then char else nil
end

local function squad(): { [Player]: Model }
	local found: { [Player]: Model } = {}
	for player in runs do
		found[player] = fighting(player)
	end
	return found
end

local function showRun(player: Player)
	local run = runs[player]
	player:SetAttribute("Haul", if run then run.haul else nil)
	player:SetAttribute("RunXP", if run then run.xp else nil)
	player:SetAttribute("RunXenite", if run then run.xenite else nil)
end

local function endMission()
	mission += 1
	table.clear(ready)
	table.clear(beenDown)
	elapsed, charge, lastPortalClosed, drill = 0, 0, nil, nil
	RobotSpawner.clear()
	Dropships.clear()
	Tanks.clear()
	TurretService.clear()
	Guardians.clear()
	state:SetAttribute("Drill", nil)
	state:SetAttribute("Paused", false)
	state:SetAttribute("Threat", 1)
	state:SetAttribute("RunTime", 0)
	state:SetAttribute("PortalWait", RunRules.PORTAL_UNLOCK)
	state:SetAttribute("PortalCharge", 0)
	state:SetAttribute("PortalAt", nil)
	state:SetAttribute("Phase", "Ship")
end

-- Over when everyone present is aboard or done.
local function checkOver()
	if phase() == "Ship" then
		return
	end
	for _, player in Players:GetPlayers() do
		if not DropService.aboard(player) and not beenDown[player] then
			return
		end
	end
	endMission()
end

-- Pays a run out, once. data: the save itself, when it is being closed.
local function settle(player: Player, outcome: RunRules.Outcome, data: any?)
	local run, save = runs[player], data or DataService.get(player)
	if not run or not save then
		return
	end
	local threat = threatNow()
	local payout = RunRules.settle(run, outcome, threat, save.Streak)
	runs[player] = nil
	beenDown[player] = true
	TurretService.disarm(player)
	Guardians.disarm(player)
	if not payout then
		return
	end
	if data then
		RunRules.bank(data, payout, elapsed)
		return -- they are leaving: nobody to show it to
	end
	DataService.update(player, function(d)
		RunRules.bank(d, payout, elapsed)
	end)
	showRun(player)
	Net.fireClient(player, "RunResult", {
		outcome = outcome, seconds = math.floor(elapsed), threat = threat,
		haul = run.haul, points = payout.points,
		foundXenite = run.xenite, xenite = payout.xenite,
		foundXP = run.xp, xp = payout.xp, streak = payout.streak,
	})
end

local function onKilled(killer: Player?, elite: boolean)
	local run = killer and runs[killer]
	if not killer or not run then
		return
	end
	local worth = RunRules.addKill(run, GameConfig.KILL_REWARD.Trooper, threatNow(), elite)
	showRun(killer)
	Net.fireClient(killer, "PointsGained", worth, "Kill")
	TrainingService.event(killer, "kill")
end

-- kind: from GameConfig.KILL_REWARD.
local function payFor(by: Player, kind: string)
	local run = runs[by]
	if run then
		local worth = RunRules.addKill(run, (GameConfig.KILL_REWARD :: any)[kind], threatNow(), false)
		showRun(by)
		Net.fireClient(by, "PointsGained", worth, kind)
	end
end

local function onShipLost(by: Player)
	notifyAll("Enemy dropship shot down")
	payFor(by, "Dropship")
end

local function onTankLost(by: Player, at: Vector3)
	notifyAll("Enemy tank destroyed")
	payFor(by, "Tank")
	RobotSpawner.blast(by, at, DropshipRules.CRUSH / 2, 16) -- its ammunition goes up
end

-- Somebody is up, or in a pod on the way down.
local function canHelp(player: Player): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player and (fighting(other) or (DropService.dropping(other) and not DropService.aboard(other))) then
			return true
		end
	end
	return false
end

-- With a partner around, the hit that would have killed you puts you down instead.
local function onHit(prey: Model, damage: number, from: Vector3)
	if prey:HasTag("Turret") then
		TurretService.hit(prey, damage)
		return
	elseif prey:HasTag("Guardian") then
		Guardians.hit(prey, damage)
		return
	end
	local player, humanoid = Players:GetPlayerFromCharacter(prey), prey:FindFirstChildOfClass("Humanoid")
	if not player or not humanoid or not fighting(player) then
		return
	end
	if prey:FindFirstChildOfClass("ForceField") then return end
	Net.fireClient(player, "Hurt", from)
	local armor, spill = RunRules.absorb(player:GetAttribute("SuitArmor") or 0, damage)
	player:SetAttribute("SuitArmor", armor)
	if spill <= 0 then return end
	damage = spill
	if drill then
		damage = math.clamp(humanoid.Health - TrainingRules.FLOOR, 0, damage)
	end
	if damage < humanoid.Health or not canHelp(player) then
		humanoid:TakeDamage(damage)
		return
	end
	DownService.knock(player, humanoid, prey.PrimaryPart :: BasePart)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Net.fireClient(other, "UINotice", `{player.DisplayName} is down! Reach them within {RunRules.REVIVE_WINDOW} seconds.`)
		end
	end
end

local hooks: RobotSpawner.Hooks = {
	hit = onHit,
	onDied = onKilled,
	targets = function()
		local list = TurretService.standing()
		for _, char in squad() do
			table.insert(list, char)
		end
		return list
	end,
	air = Guardians.overhead,
}

-- ===== turrets =====
-- The hologram already asked TurretSpot; the server asks again, because the client could say anything.
local function onPlaceTurret(player: Player, where: Vector3, facing: number, kind: string)
	local char = fighting(player)
	if not char or paused() or phase() == "Ship" or player:GetAttribute("Reviving") or not TurretService.ready(player, kind) then
		return
	end
	if not ((char:GetPivot().Position - where).Magnitude <= TurretRules.REACH + 8) then -- this way round also rejects NaN
		return
	end
	local ok, at, why = TurretSpot.check(where, facing)
	if ok then
		TurretService.call(player, at, kind)
		TrainingService.event(player, "placed")
	else
		Net.fireClient(player, "UINotice", why .. ".")
	end
end

-- ===== the portal =====
-- One of the map's own places for it (tag PortalSpot), out along a lane. Without any: somewhere flat, dry and empty that far away.
local function portalSpot(): Vector3
	local spots = CollectionService:GetTagged("PortalSpot")
	local chosen = if #spots > 0 then spots[math.random(#spots)] else nil
	if chosen and chosen:IsA("BasePart") then
		return chosen.Position
	end
	local pod = CollectionService:GetTagged("DropSpot")[1]
	local home = if pod and pod:IsA("BasePart") then pod.Position else Vector3.zero
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local standing = OverlapParams.new()
	standing.FilterType = Enum.RaycastFilterType.Include
	standing.FilterDescendantsInstances = { Workspace:FindFirstChild("OutpostArena") :: Instance }
	for _ = 1, 80 do
		local a, dist = math.random() * 2 * math.pi, math.random(RunRules.PORTAL_MIN_DIST + 10, RunRules.PORTAL_MAX_DIST)
		local hit = Workspace:Raycast(home + Vector3.new(math.cos(a) * dist, 150, math.sin(a) * dist), Vector3.new(0, -400, 0), params)
		if hit and hit.Normal.Y > 0.94 and hit.Material ~= Enum.Material.Water and math.abs(hit.Position.Y - home.Y) < 4 then
			local clear = true
			for _, part in Workspace:GetPartBoundsInRadius(hit.Position, RunRules.PORTAL_RADIUS - 2, standing) do
				clear = clear and not part.CanCollide
			end
			if clear then
				return hit.Position
			end
		end
	end
	return home + Vector3.new(0, 0, RunRules.PORTAL_MIN_DIST + 10)
end

local function inPortal(char: Model): boolean
	local at = state:GetAttribute("PortalAt")
	if typeof(at) ~= "Vector3" then
		return false
	end
	local d = (char:GetPivot().Position - at)
	return Vector2.new(d.X, d.Z).Magnitude <= RunRules.PORTAL_RADIUS and math.abs(d.Y) < 20
end

local function closePortal()
	lastPortalClosed, charge = elapsed, 0
	state:SetAttribute("PortalAt", nil)
	state:SetAttribute("PortalCharge", 0)
	state:SetAttribute("Phase", "OnPlanet")
end

-- Everyone in it goes home, a downed partner too. One left outside keeps fighting, with only their own run at stake.
local function extract()
	local home = {}
	for player in runs do
		local char = player.Character
		if char and inPortal(char) and (fighting(player) or DownService.isDown(player)) then
			table.insert(home, player)
		end
	end
	closePortal()
	for _, player in home do
		settle(player, "extracted")
		TrainingService.event(player, "home")
		DownService.clear(player)
		DropService.returnToShip(player)
	end
	checkOver()
	if phase() ~= "Ship" then
		notifyAll(`The portal closed. It can be called again in {RunRules.PORTAL_RECALL} seconds.`)
	end
end

local function onCallPortal(player: Player)
	if not fighting(player) or phase() ~= "OnPlanet" or paused() then
		return
	end
	local wait = portalWait()
	if wait > 0 and drill then
		Net.fireClient(player, "UINotice", "Finish this step first.")
		return
	elseif wait > 0 then
		Net.fireClient(player, "UINotice", `The portal is ready in {math.ceil(wait)} seconds.`)
		return
	end
	charge = 0
	state:SetAttribute("PortalCharge", 0)
	state:SetAttribute("PortalAt", portalSpot())
	state:SetAttribute("Phase", "Extracting")
	for down in runs do
		TrainingService.event(down, "portal")
	end
	notifyAll(`Portal opening! Reach it and hold it for {RunRules.PORTAL_HOLD} seconds.`)
end

-- ===== a mission =====
local function runMission(id: number)
	local nextSpawn, nextShip, nextTank, threat = RunRules.FIRST_PUSH, DropshipRules.FIRST_AT, 0, 1
	while mission == id do
		local running, waited = Timing.activeWait(STEP, function()
			return mission ~= id
		end, paused)
		if not running then
			return
		end
		DownService.tick(waited, canHelp)
		TurretService.tick(waited)
		Guardians.tick(waited)
		if RunService:IsStudio() then
			waited *= (state:GetAttribute("QA_TimeScale") :: number?) or 1 -- QA only: run the mission clock faster
		end
		elapsed += waited
		local now = threatNow()
		if now > threat then
			notifyAll(`Threat level {now}`)
		end
		threat = now
		state:SetAttribute("Threat", threat)
		state:SetAttribute("RunTime", math.floor(elapsed))
		state:SetAttribute("PortalWait", math.ceil(portalWait()))

		local team, players, holding = squad(), 0, false
		for _, char in team do
			players += 1
			holding = holding or inPortal(char)
		end
		local surge = phase() == "Extracting"
		local d = RunRules.director(threat, players, surge and not drill)
		if drill then
			d.cap, d.every = TrainingRules.cap(drill), TrainingRules.EVERY
		end
		local function add(at: Vector3, out: Vector3?)
			RobotSpawner.spawn(at, d, math.random() < d.eliteChance, hooks, out)
		end
		if players > 0 and not drill and elapsed >= nextShip then
			nextShip = elapsed + DropshipRules.EVERY
			local squad = math.min(DropshipRules.squad(threat), RunRules.MAX_ALIVE - RobotSpawner.aliveCount())
			local lane = if squad > 0 then Dropships.call(squad, threat) else nil
			if lane then
				notifyAll(`Enemy dropship inbound: {lane}`)
				nextSpawn += squad * d.every -- it brings them instead of the lanes, not on top of them
			end
		end
		Dropships.tick(waited, add)
		if players > 0 and not drill and elapsed >= nextTank and Tanks.count() < TankRules.most(threat) then
			nextTank = elapsed + TankRules.AGAIN
			local lane = Tanks.call(threat, GameConfig.coopScale(players).health)
			if lane then
				notifyAll(`Enemy tank on the road: {lane}`)
			end
		end
		if players > 0 and elapsed >= nextSpawn then
			nextSpawn = elapsed + d.every
			if RobotSpawner.aliveCount() < d.cap then
				local nodes = RobotSpawner.routeFor(math.random(1, 3))
				if nodes then
					add(nodes[1].Position)
				end
			end
		end
		if surge and holding then -- an empty portal keeps the charge it has
			charge += waited
			state:SetAttribute("PortalCharge", math.min(RunRules.PORTAL_HOLD, math.floor(charge)))
			if charge >= RunRules.PORTAL_HOLD then
				extract()
			end
		end
	end
end

local function onLanded(player: Player)
	if runs[player] or beenDown[player] or not DataService.isLoaded(player) then
		return
	end
	runs[player] = RunRules.newRun()
	player:SetAttribute("SuitArmor", RunRules.SUIT_ARMOR)
	TrainingService.event(player, "landed")
	drill = TrainingService.drill(Players:GetPlayers())
	state:SetAttribute("Drill", if drill then true else nil)
	TurretService.arm(player)
	if not drill then
		Guardians.arm(player)
	end
	showRun(player)
	LoadoutService.refill(player)
	if phase() == "Ship" or phase() == "Deploying" then
		mission += 1
		elapsed = 0
		state:SetAttribute("Phase", "OnPlanet")
		if not drill then
			notifyAll("Hold the beachhead. The portal can be called after 3 minutes.")
		end
		task.spawn(runMission, mission)
	end
end

local function onDied(player: Player)
	DownService.clear(player)
	if not runs[player] then
		return
	end
	settle(player, "lost")
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Net.fireClient(other, "UINotice", `{player.DisplayName} is out.`)
		end
	end
	checkOver()
end

-- ===== deploying =====
-- Everyone present is ready: they drop one pod after another.
local function launchIfReady()
	local ids = {}
	for _, p in Players:GetPlayers() do
		table.insert(ids, p.UserId)
	end
	if phase() ~= "Ship" or not PhaseRules.allReady(ready, ids) then
		return
	end
	table.clear(ready)
	state:SetAttribute("Phase", "Deploying")
	for order, p in Players:GetPlayers() do
		if order == 1 then
			DropService.deploy(p) -- now, so somebody is on the way down whenever the phase says so
		else
			task.delay(DropRules.launchDelay(order, math.random()), DropService.deploy, p)
		end
	end
end

local function onDeploy(player: Player)
	if not DropService.aboard(player) then
		return
	elseif not DataService.isLoaded(player) then
		Net.fireClient(player, "UINotice", "Loading your save, try again in a moment.")
		return
	end
	local answer = PhaseRules.deploy(phase(), beenDown[player] == true)
	if answer == "wait" then
		Net.fireClient(player, "UINotice", "Your partner is still down there. You can deploy again when they're back.")
	elseif answer == "join" then
		if phase() ~= "Deploying" then -- their own pod is already on its way
			DropService.deploy(player)
		end
	else
		ready[player.UserId] = true
		launchIfReady()
		if phase() == "Ship" then
			notifyAll(`{player.DisplayName} is ready to deploy. Waiting for everyone to press Deploy.`)
		end
	end
end

local function onSetPaused(player: Player, value: boolean)
	if phase() == "Ship" or paused() == value or (value and not runs[player]) then
		return
	end
	state:SetAttribute("Paused", value)
	RobotSpawner.setPaused(value)
	notifyAll(if value then "Mission paused" else "Mission resumed")
end

function PhaseService:Start()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	RobotSpawner.init()
	Dropships.onLost, Dropships.hooks = onShipLost, hooks
	Tanks.init(hooks)
	Tanks.onLost = onTankLost
	TurretService.air = Dropships
	Guardians.targets = hooks.targets
	DownService.setup(fighting)
	endMission()

	Net.on("Deploy", {}, onDeploy, 2)
	Net.on("CallPortal", {}, onCallPortal, 2)
	Net.on("PlaceTurret", { "Vector3", "number", "string" }, onPlaceTurret, 3)
	Net.on("CallAir", {}, function(player)
		if fighting(player) and not paused() and phase() ~= "Ship" and not player:GetAttribute("Reviving") then
			Guardians.call(player)
		end
	end, 2)
	Net.on("FireMortar", { "Instance", "Vector3" }, function(player, model, spot)
		if fighting(player) and not paused() and phase() ~= "Ship" then
			TurretService.fire(player, model, spot)
		end
	end, 3)
	Net.on("SetPaused", { "boolean" }, onSetPaused, 2)

	-- Leaving mid-run counts as going down, so quitting never saves a bad run. A server shutdown is nobody's fault: the run is banked.
	DataService.onClosing = function(player, data, reason)
		settle(player, if reason == "Shutdown" then "extracted" else "lost", data)
	end

	local function watch(player: Player)
		local function character(char: Model)
			local humanoid = char:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.Died:Once(function()
					onDied(player)
				end)
			end
		end
		player.CharacterAdded:Connect(character)
		if player.Character then
			task.spawn(character, player.Character)
		end
		player:GetAttributeChangedSignal("Dropping"):Connect(function()
			if player:GetAttribute("Dropping") == false and not DropService.dropping(player) then
				onLanded(player)
			end
		end)
		player:GetAttributeChangedSignal("Aboard"):Connect(function()
			if DropService.aboard(player) then
				DownService.clear(player)
				TrainingService.event(player, "back")
				settle(player, "lost") -- back aboard with a run still open: the body was lost without dying
				checkOver()
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		ready[player.UserId] = nil
		task.defer(function() -- once they are gone from GetPlayers() and their save has been closed
			runs[player], beenDown[player] = nil, nil
			checkOver()
			launchIfReady() -- the one who stayed may have been waiting for them
		end)
	end)
end

return PhaseService
