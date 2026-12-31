--!strict
-- Mission flow (spec: docs/superpowers/specs/2026-12-19-ship-extraction-loop-design.md):
--   Ship -> Deploying -> OnPlanet <-> Extracting -> Ship, once nobody is left on the planet.
-- Every player down there has their own run (haul, XP, Xenite), settled exactly once: on the craft home, by dying (alone, or down with no help in
-- time), or by leaving. A settled player stays aboard until the mission is over, while a partner may still be fighting.
-- GameState attributes the clients read: Phase, Threat, RunTime (s), PickupWait (s until it can be called),
--   PickupAt (Vector3, nil when nobody has called it), PickupIn (s until you can board it), PickupLeaves (s until it lifts off), Paused.
--   Drill (everyone down there is in training: an easy mission that nobody can lose).
-- Player attributes while on a run: Haul, RunXP, RunXenite, and the power-ups (Perks). Going down and being helped up: DownService.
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
local Strikes = require(script.Parent:WaitForChild("Strikes"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))
local Crawler = require(script.Parent:WaitForChild("Crawler"))
local Perks = require(script.Parent:WaitForChild("Perks"))
local Gadgets = require(script.Parent:WaitForChild("Gadgets"))
local Grenades = require(script.Parent:WaitForChild("Grenades"))
local Sword = require(script.Parent:WaitForChild("Sword"))
local Jets = require(script.Parent:WaitForChild("Jets"))
local Takedown = require(script.Parent:WaitForChild("Takedown"))
local PlasmaCore = require(script.Parent:WaitForChild("PlasmaCore"))
local ClassRules = require(Shared.Rules:WaitForChild("ClassRules"))
local ChainRules = require(Shared.Rules:WaitForChild("ChainRules"))
local LootRules = require(Shared.Rules:WaitForChild("LootRules"))
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local JetRules = require(Shared:WaitForChild("Rules"):WaitForChild("JetRules"))
local PerkRules = require(Shared.Rules:WaitForChild("PerkRules"))
local TankRoads = require(Shared.Config:WaitForChild("TankRoads"))
local Ferry = require(script.Parent:WaitForChild("Ferry"))
local FerryRules = require(Shared.Rules:WaitForChild("FerryRules"))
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
local fought = 0 -- the same clock for the kill chains: also on the test map, and never sped up
local lastPickup: number? = nil
local drill: { TrainingRules.State }? = nil -- how far each of them is, while they are all in training
local range = false -- on Studio's test map (TestRange): nobody is sent, nothing is paid, nobody dies

type Event = { kind: string, target: Instance, serial: number, deadline: number, at: Vector3?, participants: { [Player]: RunRules.Run } }
local event: Event? = nil
local serial = 0

local function phase(): string
	return state:GetAttribute("Phase") :: string
end

local function paused(): boolean
	return state:GetAttribute("Paused") == true
end

local function threatNow(): number
	return if drill then 1 else RunRules.threatAt(elapsed)
end

local function pickupWait(): number
	if drill and not TrainingRules.pickupOpen(drill) then
		return RunRules.PICKUP_UNLOCK
	end
	return RunRules.pickupWait(if drill then elapsed + RunRules.PICKUP_UNLOCK else elapsed, if drill then nil else lastPickup)
end

-- line, lane: what is said over the radio with it (Config/RadioLines)
local function notifyAll(msg: string, line: string?, lane: string?)
	Net.fireAll("UINotice", msg, line, lane)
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
	player:SetAttribute("RunXenite", if run then run.xenite + run.crystals + (if run.armor then 1 else 0) else nil)
	local save = run and DataService.get(player)
	player:SetAttribute("ExtractPoints", if run and save then RunRules.preview(run, threatNow(), save.Streak) else nil)
	-- What it says on the visor (Outpost/ObjectiveCard): the next small order that isn't done.
	local order: string? = nil
	if run and not drill and not range and not TrainingRules.loan(player:GetAttribute("Training")) then
		order = if not run.armor and Tanks.count() > 0 then "Tank" elseif run.infantry < 3 then "Trooper" elseif not run.intercept then "Dropship" else "More" .. (RunRules.task(run) :: RunRules.Task).kind
	end
	player:SetAttribute("FieldOrder", order)
	player:SetAttribute("FieldCount", if order == "Trooper" and run then run.infantry elseif order == "MoreTrooper" and run then run.count else nil)
end

