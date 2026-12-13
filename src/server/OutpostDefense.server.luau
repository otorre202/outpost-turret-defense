local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio"))
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local clips = ReplicatedStorage:WaitForChild("AgentAudio")
local state = ReplicatedStorage:WaitForChild("GameState")
local defaults = state:WaitForChild("PlayerDefaults")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local notice = remotes:WaitForChild("UINotice")
local pointsGained = remotes:WaitForChild("PointsGained")
local hitConfirmed = remotes:WaitForChild("HitConfirmed")
local enemyDamaged = remotes:WaitForChild("EnemyDamaged")
local arena = workspace:WaitForChild("OutpostArena")
local routesFolder = arena:WaitForChild("AttackRoutes")
local template = ServerStorage:WaitForChild("OutpostRobotTemplate")
local turret = workspace:WaitForChild("Turret5")
local activeFolder = Instance.new("Folder")
activeFolder.Name = "ActiveRobots"
activeFolder.Parent = workspace

-- Persistence: the run (wave reached, outpost health, upgrade levels) and each
-- player's salvage/points survive a server restart so progress can be resumed.
local worldStore = DataStoreService:GetDataStore("OutpostWorldState_v1")
local playerStore = DataStoreService:GetDataStore("OutpostPlayerState_v1")
local WORLD_KEY = "world"

local savedWorld = nil
do
	local ok, result = pcall(function() return worldStore:GetAsync(WORLD_KEY) end)
	if ok and type(result) == "table" and result.Phase ~= "Defeat" then
		savedWorld = result
	end
end

local function saveWorld()
	local data = {
		Wave = state:GetAttribute("Wave") or 0,
		OutpostHealth = state:GetAttribute("OutpostHealth") or 100,
		Phase = state:GetAttribute("Phase"),
		DamageLevel = state:GetAttribute("DamageLevel") or 0,
		DamageCost = state:GetAttribute("DamageCost") or 100,
		FireRateLevel = state:GetAttribute("FireRateLevel") or 0,
		FireRateCost = state:GetAttribute("FireRateCost") or 100,
		AmmoLevel = state:GetAttribute("AmmoLevel") or 0,
		AmmoCost = state:GetAttribute("AmmoCost") or 80,
		ReloadLevel = state:GetAttribute("ReloadLevel") or 0,
		ReloadCost = state:GetAttribute("ReloadCost") or 80,
	}
	pcall(function() worldStore:SetAsync(WORLD_KEY, data) end)
end

local function savePlayer(player)
	local data = {
		Salvage = player:GetAttribute("Salvage") or 0,
		Points = player:GetAttribute("Points") or 0,
	}
	pcall(function() playerStore:SetAsync("player_" .. player.UserId, data) end)
end

local routes = {}
for _, route in ipairs(routesFolder:GetChildren()) do
    local index = route:GetAttribute("EntryIndex")
    if index then
        local nodes = {}
        for _, node in ipairs(route:GetChildren()) do
            if node:IsA("BasePart") and node:GetAttribute("RouteIndex") then
                table.insert(nodes, node)
            end
        end
        table.sort(nodes, function(a, b) return a:GetAttribute("RouteIndex") < b:GetAttribute("RouteIndex") end)
        if #nodes > 0 then routes[index] = nodes end
    end
end
local routeIndexes = {}
for index in pairs(routes) do table.insert(routeIndexes, index) end
table.sort(routeIndexes)

local function initializePlayer(player)
    for name, value in pairs(defaults:GetAttributes()) do
        player:SetAttribute(name, value)
    end
    local ok, result = pcall(function() return playerStore:GetAsync("player_" .. player.UserId) end)
    if ok and type(result) == "table" then
        if type(result.Salvage) == "number" then player:SetAttribute("Salvage", result.Salvage) end
        if type(result.Points) == "number" then player:SetAttribute("Points", result.Points) end
    end
end
Players.PlayerAdded:Connect(initializePlayer)
for _, player in ipairs(Players:GetPlayers()) do initializePlayer(player) end
Players.PlayerRemoving:Connect(function(player) savePlayer(player) end)

local function broadcast(message)
    notice:FireAllClients(message)
end
local function award(amount)
    for _, player in ipairs(Players:GetPlayers()) do
        player:SetAttribute("Salvage", (player:GetAttribute("Salvage") or 0) + amount)
    end
end
local function currentGunner()
    local ref = turret:FindFirstChild("Gunnable_DriverSeatRef")
    local seat = ref and ref.Value
    local humanoid = seat and seat.Occupant
    return humanoid and Players:GetPlayerFromCharacter(humanoid.Parent) or nil
