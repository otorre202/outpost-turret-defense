--!strict
-- Match flow: Tutorial -> Intermission -> Wave -> (Intermission | Defeat).
-- Publishes GameState attributes the clients already read:
--   Phase ("Tutorial" | "Intermission" | "Wave" | "Defeat"), Wave, WaveTimeLeft,
--   OutpostHealth, OutpostMaxHealth, Paused, TutorialActive.
-- "Tutorial" means a new player is waiting to start the tutorial wave; during
-- that fight Phase is "Wave" with TutorialActive = true (the gun only fires in "Wave").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("GameConfig"))
local PhaseRules = require(Shared:WaitForChild("Rules"):WaitForChild("PhaseRules"))
local DropRules = require(Shared:WaitForChild("Rules"):WaitForChild("DropRules"))
local Timing = require(Shared:WaitForChild("Rules"):WaitForChild("Timing"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local DropService = require(script.Parent:WaitForChild("DropService"))

local PhaseService = { Priority = 50 }

local CORE_MAX = 100
local TUTORIAL_ROBOTS = 4
local SPAWN_INTERVAL = 1.3

local state: Folder
local ready: { [number]: boolean } = {}
local run = 0 -- bumped whenever a running wave must stop

-- Pause-aware wait that stops when this run is superseded. Also returns the unpaused time waited.
local function waitRun(seconds: number, myRun: number): (boolean, number)
	return Timing.activeWait(seconds, function()
		return run ~= myRun
	end, function()
		return state:GetAttribute("Paused") == true
	end)
end

local function phase(): string
	return state:GetAttribute("Phase") :: string
end
PhaseService.phase = phase

local function setPhase(p: string)
	state:SetAttribute("Phase", p)
end

local function notifyAll(msg: string)
	Net.fireAll("UINotice", msg)
end

local function present(): { Player }
	return Players:GetPlayers()
end

local function presentIds(): { number }
	local ids = {}
	for _, p in present() do
		table.insert(ids, p.UserId)
	end
	return ids
end

local function allLoaded(): boolean
	for _, p in present() do
		if not DataService.isLoaded(p) then
			return false
		end
	end
	return true
end

-- The host is the longest-present player; their RunWave sets the run in co-op.
local function host(): Player?
	return present()[1]
end

-- Between waves: Tutorial if anyone present still needs it, else Intermission at the host's wave.
local function settleIdle()
	local p = phase()
	if p ~= "Intermission" and p ~= "Tutorial" then
		return
	end
	local needsTutorial = false
	for _, player in present() do
		local d = DataService.get(player)
		if d and not d.TutorialDone then
			needsTutorial = true
		end
	end
	local h = host()
	local hd = h and DataService.get(h)
	state:SetAttribute("Wave", if hd then hd.RunWave else 0)
	setPhase(if needsTutorial then "Tutorial" else "Intermission")
end

-- Stop whatever is running and go back to waiting, at the last wave survived.
local function standDown()
	run += 1
	table.clear(ready)
	RobotSpawner.clear()
	state:SetAttribute("Paused", false)
	state:SetAttribute("TutorialActive", false)
	state:SetAttribute("WaveTimeLeft", 0)
	state:SetAttribute("OutpostHealth", CORE_MAX)
	setPhase("Intermission")
	settleIdle()
end

local function aboardMap(): { [number]: boolean }
	local aboard: { [number]: boolean } = {}
	for _, p in present() do
		aboard[p.UserId] = DropService.aboard(p)
	end
	return aboard
end

-- Nobody left on the planet: the wave is called off, or it would beat an empty outpost.
local function callOffIfAbandoned()
	local ids = presentIds()
	if phase() == "Wave" and #ids > 0 and PhaseRules.deployMode(aboardMap(), ids) == "gather" then
		standDown()
		notifyAll("You're back aboard the Long Watch. Press Deploy to try the wave again.")
	end
end

local function defeat()
	run += 1
	RobotSpawner.clear()
	state:SetAttribute("OutpostHealth", 0)
	state:SetAttribute("WaveTimeLeft", 0)
	state:SetAttribute("TutorialActive", false)
	state:SetAttribute("Paused", false)
	setPhase("Defeat")
	for _, player in present() do
		DataService.setRunWave(player, 0) -- only the run resets; everything owned is kept
	end
	notifyAll("Outpost lost. Final wave: " .. tostring(state:GetAttribute("Wave")))
end

local function onCoreHit(dmg: number)
	if phase() ~= "Wave" then
		return
	end
	local rulesPhase = if state:GetAttribute("TutorialActive") then "Tutorial" else "Wave"
	local health = PhaseRules.applyCoreDamage(rulesPhase, state:GetAttribute("OutpostHealth") :: number, dmg)
	state:SetAttribute("OutpostHealth", health)
	if health <= 0 then
		defeat()
	end
end

local function onDied(killer: Player?)
	if not killer or not killer.Parent then
		return
	end
	local reward = GameConfig.KILL_REWARD.Trooper
	DataService.addPoints(killer, reward)
	DataService.addXP(killer, 10)
	Net.fireClient(killer, "PointsGained", reward, "Kill")
end

local hooks = { onDied = onDied, onCoreHit = onCoreHit }

local function refillHealth(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = humanoid.MaxHealth
	end
end

local function waveSurvived(n: number)
	local m = GameConfig.milestone(n)
	local reward = GameConfig.waveSurviveReward(n) + m.bonusPoints
	for _, player in present() do
		DataService.addPoints(player, reward)
		DataService.setRunWave(player, n)
		DataService.addXP(player, 20 + 5 * n) -- (placeholder XP)
		refillHealth(player)
		if m.ammoRefill then
			player:SetAttribute("CurrentAmmo", player:GetAttribute("MaxAmmo"))
		end
	end
	state:SetAttribute("WaveTimeLeft", 0)
	setPhase("Intermission")
	local extra = if m.bonusPoints > 0 then ` (milestone bonus +{m.bonusPoints}, ammo refilled)` else ""
	notifyAll(`Wave {n} survived! +{reward} points{extra}. Press Start Wave when ready.`)
end

local function tutorialDone()
	for _, player in present() do
		DataService.update(player, function(d)
			d.TutorialDone = true
		end)
	end
	state:SetAttribute("TutorialActive", false)
	state:SetAttribute("OutpostHealth", CORE_MAX)
	setPhase("Intermission")
	settleIdle()
	notifyAll("Tutorial complete! Buy upgrades, then press Start Wave.")
end

local function runTutorial(myRun: number)
	state:SetAttribute("TutorialActive", true)
	state:SetAttribute("Wave", 0)
	state:SetAttribute("WaveTimeLeft", 0)
	setPhase("Wave")
	notifyAll("Tutorial wave: hold the outpost!")
	for i = 1, TUTORIAL_ROBOTS do
		local nodes = RobotSpawner.routeFor(i)
		if not nodes then
			break
		end
		RobotSpawner.spawn(nodes, 1, 1, hooks)
		if not waitRun(SPAWN_INTERVAL, myRun) or run ~= myRun then
			return
		end
	end
	while run == myRun and RobotSpawner.aliveCount() > 0 do
		waitRun(0.2, myRun)
	end
	if run == myRun then
		tutorialDone()
	end
end

local function runWave(n: number, myRun: number)
	local players = #present()
	local scale = GameConfig.coopScale(players)
	local total = PhaseRules.robotCount(n, players)
	local duration = GameConfig.waveDuration(n)
	state:SetAttribute("TutorialActive", false)
	state:SetAttribute("Wave", n)
	state:SetAttribute("WaveTimeLeft", duration)
	setPhase("Wave")
	notifyAll(`Wave {n} incoming!`)

	local elapsed, spawned, nextSpawn = 0, 0, 0
	local STEP = 0.1
	while run == myRun do
		if spawned < total and elapsed >= nextSpawn and PhaseRules.spawnDue(elapsed, n) then
			spawned += 1
			local nodes = RobotSpawner.routeFor(spawned)
			if nodes then
				RobotSpawner.spawn(nodes, n, scale.health, hooks)
			end
			nextSpawn = elapsed + SPAWN_INTERVAL
		end
		local spawningOver = spawned >= total or not PhaseRules.spawnDue(elapsed, n)
		if spawningOver and RobotSpawner.aliveCount() == 0 then
			break -- everything that will spawn is dead: the wave ends early
		end
		if PhaseRules.retreatDue(elapsed, n) then
			RobotSpawner.retreatAll()
			break
		end
		local running, waited = waitRun(STEP, myRun)
		if not running then
			return
		end
		elapsed += waited
		state:SetAttribute("WaveTimeLeft", math.max(0, math.ceil(duration - elapsed)))
	end
	if run == myRun and phase() == "Wave" then
		waveSurvived(n)
	end
end

local function begin()
	table.clear(ready)
	run += 1
	local myRun = run
	if phase() == "Tutorial" then
		task.spawn(runTutorial, myRun)
	else
		task.spawn(runWave, (state:GetAttribute("Wave") :: number) + 1, myRun)
	end
end

local function tryBegin()
	if PhaseRules.canStart(phase(), state:GetAttribute("Paused") == true) and PhaseRules.allReady(ready, presentIds()) and DropService.allLanded() then
		begin()
	end
end

-- Start the wave once everyone is on the ground (or the drop time limit passes; tryBegin
-- re-checks every condition).
local function beginWhenLanded()
	local myRun = run
	task.spawn(function()
		local deadline = os.clock() + DropRules.MAX_WAIT + 2
		while run == myRun and not DropService.allLanded() and os.clock() < deadline do
			task.wait(0.25)
		end
		if run == myRun then
			tryBegin()
		end
	end)
end

-- Everyone present is ready: whoever is still aboard drops, one pod after another, then the wave starts.
local function launchIfReady()
	if PhaseRules.canStart(phase(), state:GetAttribute("Paused") == true) and PhaseRules.allReady(ready, presentIds()) then
		local pods = 0
		for _, p in present() do
			if DropService.aboard(p) then
				pods += 1
				task.delay(DropRules.launchDelay(pods, math.random()), DropService.deploy, p)
			end
		end
		beginWhenLanded()
	end
end

-- The Start button reads "Deploy" while the player is aboard the Long Watch.
local function onDeploy(player: Player)
	if not DataService.isLoaded(player) then
		Net.fireClient(player, "UINotice", "Loading your save, try again in a moment.")
		return
	end
	local ids = presentIds()
	local betweenWaves = PhaseRules.canStart(phase(), false)
	if betweenWaves and PhaseRules.allReady(ready, ids) then
		return -- the pods are already launching; a second press must not jump the queue
	end
	if betweenWaves then
		ready[player.UserId] = true -- pressing Deploy counts as ready for the next wave
	end
	if PhaseRules.deployMode(aboardMap(), ids) == "now" or not betweenWaves then
		DropService.deploy(player) -- join the partner on the planet
		beginWhenLanded()
	elseif PhaseRules.allReady(ready, ids) then
		launchIfReady()
	else
		local n = 0
		for _, id in ids do
			if ready[id] then
				n += 1
			end
		end
		notifyAll(`{player.DisplayName} is ready to deploy ({n}/{#ids}). Waiting for everyone to press Deploy.`)
	end
end

local function onStartWave(player: Player)
	local p = phase()
	if p == "Defeat" then
		Net.fireClient(player, "UINotice", "Restart the run first.")
		return
	elseif state:GetAttribute("Paused") then
		Net.fireClient(player, "UINotice", "Resume the match before starting a wave.")
		return
	elseif DropService.aboard(player) then
		onDeploy(player)
		return
	elseif not PhaseRules.canStart(p, false) then
		Net.fireClient(player, "UINotice", "Wait for the current wave to end.")
		return
	elseif not allLoaded() then
		Net.fireClient(player, "UINotice", "Loading saves, try again in a moment.")
		return
	elseif not DropService.allLanded() then
		Net.fireClient(player, "UINotice", "Waiting for everyone to land.")
		return
	end
	ready[player.UserId] = true
	local ids = presentIds()
	if PhaseRules.allReady(ready, ids) then
		begin()
	else
		local n = 0
		for _, id in ids do
			if ready[id] then
				n += 1
			end
		end
		notifyAll(`{player.DisplayName} is ready ({n}/{#ids}). Waiting for everyone to press Start.`)
	end
end

local function onSetPaused(_player: Player, paused: boolean)
	if phase() == "Defeat" or state:GetAttribute("Paused") == paused then
		return
	end
	state:SetAttribute("Paused", paused)
	RobotSpawner.setPaused(paused)
	notifyAll(if paused then "Match paused" else "Match resumed")
	if not paused then
		launchIfReady()
	end
end

local function onRestartRun(_player: Player)
	if phase() ~= "Defeat" then
		return
	end
	standDown() -- defeat already set everyone's run back to wave 0
	for _, player in present() do
		DropService.returnToShip(player) -- "Play again": back aboard the Long Watch
	end
	notifyAll("Back aboard the Long Watch. Press Deploy when ready.")
end

function PhaseService:Start()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	RobotSpawner.init()
	state:SetAttribute("OutpostMaxHealth", CORE_MAX)
	state:SetAttribute("OutpostHealth", CORE_MAX)
	state:SetAttribute("Wave", 0)
	state:SetAttribute("WaveTimeLeft", 0)
	state:SetAttribute("Paused", false)
	state:SetAttribute("TutorialActive", false)
	setPhase("Intermission")

	Net.on("StartWave", {}, onStartWave, 2)
	Net.on("SetPaused", { "boolean" }, onSetPaused, 2)
	Net.on("RestartRun", {}, onRestartRun, 1)

	DataService.onLoaded:Connect(function()
		settleIdle()
	end)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Aboard"):Connect(function()
			if DropService.aboard(player) then
				ready[player.UserId] = nil -- they press Deploy again
				callOffIfAbandoned()
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in present() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		ready[player.UserId] = nil
		task.defer(function() -- after the player is gone from GetPlayers()
			if #present() == 0 then
				standDown()
				return
			end
			settleIdle()
			callOffIfAbandoned() -- the one who left may have been the last on the ground
			launchIfReady() -- the remaining players may all be ready now, aboard or landed (Review Focus 5)
		end)
	end)
end

return PhaseService