-- Who a timed event can still pay: everybody down here who has finished the training and hasn't had this one. nil: nobody, or not now.
local function eligible(kind: string): { [Player]: RunRules.Run }?
	if event or drill or phase() ~= "OnPlanet" then
		return nil
	end
	local participants: { [Player]: RunRules.Run } = {}
	for player, run in runs do
		if not run.claimed[kind] and not TrainingRules.loan(player:GetAttribute("Training")) then
			participants[player] = run
		end
	end
	return if next(participants) then participants else nil
end

local function unmark(player: Player)
	for _, name in { "Intercept", "InterceptEnd", "InterceptId", "InterceptAt" } do
		player:SetAttribute(name, nil)
	end
end

local function mark(player: Player, e: Event)
	player:SetAttribute("InterceptEnd", e.deadline)
	player:SetAttribute("InterceptId", e.serial)
	player:SetAttribute("InterceptAt", e.at)
	player:SetAttribute("Intercept", e.kind) -- last: the visor waits for this one
end

-- One timed event at a time. Who takes part is settled here and when somebody lands (onLanded), never at the kill. at: where it is, if it stands still.
local function offer(kind: string, target: Instance, at: Vector3?)
	local participants = eligible(kind)
	if not participants then
		return
	end
	serial += 1
	local deadline = math.floor(elapsed) + RunRules.EVENTS[kind].seconds
	local e: Event = { kind = kind, target = target, serial = serial, deadline = deadline, at = at, participants = participants }
	event = e
	target:SetAttribute("Intercept", serial)
	for player in participants do
		mark(player, e)
	end
end

-- target: what was done. nil: time is up, or it got away. held: the assault is over and they are still there.
local MISSED = { Core = "The core burned out.", Gunship = "The gunship got away.", Armor = "The tank got through.", Boss = "Too slow for the bounty. It is still coming!" }
local function resolve(target: Instance?, held: boolean?)
	local active = event
	if not active or (target and active.target ~= target) then return end
	event = nil
	local id = if target then target:GetAttribute("Intercept") :: number? else nil
	local when = if held then active.deadline - 1 else elapsed
	active.target:SetAttribute("Intercept", nil)
	if active.kind == "Core" and active.target:IsA("BasePart") then
		PlasmaCore.close(active.target, target ~= nil)
	end
	for player, run in active.participants do
		if runs[player] ~= run then continue end
		unmark(player)
		if RunRules.claim(run, active.kind, active.serial, id, when, active.deadline) then
			showRun(player)
			local loot = RunRules.EVENTS[active.kind]
			player:SetAttribute("InterceptWon", active.serial)
			Net.fireClient(player, "UINotice", `Well done! +{loot.points} points and {loot.xenite} Xenite if you get home alive.`)
		else
			Net.fireClient(player, "UINotice", MISSED[active.kind] or "Time is up.")
		end
	end
end

-- Every ship is called out, not twice in the same words. %s: the lane.
local INBOUND = { "Enemy dropship inbound: %s", "Another dropship. Watch the approach: %s", "Contact in the sky, heading for: %s", "They're not done. Dropship coming in: %s" }

local function creditSquad(kind: string)
	if drill then return end
	for player, run in runs do
		if not TrainingRules.loan(player:GetAttribute("Training")) then
			local before, kills = RunRules.orders(run), run.infantry
			local count = run.count
			local paid = RunRules.credit(run, kind)
			if paid then
				Net.fireClient(player, "UINotice", `Good work. +{paid} points if you get home alive.`)
			end
			if paid or before ~= RunRules.orders(run) or kills ~= run.infantry or count ~= run.count then
				showRun(player)
			end
		end
	end
end

local function endMission()
	mission += 1
	table.clear(ready)
	table.clear(beenDown)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("BeenDown", nil)
	end
	event = nil
	PlasmaCore.clear()
	elapsed, fought, lastPickup, drill, range = 0, 0, nil, nil, false
	RobotSpawner.clear()
	Dropships.clear()
	Tanks.clear()
	TurretService.clear()
	Strikes.clear()
	Guardians.clear()
	Gadgets.clear()
	Grenades.clear()
	Takedown.clear()
	Ferry.clear()
	state:SetAttribute("Drill", nil)
	state:SetAttribute("Paused", false)
	state:SetAttribute("Threat", 1)
	state:SetAttribute("RunTime", 0)
	state:SetAttribute("PickupWait", RunRules.PICKUP_UNLOCK)
	state:SetAttribute("PickupAt", nil)
	state:SetAttribute("Phase", "Ship")