end
local function addPoints(player, amount, kind)
    if not player or not player.Parent then return end
    player:SetAttribute("Points", (player:GetAttribute("Points") or 0) + amount)
    pointsGained:FireClient(player, amount, kind)
end

-- Real turret-mount upgrades: shared across the mount (not per player), paid
-- for out of whichever player's salvage pressed the button, only between waves.
local function purchaseUpgrade(player, levelAttr, costAttr, baseCost)
    if state:GetAttribute("Phase") ~= "Intermission" then
        notice:FireClient(player, "Upgrades are only available between waves.")
        return
    end
    local level = state:GetAttribute(levelAttr) or 0
    if level >= GunneryConfig.MaxLevel then
        notice:FireClient(player, "That upgrade is already maxed out.")
        return
    end
    local cost = state:GetAttribute(costAttr) or baseCost
    local salvage = player:GetAttribute("Salvage") or 0
    if salvage < cost then
        notice:FireClient(player, "Not enough salvage.")
        return
    end
    player:SetAttribute("Salvage", salvage - cost)
    state:SetAttribute(levelAttr, level + 1)
    state:SetAttribute(costAttr, GunneryConfig.NextCost(cost))
end
remotes:WaitForChild("UpgradeDamage").OnServerEvent:Connect(function(player)
    purchaseUpgrade(player, "DamageLevel", "DamageCost", 100)
end)
remotes:WaitForChild("UpgradeFireRate").OnServerEvent:Connect(function(player)
    purchaseUpgrade(player, "FireRateLevel", "FireRateCost", 100)
end)
remotes:WaitForChild("UpgradeAmmo").OnServerEvent:Connect(function(player)
    purchaseUpgrade(player, "AmmoLevel", "AmmoCost", 80)
end)
remotes:WaitForChild("UpgradeReloadSpeed").OnServerEvent:Connect(function(player)
    purchaseUpgrade(player, "ReloadLevel", "ReloadCost", 80)
end)

state:SetAttribute("OutpostMaxHealth", 100)
state:SetAttribute("OutpostHealth", (savedWorld and savedWorld.OutpostHealth) or 100)
state:SetAttribute("Wave", (savedWorld and savedWorld.Wave) or 0)
state:SetAttribute("Phase", "Intermission")
state:SetAttribute("DamageLevel", (savedWorld and savedWorld.DamageLevel) or 0)
state:SetAttribute("DamageCost", (savedWorld and savedWorld.DamageCost) or 100)
state:SetAttribute("FireRateLevel", (savedWorld and savedWorld.FireRateLevel) or 0)
state:SetAttribute("FireRateCost", (savedWorld and savedWorld.FireRateCost) or 100)
state:SetAttribute("AmmoLevel", (savedWorld and savedWorld.AmmoLevel) or 0)
state:SetAttribute("AmmoCost", (savedWorld and savedWorld.AmmoCost) or 80)
state:SetAttribute("ReloadLevel", (savedWorld and savedWorld.ReloadLevel) or 0)
state:SetAttribute("ReloadCost", (savedWorld and savedWorld.ReloadCost) or 80)

turret:SetAttribute("MaxAmmo", GunneryConfig.GetMaxAmmo(state:GetAttribute("AmmoLevel") or 0))
turret:SetAttribute("CurrentAmmo", turret:GetAttribute("MaxAmmo"))
state:GetAttributeChangedSignal("AmmoLevel"):Connect(function()
    local newMax = GunneryConfig.GetMaxAmmo(state:GetAttribute("AmmoLevel") or 0)
    local oldMax = turret:GetAttribute("MaxAmmo") or newMax
    local delta = newMax - oldMax
    turret:SetAttribute("MaxAmmo", newMax)
    turret:SetAttribute("CurrentAmmo", math.min(newMax, (turret:GetAttribute("CurrentAmmo") or 0) + delta))
end)

local alive = 0
local finished = false
local startRequested = false
local generation = 0
local frozen = {}
state:SetAttribute("Paused", false)
local function setRobotFrozen(robot, shouldFreeze)
    local humanoid = robot:FindFirstChildOfClass("Humanoid")
    local root = robot:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root then return end
    if shouldFreeze and not frozen[robot] then
        local data = {anchored = root.Anchored, speed = humanoid.WalkSpeed, tracks = {}}
        for _, track in ipairs(humanoid:GetPlayingAnimationTracks()) do
            data.tracks[track] = track.Speed
            track:AdjustSpeed(0)
        end
        data.shield = Instance.new("ForceField")
        data.shield.Visible = false
        data.shield.Parent = robot
        frozen[robot] = data
        humanoid.WalkSpeed = 0
        root.Anchored = true
    elseif not shouldFreeze and frozen[robot] then
        local data = frozen[robot]
        frozen[robot] = nil
        if data.shield then data.shield:Destroy() end
        root.Anchored = data.anchored
        humanoid.WalkSpeed = data.speed
        for track, speed in pairs(data.tracks) do pcall(function() track:AdjustSpeed(speed) end) end
    end
