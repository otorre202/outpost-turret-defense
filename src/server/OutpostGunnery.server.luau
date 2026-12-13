local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local state = ReplicatedStorage:WaitForChild("GameState")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireGun = remotes:WaitForChild("FireGun")
local ReloadGun = remotes:WaitForChild("ReloadGun")

local turret = Workspace:WaitForChild("Turret5")
local turretSeat = turret:WaitForChild("TurretSeat")
local activeRobots = Workspace:WaitForChild("ActiveRobots")
local tracerShot = turret:WaitForChild("TracerShot")

local lastFireTime = 0
local reloading = false

-- The player never walks up and manually sits: they ARE the gun the moment
-- they spawn. Teleport to the seat, let one frame pass so the Sit doesn't
-- fight the character's spawn CFrame, then weld them in. Jump is stripped so
-- the default "press space to hop out of a seat" can't eject them -- the
-- only actions available are the HUD buttons and firing/reloading the gun.
local function seatPlayer(character)
	local humanoid = character:WaitForChild("Humanoid")
	local root = character:WaitForChild("HumanoidRootPart")
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	root.CFrame = turretSeat.CFrame + Vector3.new(0, 3, 0)
	task.wait()
	if humanoid.Health > 0 and humanoid.Parent then
		turretSeat:Sit(humanoid)
	end
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(seatPlayer)
	if player.Character then seatPlayer(player.Character) end
end
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end
Players.PlayerAdded:Connect(onPlayerAdded)

-- Laser rounds are true projectiles, not instant hitscan: they travel at a
-- finite speed and arc under a (gentler-than-real) gravity, and hit detection
-- re-raycasts against wherever enemies actually ARE at each step in real time
-- -- not a single raycast frozen at the moment of firing. That's what makes
-- leading moving targets actually matter, the way it would with a real gun.
-- Attack lanes on this map put enemies 450-550+ studs from the turret at the
-- moment they spawn (the far end of their route), so the projectile needs
-- real range: the old 180 studs/sec * 2.5s max flight time topped out around
-- 450 studs -- most shots were simply expiring mid-air before reaching
-- anything, which looked exactly like "enemies aren't taking damage" even
-- though the hit detection itself was fine. Gravity is kept low enough that
-- the arc is still visible and still requires leading a moving target at
-- range, without becoming a lobbed mortar that falls short at distance.
local PROJECTILE_SPEED = 550
local PROJECTILE_GRAVITY = 6
local PROJECTILE_MAX_FLIGHT_TIME = 3
local PROJECTILE_STEP = 1 / 30

local function findHumanoid(hitPart)
	if not hitPart:IsDescendantOf(activeRobots) then return nil end
	-- Robots use nested Models for limbs (UpperTorso, etc. are Models too),
	-- so walk up to the direct child of ActiveRobots -- the top-level robot --
	-- rather than stopping at the nearest ancestor Model.
	local inst = hitPart
	while inst and inst.Parent ~= activeRobots do
		inst = inst.Parent
	end
	return inst and inst:FindFirstChildOfClass("Humanoid")
end

FireGun.OnServerEvent:Connect(function(player, direction)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.SeatPart ~= turretSeat then return end
	if reloading then return end
	if typeof(direction) ~= "Vector3" or direction.Magnitude < 0.5 then return end
	direction = direction.Unit

	local fireRateLevel = state:GetAttribute("FireRateLevel") or 0
	local cooldown = GunneryConfig.GetFireCooldown(fireRateLevel)
	local now = time()
	if now - lastFireTime < cooldown then return end

	local currentAmmo = turret:GetAttribute("CurrentAmmo") or 0
	if currentAmmo <= 0 then return end

	lastFireTime = now
	turret:SetAttribute("CurrentAmmo", currentAmmo - 1)

	local origin = turretSeat.Position + Vector3.new(0, 2.5, 0)
	local velocity = direction * PROJECTILE_SPEED
	tracerShot:FireAllClients(origin, velocity, PROJECTILE_GRAVITY)

	local damage = GunneryConfig.GetDamage(state:GetAttribute("DamageLevel") or 0)
	task.spawn(function()
		local shotRayParams = RaycastParams.new()
		shotRayParams.FilterType = Enum.RaycastFilterType.Exclude
		shotRayParams.FilterDescendantsInstances = {turret, character}

		local pos = origin
		local vel = velocity
		local t = 0
		while t < PROJECTILE_MAX_FLIGHT_TIME do
			local dt = PROJECTILE_STEP
			local nextVel = vel - Vector3.new(0, PROJECTILE_GRAVITY * dt, 0)
			local nextPos = pos + vel * dt
			local result = Workspace:Raycast(pos, nextPos - pos, shotRayParams)
			if result then
				local targetHumanoid = findHumanoid(result.Instance)
				if targetHumanoid and targetHumanoid.Health > 0 then
					targetHumanoid:TakeDamage(damage)
				end
				return
			end
			pos, vel = nextPos, nextVel
			t += dt
			task.wait(dt)
		end
	end)
end)

ReloadGun.OnServerEvent:Connect(function(player)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.SeatPart ~= turretSeat then return end
	if reloading then return end
	local currentAmmo = turret:GetAttribute("CurrentAmmo") or 0
	local maxAmmo = turret:GetAttribute("MaxAmmo") or 0
	if currentAmmo >= maxAmmo then return end

	reloading = true
	turret:SetAttribute("Reloading", true)
	local reloadLevel = state:GetAttribute("ReloadLevel") or 0
	task.delay(GunneryConfig.GetReloadTime(reloadLevel), function()
		turret:SetAttribute("CurrentAmmo", turret:GetAttribute("MaxAmmo"))
		turret:SetAttribute("Reloading", false)
		reloading = false
	end)
end)