end

-- Over when everyone present is aboard or done.
local function checkOver()
	if phase() == "Ship" then
		return
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Riding") or not DropService.aboard(player) and not beenDown[player] then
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
	Perks.clear(player)
	local threat = threatNow()
	local payout = RunRules.settle(run, outcome, threat, save.Streak)
	runs[player] = nil
	unmark(player)
	beenDown[player] = true
	player:SetAttribute("BeenDown", true) -- the pods on the ship go by it (Outpost/BayDressing)
	TurretService.disarm(player)
	Guardians.disarm(player)
	Strikes.disarm(player)
	Gadgets.disarm(player)
	Grenades.disarm(player)
	if range then
		showRun(player)
		return
	end
	if not payout then
		return
	end
	if data then
		RunRules.bank(data, payout, elapsed)
		return -- they are leaving: nobody to show it to
	end
	local level, xp = save.Level, save.XP
	DataService.update(player, function(d)
		RunRules.bank(d, payout, elapsed)
	end)
	showRun(player)
	Net.fireClient(player, "RunResult", {
		outcome = outcome, seconds = math.floor(elapsed), threat = threat,
		haul = run.haul, points = payout.points, claimed = run.claimed,
		foundXenite = run.xenite, xenite = payout.xenite,
		foundXP = run.xp, xp = payout.xp, streak = payout.streak,
		level = level, levelXP = xp, kills = run.kills, chain = run.best,
	})
end

-- Pieces that fly to you; they are yours already.
local function pay(player: Player, kind: string, at: Vector3)
	local run = runs[player]
	if run then
		local loot = LootRules.of(kind, if PerkRules.has(player, "Loot") then PerkRules.LOOT else 1)
		RunRules.loot(run, loot)
		showRun(player)
		Net.fireClient(player, "Loot", at, loot.pieces, loot.points, loot.xenite)
	end
end

local function onKilled(killer: Player?, elite: boolean, robot: Model)
	local run = killer and runs[killer]
	if not killer or not run then
		return
	end
	local worth = RunRules.addKill(run, GameConfig.KILL_REWARD.Trooper, threatNow(), elite)
	local at, humanoid = robot:GetPivot().Position, robot:FindFirstChildOfClass("Humanoid")
	local window = ChainRules.WINDOW + (if PerkRules.has(killer, "Hold") then PerkRules.HOLD else 0)
	local chain, more = RunRules.link(run, fought, window)
	Net.fireClient(killer, "KillChain", chain, more, window)
	creditSquad("Trooper")
	showRun(killer)
	Net.fireClient(killer, "PointsGained", worth, "Kill")
	local fx = killer:GetAttribute("WornKill")
	if fx and fx ~= "" then
		Net.fireAll("KillFx", fx, at)
	end
	if robot:GetAttribute("Gold") then
		notifyAll(`{killer.DisplayName} caught the golden trooper!`)
		for player in runs do -- it is everybody's: nobody has to race a friend for it
			pay(player, "Gold", at)
		end
	elseif elite then
		pay(killer, "Elite", at)
	end
	local head = humanoid ~= nil and humanoid:GetAttribute("Zone") == "head" and not humanoid:GetAttribute("ByTurret")
	Perks.killed(killer, fighting(killer), at, head, run.kills)
	local back = ClassRules.of(killer).armor
	if back and fighting(killer) then
		killer:SetAttribute("SuitArmor", math.min(ArmorRules.most(killer), (killer:GetAttribute("SuitArmor") or 0) + back))
	end
	TrainingService.event(killer, "kill")
end

-- kind: from GameConfig.KILL_REWARD.
local function payFor(by: Player, kind: string)
	local run = runs[by]
	if run then
		local worth = RunRules.addKill(run, (GameConfig.KILL_REWARD :: any)[kind], threatNow(), false)
		creditSquad(kind)
		showRun(by)
		Net.fireClient(by, "PointsGained", worth, kind)
	end
end

local function onShipLost(by: Player, target: Model)
	notifyAll("Enemy dropship shot down", "ShipDown")
	payFor(by, "Dropship")
	resolve(target)
end

local function onTankLost(by: Player, at: Vector3, target: Model)
	notifyAll("Enemy tank destroyed", "TankDown")
	payFor(by, "Tank")
	resolve(target)
	RobotSpawner.blast(by, at, DropshipRules.CRUSH / 2, 16) -- its ammunition goes up