end
local function activeWait(seconds, run)
    local left = seconds
    while left > 0 do
        if finished or generation ~= run then return false end
        local step = math.min(0.1, left)
        task.wait(step)
        if not state:GetAttribute("Paused") then left -= step end
    end
    while state:GetAttribute("Paused") and not finished and generation == run do task.wait(0.1) end
    return not finished and generation == run
end
remotes:WaitForChild("SetPaused").OnServerEvent:Connect(function(player, paused)
    if typeof(paused) ~= "boolean" or finished or state:GetAttribute("Phase") == "Defeat" then return end
    if state:GetAttribute("Paused") == paused then return end
    state:SetAttribute("Paused", paused)
    for _, robot in ipairs(activeFolder:GetChildren()) do setRobotFrozen(robot, paused) end
    broadcast(paused and "Match paused" or "Match resumed")
    if paused then saveWorld() end
end)
remotes:WaitForChild("StartWave").OnServerEvent:Connect(function(player)
    if finished then notice:FireClient(player, "Restart the run first."); return end
    if state:GetAttribute("Paused") then notice:FireClient(player, "Resume the match before starting a wave."); return end
    if state:GetAttribute("Phase") ~= "Intermission" or startRequested then notice:FireClient(player, "Wait for the current wave to end."); return end
    startRequested = true
end)
remotes:WaitForChild("RestartRun").OnServerEvent:Connect(function(player)
    if not finished or state:GetAttribute("Phase") ~= "Defeat" then return end
    generation += 1
    alive = 0
    startRequested = false
    state:SetAttribute("Paused", false)
    state:SetAttribute("Wave", 0)
    state:SetAttribute("OutpostHealth", state:GetAttribute("OutpostMaxHealth") or 100)
    state:SetAttribute("DamageLevel", 0)
    state:SetAttribute("DamageCost", 100)
    state:SetAttribute("FireRateLevel", 0)
    state:SetAttribute("FireRateCost", 100)
    state:SetAttribute("AmmoLevel", 0)
    state:SetAttribute("AmmoCost", 80)
    state:SetAttribute("ReloadLevel", 0)
    state:SetAttribute("ReloadCost", 80)
    for _, participant in ipairs(Players:GetPlayers()) do initializePlayer(participant) end
    finished = false
    state:SetAttribute("Phase", "Intermission")
    broadcast("Press Start Wave when ready.")
    -- defeat() explicitly stands the player up (seat.Occupant.Sit = false), and
    -- until now nothing ever sat them back down -- SeatPart was left nil after
    -- a restart, silently breaking aim/fire until someone manually re-seated
    -- them. Re-seat everyone currently in the game the same way the initial
    -- spawn does.
    for _, participant in ipairs(Players:GetPlayers()) do
        local character = participant.Character
        local participantHumanoid = character and character:FindFirstChildOfClass("Humanoid")
        if participantHumanoid and participantHumanoid.Health > 0 then
            turret:FindFirstChild("TurretSeat"):Sit(participantHumanoid)
        end
    end
    saveWorld()
end)
local function defeat()
    if finished then return end
    finished = true
    state:SetAttribute("OutpostHealth", 0)
    state:SetAttribute("Phase", "Defeat")
    state:SetAttribute("NextWaveSeconds", 0)
    broadcast("Outpost lost. Final wave: " .. tostring(state:GetAttribute("Wave")))
    local seatRef = turret:FindFirstChild("Gunnable_DriverSeatRef")
    local seat = seatRef and seatRef.Value
    if seat and seat.Occupant then seat.Occupant.Sit = false end
    for _, robot in ipairs(activeFolder:GetChildren()) do robot:Destroy() end
    saveWorld()
end