end

local function onCrawlerLost(by: Player, at: Vector3, target: Model)
	notifyAll("The crawler is down!", "CrawlerDown")
	payFor(by, "Crawler")
	resolve(target)
	for player in runs do
		pay(player, "Boss", at)
	end
	RobotSpawner.blast(by, at, DropshipRules.CRUSH, 40) -- the machines round it go with it
end

-- Somebody is up, or in a pod on the way down; or the ride home stands next to you with somebody on it, and takes you along (onLeave).
local function canHelp(player: Player): boolean
	if range then
		return true
	end
	local char = player.Character
	if char and #Ferry.riders() > 0 and Ferry.near(char:GetPivot().Position) then
		return true
	end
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
	if prey:FindFirstChildOfClass("ForceField") or Takedown.busy(player) then return end -- nothing touches you while the knife is out (owner, 2026-12-24)
	Net.fireClient(player, "Hurt", from)
	local armor, spill = RunRules.absorb(player:GetAttribute("SuitArmor") or 0, damage, ArmorRules.most(player))
	player:SetAttribute("SuitArmor", armor)
	if spill <= 0 then return end
	damage = spill
	if drill or range then
		damage = math.clamp(humanoid.Health - TrainingRules.FLOOR, 0, damage)
	end
	if damage < humanoid.Health or not canHelp(player) then
		humanoid:TakeDamage(damage)
		return
	end
	DownService.knock(player, humanoid, prey.PrimaryPart :: BasePart)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Net.fireClient(other, "UINotice", `{player.DisplayName} is down! Reach them within {RunRules.REVIVE_WINDOW} seconds.`, "ManDown")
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
PhaseService.hooks = hooks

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

local function onMoveTurret(player: Player, model: any, where: Vector3, facing: number)
	local char = fighting(player)
	if not char or paused() or player:GetAttribute("Reviving") or not TurretService.movable(player, model) then
		return
	elseif not ((char:GetPivot().Position - where).Magnitude <= TurretRules.REACH + 8) then
		return
	end
	local ok, at, why = TurretSpot.check(where, facing, model)
	if ok then
		TurretService.move(model, at)
	else
		Net.fireClient(player, "UINotice", why .. ".")
	end
end

-- ===== the ride home =====
-- One of the map's own places for it (tag PortalSpot), out along a lane. Without any: somewhere flat, dry and empty that far away.
-- Not where the plasma core stands: two things to hold E at.
local function pickupSpot(): Vector3
	local core = event and event.kind == "Core" and event.target
	local spots = {}
	for _, spot in CollectionService:GetTagged("PortalSpot") do
		if not core or not core:IsA("BasePart") or not spot:IsA("BasePart") or (spot.Position - core.Position).Magnitude > 30 then
			table.insert(spots, spot)
		end
	end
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
	standing.FilterType, standing.RespectCanCollide = Enum.RaycastFilterType.Include, true
	standing.FilterDescendantsInstances = { Workspace:FindFirstChild("OutpostArena") :: Instance }
	for _ = 1, 80 do
		local a, dist = math.random() * 2 * math.pi, math.random(RunRules.PICKUP_MIN_DIST + 10, RunRules.PICKUP_MAX_DIST)
		local hit = Workspace:Raycast(home + Vector3.new(math.cos(a) * dist, 150, math.sin(a) * dist), Vector3.new(0, -400, 0), params)
		if hit and hit.Normal.Y > 0.94 and hit.Material ~= Enum.Material.Water and math.abs(hit.Position.Y - home.Y) < 4 then
			local clear = true
			for _, part in Workspace:GetPartBoundsInRadius(hit.Position, RunRules.PICKUP_RADIUS - 2, standing) do
				clear = clear and not part.CanCollide
			end
			if clear then
				return hit.Position
			end
		end
	end
	return home + Vector3.new(0, 0, RunRules.PICKUP_MIN_DIST + 10)
end

local function closePickup()
	lastPickup = elapsed
	state:SetAttribute("PickupAt", nil)
	if phase() == "Extracting" then
		state:SetAttribute("Phase", "OnPlanet")
	end
end

-- Home, for good: the film is over, or they skipped it.
local function bringHome(player: Player)
	Ferry.done(player)
	player:SetAttribute("Riding", nil)
	DropService.returnToShip(player)
	checkOver()
end