local function spawnRobot(nodes, wave)
    local robot = template:Clone()
    local humanoid = robot:FindFirstChildOfClass("Humanoid")
    if not humanoid then robot:Destroy(); return end
    humanoid.MaxHealth = 70 + math.max(0, wave - 1) * 12
    humanoid.Health = humanoid.MaxHealth
    humanoid.WalkSpeed = 10
    for _, part in ipairs(robot:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            local modifier = Instance.new("PathfindingModifier")
            modifier.PassThrough = true
            modifier.Parent = part
        end
    end
    local pivot = robot:GetPivot()
    local box, size = robot:GetBoundingBox()
    local bottomOffset = pivot.Position.Y - (box.Position.Y - size.Y / 2)
    local pos = nodes[1].Position + Vector3.new(0, bottomOffset + 0.25, 0)
    robot:PivotTo(CFrame.new(pos) * (pivot - pivot.Position))
    robot.Parent = activeFolder
    local root = robot:FindFirstChild("HumanoidRootPart")
    if root then pcall(function() root:SetNetworkOwner(nil) end) end
    alive += 1
    local counted = false
    local function removeAlive()
        if counted then return end
        counted = true
        alive = math.max(0, alive - 1)
    end
    local previousHealth = humanoid.Health
    local lastGunner = nil
    humanoid.HealthChanged:Connect(function(health)
        if health < previousHealth and not finished then
            lastGunner = currentGunner() or lastGunner
            addPoints(lastGunner, 10, "Hit")
            if lastGunner and lastGunner.Parent then
                hitConfirmed:FireClient(lastGunner)
                enemyDamaged:FireClient(lastGunner, robot.Name, math.max(0, health), humanoid.MaxHealth, previousHealth - health)
            end
            local hit = clips:FindFirstChild("EnemyHit")
            if hit then GameAudio.play(hit, {at = root or robot, cooldown = 0.05}) end
        end
        previousHealth = health
    end)
    humanoid.Died:Connect(function()
        if not counted then
            removeAlive()
            addPoints(lastGunner or currentGunner(), 100, "Kill")
            award(25)
            local clip = clips:FindFirstChild("RobotBurst")
            if clip then GameAudio.play(clip, {at = root or robot}) end
            local run = generation
            task.spawn(function() if activeWait(2, run) and robot.Parent then robot:Destroy() end end)
        end
    end)
    robot.Destroying:Connect(function() frozen[robot] = nil; removeAlive() end)
    local run = generation
    task.spawn(function()
        for i = 2, #nodes do
            local node = nodes[i]
            while robot.Parent and humanoid.Health > 0 and not finished do
                if not activeWait(0.1, run) then return end
                local currentRoot = robot:FindFirstChild("HumanoidRootPart")
                if not currentRoot then break end
                local delta = currentRoot.Position - node.Position
                if Vector3.new(delta.X, 0, delta.Z).Magnitude < 4 then break end
                humanoid:MoveTo(node.Position)
                if not activeWait(0.3, run) then return end
            end
            if not robot.Parent or humanoid.Health <= 0 or finished then return end
        end
        while robot.Parent and humanoid.Health > 0 and not finished do
            if not activeWait(0.1, run) then return end
            local animate = robot:FindFirstChild("Animate")
            local play = animate and animate:FindFirstChild("Play")
            if play and play:IsA("BindableFunction") then task.spawn(function() pcall(function() play:Invoke("punch") end) end) end
            if not activeWait(0.2, run) then return end
            if not robot.Parent or humanoid.Health <= 0 or finished then return end
            local health = math.max(0, (state:GetAttribute("OutpostHealth") or 0) - 5)
            state:SetAttribute("OutpostHealth", health)
            if health <= 0 then defeat(); return end
            if not activeWait(1.3, run) then return end
        end
    end)
end

task.spawn(function()
    if #routeIndexes == 0 then warn("[OutpostDefense] No attack routes") return end
    while true do
        while finished or not startRequested or state:GetAttribute("Paused") do task.wait(0.1) end
        startRequested = false
        local run = generation
        state:SetAttribute("NextWaveSeconds", 0)
        local wave = (state:GetAttribute("Wave") or 0) + 1
        state:SetAttribute("Wave", wave)
        state:SetAttribute("Phase", "Wave")
        broadcast("Wave " .. wave .. " incoming!")
        local count = math.min(5 + wave * 2, 28)
        for i = 1, count do
            if not activeWait(0.01, run) then break end
            local index = routeIndexes[(i - 1) % #routeIndexes + 1]
            spawnRobot(routes[index], wave)
            if not activeWait(1.3, run) then break end
        end
        while alive > 0 and not finished and generation == run do task.wait(0.1) end
        if not finished and generation == run and activeWait(0.01, run) then
            local reward = 40 + wave * 10
            award(reward)
            state:SetAttribute("Phase", "Intermission")
            broadcast("Wave cleared! +" .. reward .. " salvage. Press Start Wave when ready.")
            saveWorld()
        end
    end
end)

game:BindToClose(function()
    saveWorld()
    for _, player in ipairs(Players:GetPlayers()) do savePlayer(player) end
end)