-- Into a seat, and paid: whatever happens now, this run is safe.
local function seat(player: Player, lifted: boolean?): boolean
	if not runs[player] or not Ferry.seat(player, lifted) then
		return false
	end
	player:SetAttribute("Riding", true)
	DownService.clear(player)
	DropService.ride(player, state:GetAttribute("PickupAt") :: Vector3)
	settle(player, "extracted")
	-- A squadmate may have called the ferry before this trainee finished the hold.
	TrainingService.event(player, "portal")
	TrainingService.event(player, "home")
	return true
end

local function onBoard(player: Player)
	local char = fighting(player)
	if not char or not Ferry.near(char:GetPivot().Position) or player:GetAttribute("Reviving") or not seat(player) then
		return
	end
	Ferry.leaveIn(if next(runs) then FerryRules.LAST_CALL else FerryRules.CLIMB)
	for other in runs do
		Net.fireClient(other, "UINotice", `{player.DisplayName} is aboard. It lifts off in {math.ceil(select(2, Ferry.times()) or 0)} seconds!`)
	end
end

-- It lifts off: whoever is down next to it is pulled aboard. One left outside keeps fighting, with only their own run at stake.
local function onLeave()
	for player in table.clone(runs) do
		local char = player.Character
		if char and DownService.isDown(player) and Ferry.near(char:GetPivot().Position) then
			seat(player, true)
		end
	end
	closePickup()
	for player in runs do
		Net.fireClient(player, "UINotice", `It left without you. You can call it again in {RunRules.PICKUP_RECALL} seconds.`, "Left")
	end
end

local function onCallPickup(player: Player)
	if range and runs[player] then
		DropService.returnToShip(player)
		return
	end
	if not fighting(player) or phase() ~= "OnPlanet" or paused() then
		return
	end
	local wait = pickupWait()
	if wait > 0 and drill then
		Net.fireClient(player, "UINotice", "Finish this step first.")
		return
	elseif wait > 0 then
		Net.fireClient(player, "UINotice", `Your ride home is ready in {math.ceil(wait)} seconds.`)
		return
	end
	local spot = pickupSpot()
	Ferry.call(spot)
	state:SetAttribute("PickupIn", FerryRules.COMES)
	state:SetAttribute("PickupAt", spot)
	state:SetAttribute("Phase", "Extracting")
	for down in runs do
		TrainingService.event(down, "portal")
	end
	notifyAll("Follow blue smoke. Board either side.", "Follow")
end

-- ===== a mission =====
local function runMission(id: number)
	local nextShip, nextCircle, nextTank, threat = DropshipRules.FIRST_AT, DropshipRules.CIRCLE_FROM, 0, 1
	local lastShip, calls = 0, 0
	local nextJet, firstJet = 0, true
	local nextGold, boss = LootRules.gold(0, math.random()), RunRules.BOSS_AT
	local plan = RunRules.plan(math.random(), math.random())
	local order: number? = nil -- the commander told you to leave: when it says so again
	while mission == id do
		local running, waited = Timing.activeWait(STEP, function()
			return mission ~= id
		end, paused)
		if not running then
			return
		end
		fought += waited
		DownService.tick(waited, canHelp)
		TurretService.tick(waited)
		Guardians.tick(waited)
		Strikes.tick(waited)
		if range then
			Dropships.tick(waited, function(at, out, ship)
				return RobotSpawner.spawn(at, RunRules.director(1, 1, false), false, hooks, out, nil, nil, ship)
			end)
			Gadgets.tick(waited, squad())
			Grenades.tick(waited)
			continue
		end
		if RunService:IsStudio() then
			waited *= (state:GetAttribute("QA_TimeScale") :: number?) or 1 -- QA only: run the mission clock faster
		end
		elapsed += waited
		local active = event
		if active and active.kind == "Assault" and elapsed >= active.deadline then
			resolve(active.target, true)
		elseif active and (elapsed >= active.deadline or not active.target.Parent) then
			resolve(nil)
		end
		local now = threatNow()
		if now ~= threat then
			for player in runs do showRun(player) end
		end
		if now > threat then
			notifyAll(`Threat level {now}`, "Threat")
			for player in runs do
				Perks.offer(player, elapsed)
			end
		end
		for player in runs do
			Perks.tick(player, elapsed)
		end
		threat = now
		state:SetAttribute("Threat", threat)
		state:SetAttribute("RunTime", math.floor(elapsed))
		local wait = pickupWait()
		state:SetAttribute("PickupWait", math.ceil(wait))
		if drill or phase() ~= "OnPlanet" or wait > 0 then
			order = nil
		elseif not order then
			order = elapsed + RunRules.REMIND
			notifyAll("Your ship is ready. Call it in and head for extraction. That's an order!", "Extract")
		elseif elapsed >= order then
			order = math.huge -- once is a reminder, twice is nagging
			notifyAll("Your ship is still waiting. Call it in and get out of there.", "Waiting")
		end

		local players = 0
		for _ in squad() do
			players += 1
		end
		if elapsed >= plan.Core and eligible("Core") then -- and somebody else wants it too
			local spot = pickupSpot()
			offer("Core", PlasmaCore.drop(spot), spot)
			plan.Core, nextShip = math.huge, math.min(nextShip, elapsed + 3)
		elseif elapsed >= boss and eligible("Boss") then
			boss = math.huge
			local lane, road = Tanks.road()
			offer("Boss", Crawler.call(road, GameConfig.coopScale(players).health))
			notifyAll(`A crawler is coming: {lane}. Shoot what glows!`, "Crawler")
		elseif elapsed >= plan.Assault and not Crawler.up() and eligible("Assault") then
			offer("Assault", state)
			plan.Assault, nextShip = math.huge, math.min(nextShip, elapsed)
		end
		local surge = phase() == "Extracting" or (event ~= nil and event.kind == "Assault")
		local d = RunRules.director(threat, players, surge and not drill)
		if drill then
			d.cap, d.every = TrainingRules.cap(drill), TrainingRules.EVERY
		elseif Crawler.up() then -- it is the show now
			d.cap = math.ceil(d.cap * 0.6)
		end
		if players > 0 and not drill and elapsed >= nextGold and not Crawler.up() then
			nextGold = LootRules.gold(elapsed, math.random())
			local road = TankRoads[math.random(#TankRoads)]
			local runner = { health = d.health * LootRules.GOLD_HEALTH, damage = 0, speed = LootRules.GOLD_SPEED, shooters = 0 }
			if RobotSpawner.gold({ table.unpack(road.points, 1, #road.points - 1) }, runner, hooks, function()
				notifyAll("The golden trooper got away.")
			end) then
				notifyAll(`Golden trooper on {road.lane}! Get it before it runs off.`, "Gold")
			end
		end
		if players > 0 and not drill and elapsed >= nextJet then
			nextJet = elapsed + JetRules.every(threat)
			if Jets.count() < JetRules.most(threat) and not Crawler.up() then
				local _, prey = next(squad())
				local a = math.random() * 2 * math.pi
				if prey and Jets.call(prey:GetPivot().Position + Vector3.new(math.cos(a) * 110, 60, math.sin(a) * 110), d, hooks) then
					notifyAll(if firstJet then "Jet trooper! When its blade goes up, dash!" else "Jet trooper incoming!", "Jet")
					firstJet = false
				end
			end
		end
		local function add(at: Vector3, out: Vector3, ship: Model): Model?
			return RobotSpawner.spawn(at, d, math.random() < d.eliteChance, hooks, out, nil, nil, ship)
		end
		local alive = RobotSpawner.aliveCount()
		local early = not drill and calls > 0 and elapsed < nextShip and DropshipRules.early(elapsed - lastShip, alive, Dropships.aboard(), threat)
		if players > 0 and (elapsed >= nextShip or early) then -- nobody comes any other way; and not for one or two, unless you are ahead of them
			local squad = DropshipRules.squad(d.every, d.cap - alive - Dropships.aboard())
			local circles = not drill and threat >= DropshipRules.CIRCLES and elapsed >= nextCircle
			local lane: string?, craft: Model? = nil, nil
			if squad > 0 and squad >= math.min(if early then 2 else 3, d.cap) then
				lane, craft = Dropships.call(squad, threat, circles, nil, if calls == 0 then DropshipRules.FIRST_IN else nil)
			end
			if lane then
				lastShip = elapsed
				calls += 1
				notifyAll(if circles then `Enemy gunship inbound: {lane}. It will circle us!` else string.format(INBOUND[(calls - 1) % #INBOUND + 1], lane), if circles then "Gunship" else "Dropship", if circles then nil else lane)
				-- Reserve the first armor arrival so a late flight cannot mask the bigger opportunity.
				local armorAt = (TankRules.FROM - 1) * RunRules.THREAT_STEP
				if circles and craft and (elapsed + RunRules.EVENTS.Gunship.seconds < armorAt or (elapsed >= armorAt and nextTank > elapsed)) then
					offer("Gunship", craft)
				end
				nextShip = elapsed + squad * d.every
				nextCircle = if circles then elapsed + DropshipRules.CIRCLE_EVERY else nextCircle
			end
		end
		Dropships.tick(waited, add)
		if players > 0 and not drill and elapsed >= nextTank and not Crawler.up() and Tanks.count() < TankRules.most(threat) then
			nextTank = elapsed + TankRules.AGAIN
			local lane, tank = Tanks.call(threat, GameConfig.coopScale(players).health)
			if lane then
				for player in runs do showRun(player) end
				notifyAll(`Enemy tank on the road: {lane}`, "Tank")
				if tank then offer("Armor", tank) end
			end
		end
		Gadgets.tick(waited, squad())
		Grenades.tick(waited)
		if next(runs) == nil and #Ferry.riders() > 0 then -- the last one it waited for is out, or has left the game
			Ferry.leaveIn(FerryRules.CLIMB)
		end
		Ferry.tick(waited)
		local lands, leaves = Ferry.times()
		state:SetAttribute("PickupIn", if lands then math.ceil(lands) else nil)
		state:SetAttribute("PickupLeaves", if leaves then math.ceil(leaves) else nil)
	end
end

local function onLanded(player: Player)
	if runs[player] or beenDown[player] or not DataService.isLoaded(player) then
		return
	end
	runs[player] = RunRules.newRun()
	Perks.clear(player)
	player:SetAttribute("SuitArmor", ArmorRules.most(player))
	if not range then
		TrainingService.event(player, "landed")
		drill = TrainingService.drill(Players:GetPlayers())
	end
	state:SetAttribute("Drill", if drill then true else nil)
	TurretService.arm(player, TrainingRules.loan(player:GetAttribute("Training")))
	if not drill then
		Guardians.arm(player)
		Strikes.arm(player)
		Gadgets.arm(player)
		Grenades.arm(player)
	end
	for member in runs do showRun(member) end
	local running = event
	if running and running.kind ~= "Assault" and not TrainingRules.loan(player:GetAttribute("Training")) then -- came in the middle of it; an assault you stand through from the start
		running.participants[player] = runs[player]
		mark(player, running)
	end
	LoadoutService.refill(player)
	if phase() == "Ship" or phase() == "Deploying" then
		mission += 1
		elapsed = 0
		state:SetAttribute("Phase", "OnPlanet")
		if not drill and not range then
			notifyAll("Hold the beachhead. You can call your ride home after 3 minutes.", "Hold")
		end
		task.spawn(runMission, mission)
	end
end

-- Straight from the ship to a place on the test map, no pod. false: not now.
function PhaseService.practice(player: Player, at: CFrame): boolean
	if not RunService:IsStudio() or not (phase() == "Ship" or range) or not DropService.aboard(player) or not DataService.isLoaded(player) then
		return false
	end
	range = true
	DropService.place(player, at)
	onLanded(player)
	state:SetAttribute("PickupWait", 0) -- calling the ride home just takes you back
	return true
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
local boarding = 0 -- which countdown is running
-- Everyone present is ready, or those who are have waited long enough (`now`): they drop one pod after another.
local function launchIfReady(now: boolean?)
	local ids, going = {}, {}
	for _, p in Players:GetPlayers() do
		table.insert(ids, p.UserId)
		if ready[p.UserId] then
			table.insert(going, p)
		end
	end
	if phase() ~= "Ship" or #going == 0 or not (now or PhaseRules.allReady(ready, ids)) then
		return
	end
	table.clear(ready)
	boarding += 1
	state:SetAttribute("Phase", "Deploying")
	for order, p in going do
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
		Net.fireClient(player, "UINotice", "Your squad is still down there. You can deploy again when they're back.")
	elseif answer == "join" then
		if phase() == "Deploying" then
			Net.fireClient(player, "UINotice", "Launch in progress. Wait for touchdown to join.")
		else
			DropService.deploy(player)
		end
	else
		local first = next(ready) == nil
		ready[player.UserId] = true
		launchIfReady()
		if phase() == "Ship" then
			if first then
				boarding += 1
				task.delay(PhaseRules.BOARDING, function(id: number)
					if id == boarding then
						launchIfReady(true)
					end
				end, boarding)
			end
			notifyAll(`{player.DisplayName} is in a pod. {if first then `Dropping in {PhaseRules.BOARDING} seconds, or when everyone has boarded.` else "Board yours to drop together."}`)
		end
	end
end

local function onSetPaused(player: Player, value: boolean)
	if phase() == "Ship" or paused() == value or (value and not (runs[player] and RunRules.mayPause(#Players:GetPlayers()))) then
		return
	end
	state:SetAttribute("Paused", value)
	RobotSpawner.setPaused(value)
end

function PhaseService:Start()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	RobotSpawner.init()
	Dropships.onLost, Dropships.hooks = onShipLost, hooks
	Tanks.init(hooks)
	Tanks.onLost = onTankLost
	Crawler.onLost = onCrawlerLost
	Crawler.onCore = function(by, at)
		pay(by, "Core", at)
	end
	TurretService.air = Dropships
	Guardians.targets, Strikes.squad = hooks.targets, squad
	Ferry.onBoard, Ferry.onLeave, Ferry.onHome = onBoard, onLeave, bringHome
	DownService.setup(fighting)
	PlasmaCore.onHeld = function(player, core)
		local char = fighting(player)
		if char and not paused() and (char:GetPivot().Position - core.Position).Magnitude < 16 then -- a client can say it held E from anywhere
			resolve(core)
		end
	end
	endMission()

	local function isReady(player: Player): boolean
		return ready[player.UserId] == true
	end
	local doors = DropService.doors()
	task.spawn(function()
		while true do -- asked, not told: people board, land, die and leave in a dozen places
			for index, prompt in doors do
				(prompt.Parent :: Instance):SetAttribute("Holder", DropService.holder(index, isReady))
			end
			task.wait(0.25)
		end
	end)
	for index, prompt in doors do
		prompt.Triggered:Connect(function(player)
			if DropService.choose(player, index, isReady) then
				onDeploy(player)
			else
				Net.fireClient(player, "UINotice", "That pod is taken. Board another one.")
			end
		end)
	end
	Net.on("CallPickup", {}, onCallPickup, 2)
	Net.on("RideDone", {}, function(player)
		if player:GetAttribute("Riding") then
			bringHome(player)
		end
	end, 2)
	Net.on("PlaceTurret", { "Vector3", "number", "string" }, onPlaceTurret, 3)
	Net.on("MoveTurret", { "Instance", "Vector3", "number" }, onMoveTurret, 3)
	Net.on("CallAir", { "string" }, function(player, name)
		if fighting(player) and not paused() and phase() ~= "Ship" and not player:GetAttribute("Reviving") then
			if name == "Air" then
				Guardians.call(player)
			else
				Strikes.call(player, name)
			end
		end
	end, 2)
	Net.on("UseGadget", {}, function(player)
		local char = fighting(player)
		if char and not paused() and phase() ~= "Ship" and not player:GetAttribute("Reviving") then
			Gadgets.use(player, char)
		end
	end, 2)
	Net.on("ThrowGrenade", { "string", "Vector3", "Vector3" }, function(player, kind, from, look)
		local char = fighting(player)
		if char and not paused() and phase() ~= "Ship" and not player:GetAttribute("Reviving") and not Takedown.busy(player) then
			Grenades.throw(player, char, kind, from, look)
		end
	end, 4)
	Net.on("Knife", {}, function(player)
		local char = fighting(player)
		if char and not paused() and phase() ~= "Ship" and not player:GetAttribute("Reviving") then
			Takedown.start(player, char)
		end
	end, 4)
	Net.on("Slash", { "Vector3" }, function(player, look)
		local char = fighting(player)
		if char and player:GetAttribute("Gun") == "SWORD" and not paused() and phase() ~= "Ship" and not player:GetAttribute("Reviving") and not player:GetAttribute("Downed") and not Takedown.busy(player) then
			Sword.cut(player, char, look)
		end
	end, 6)
	Net.on("FireMortar", { "Instance", "Vector3" }, function(player, model, spot)
		if fighting(player) and not paused() and phase() ~= "Ship" then
			TurretService.fire(player, model, spot)
		end
	end, 3)
	Net.on("PickPerk", { "number" }, function(player, i)
		if runs[player] and not paused() then
			Perks.pick(player, i)
		end
	end, 4)
	Net.on("SetPaused", { "boolean" }, onSetPaused, 6)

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
	Players.PlayerAdded:Connect(function(player)
		onSetPaused(player, false) -- somebody else is here now: the mission goes on
		watch(player)
	end)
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
