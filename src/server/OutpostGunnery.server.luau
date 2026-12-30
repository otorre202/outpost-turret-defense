--!strict
-- OutpostGunnery — server side of every gun (Arsenal); LoadoutService knows which one is in whose hands.
--  * every player spawns holding a PlasmaMG tool (auto-equipped); each client dresses it as the gun in hand (HeldGun)
--  * the tool's gun parts are Motor6D-rigged (GunRig) and joined to the
--    character's UpperTorso (GunGrip); every client poses the hands on it
--    (GunHold.client for other players, GunClient for your own view)
--  * firing is server-authoritative: origin = the shooter's eye, true
--    projectile flight with per-step raycasts, per-player ammo/cooldown/reload
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Shots = require(Shared:WaitForChild("Shots"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local SpreadRules = require(Shared:WaitForChild("Rules"):WaitForChild("SpreadRules"))
local GunRules = require(Shared.Rules:WaitForChild("GunRules"))
local ReloadTakes = require(Shared.Rules:WaitForChild("ReloadTakes"))
local MoveRules = require(Shared.Rules:WaitForChild("MoveRules"))
local TankRules = require(Shared.Rules:WaitForChild("TankRules"))
local Services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local LoadoutService = require(Services:WaitForChild("LoadoutService"))
local RobotSpawner = require(Services:WaitForChild("RobotSpawner"))
local Dropships = require(Services:WaitForChild("Dropships"))
local Tanks = require(Services:WaitForChild("Tanks"))
local Perks = require(Services:WaitForChild("Perks"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireGun = remotes:WaitForChild("FireGun") :: RemoteEvent
local ReloadGun = remotes:WaitForChild("ReloadGun") :: RemoteEvent
local activeRobots = Workspace:WaitForChild("ActiveRobots")

-- Shot visuals: (shooter, origin, velocity, gravity) to every client (OutpostSound flies the bolt).
local tracerShot = remotes:FindFirstChild("TracerShot") :: RemoteEvent?
if not tracerShot then
	local r = Instance.new("RemoteEvent")
	r.Name = "TracerShot"
	r.Parent = remotes
	tracerShot = r
end
local TracerShot = tracerShot :: RemoteEvent

local TOOL_NAME = "PlasmaMG"
local toolTemplate = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild(TOOL_NAME) :: Tool

-- Projectile: finite speed + gentle gravity (both from Arsenal), re-raycast every step against
-- where enemies are now (leading targets matters).
local PROJECTILE_MAX_FLIGHT_TIME = 3
local PROJECTILE_STEP = 1 / 30
local EYE = Vector3.new(0, 0.68, 0) -- studs from the middle of the head up to the camera, standing or crouched (measured): a shot leaves from there, so it goes
-- where the crosshair is and clears the cover you look over
local EARLY = 0.05 -- seconds a shot may arrive ahead of its turn: the network bunches them up. The rate itself never rises
local random = Random.new()

-- Reload: the gunner's reload animation sends ReloadGun("Commit") at its
-- AmmoRefill marker; honored only after this fraction of the reload time, and
-- the fallback timer finishes the reload on schedule regardless.
local RELOAD_COMMIT_MIN_FRACTION = 0.85
-- The client's "Ready" marker (cover shut) normally ends the reload; this
-- fallback only fires if that never arrives, so firing can't re-enable while
-- the feed cover is still open on the gunner's screen.
local RELOAD_FALLBACK_GRACE = 0.35

type GunState = {
	nextFire: number,
	bloom: SpreadRules.Bloom,
	reloading: boolean,
	reloadToken: number,
	reloadStartedAt: number,
	reloadDuration: number,
	takes: { [string]: string }, -- how each gun was reloaded last
}
local gunStates: { [Player]: GunState } = {}
local function gunState(player: Player): GunState
	local s = gunStates[player]
	if not s then
		s = { nextFire = 0, bloom = SpreadRules.new(), reloading = false, reloadToken = 0, reloadStartedAt = 0, reloadDuration = 0, takes = {} }
		gunStates[player] = s
	end
	return s
end

local function equippedGun(player: Player): (Model?, Humanoid?, Tool?)
	local character = player.Character
	if not character then return nil, nil, nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return nil, nil, nil end
	local tool = character:FindFirstChild(TOOL_NAME)
	if not (tool and tool:IsA("Tool")) then return nil, nil, nil end
	return character, humanoid, tool
end

local function setupTool(tool: Tool)
	GunRig.buildJoints(tool)
	tool.Equipped:Connect(function()
		local character = tool.Parent
		if not (character and character:IsA("Model")) then return end
		local upperTorso = character:FindFirstChild("UpperTorso")
		if not (upperTorso and upperTorso:IsA("BasePart")) then
			warn("OutpostGunnery: PlasmaMG needs an R15 character (UpperTorso)")
			return
		end
		GunRig.attachGrip(tool, upperTorso, GunRig.restC0(upperTorso))
	end)
	tool.Unequipped:Connect(function()
		GunRig.detachGrip(tool)
	end)
end

local function giveGun(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local backpack = player:WaitForChild("Backpack")
	if backpack:FindFirstChild(TOOL_NAME) or character:FindFirstChild(TOOL_NAME) then return end
	local tool = toolTemplate:Clone()
	setupTool(tool)
	tool.Parent = backpack
	task.defer(function()
		if humanoid.Parent and humanoid.Health > 0 and tool.Parent == backpack then
			humanoid:EquipTool(tool)
		end
	end)
end

local function onPlayerAdded(player: Player)
	gunState(player)
	player.CharacterAdded:Connect(function(character) giveGun(player, character) end)
	if player.Character then task.spawn(giveGun, player, player.Character) end
end
for _, p in Players:GetPlayers() do onPlayerAdded(p) end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(p) gunStates[p] = nil end)

-- ===== firing =====
local function findHumanoid(hitPart: BasePart): Humanoid?
	if not hitPart:IsDescendantOf(activeRobots) then return nil end
	-- robots nest Models for limbs; climb to the direct child of ActiveRobots
	local inst: Instance? = hitPart
	while inst and inst.Parent ~= activeRobots do inst = inst.Parent end
	return inst and inst:FindFirstChildOfClass("Humanoid") or nil
end

local function gunOf(player: Player): (Arsenal.Gun, string)
	local id = (player:GetAttribute("Gun") :: string?) or Arsenal.START.Primary
	return Arsenal.GUNS[id], id
end

local function hurt(player: Player, target: Humanoid, damage: number, zone: string)
	-- credit the shooter (OutpostDefense awards hit/kill points from this)
	target:SetAttribute("LastHitBy", player.UserId)
	target:SetAttribute("ByTurret", nil)
	target:SetAttribute("Zone", zone) -- for the hit marker
	target:TakeDamage(damage)
end

-- A launcher's round: everything near where it bursts. power: against vehicles, 1 without upgrades.
local function burst(player: Player, at: Vector3, damage: number, radius: number, power: number)
	Net.fireAll("Blast", at)
	RobotSpawner.blast(player, at, damage, radius)
	Dropships.blast(player, at, power, radius)
	Tanks.blast(player, at, radius, TankRules.ROCKET * power)
end

FireGun.OnServerEvent:Connect(function(player: Player, direction: any, aiming: any)
	if player:GetAttribute("Dropping") or player:GetAttribute("Aboard") then return end -- not in the capsule, not on the ship
	if player:GetAttribute("Reviving") then return end
	local down = player:GetAttribute("Downed") == true -- then only with the pistol
	local gun, id = gunOf(player)
	if gun.melee or down and gun.slot ~= "Secondary" then return end
	local character, humanoid, tool = equippedGun(player)
	if not (character and humanoid and tool) then return end
	if typeof(direction) ~= "Vector3" then return end
	if not (direction.Magnitude >= 0.5 and direction.Magnitude <= 2) then return end -- this way round also rejects NaN
	local s = gunState(player)
	if s.reloading then return end
	local now = time()
	if now < s.nextFire - EARLY then return end
	local ammo = player:GetAttribute("CurrentAmmo") or 0
	if ammo <= 0 then return end
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end

	s.nextFire = math.max(now, s.nextFire) + 1 / GunRules.of(player, id, "FireRate")
	player:SetAttribute("CurrentAmmo", ammo - 1)

	local origin = head.Position + EYE - Vector3.new(0, if down then MoveRules.KNEES else 0, 0)
	local root = humanoid.RootPart
	local speed = if root then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
	local spread = GunRules.spread(player, id)
	local cone = SpreadRules.cone(s.bloom, now, spread, if aiming == true then 1 else 0, speed, player:GetAttribute("Stance") == "crouch")
	SpreadRules.shot(s.bloom, now, spread, aiming == true)
	local velocity = SpreadRules.stray((direction :: Vector3).Unit, cone, random:NextNumber(), random:NextNumber()) * gun.speed
	TracerShot:FireAllClients(player, origin, velocity, gun.drop, player:GetAttribute("Gun"))

	local damage = GunRules.of(player, id, "Damage") * Perks.power(player)
	local power = damage / gun.damage
	task.spawn(function()
		local params = Shots.params({ character })
		local pos, vel, t = origin, velocity, 0
		local dt = PROJECTILE_STEP
		while t < PROJECTILE_MAX_FLIGHT_TIME do
			local nextPos = pos + vel * dt
			local result = Workspace:Raycast(pos, nextPos - pos, params)
			local hull = Dropships.struck(pos, if result then result.Position else nextPos)
			if hull then -- only a round that bursts does anything to it
				if gun.blast then
					burst(player, hull, damage, gun.blast, power)
				end
				return
			elseif result then
				local target = findHumanoid(result.Instance)
				if gun.blast then
					burst(player, result.Position, damage, gun.blast, power)
				elseif target and target.Health > 0 then
					local zone = GunRules.zone(result.Instance.Name)
					local share = GunRules.fade(gun, (result.Position - origin).Magnitude)
					hurt(player, target, damage * GunRules.ZONES[zone] * share, zone)
					Perks.arc(player, target.Parent :: Model, result.Position, damage * share)
				else
					Tanks.struck(player, result.Instance, damage * (gun.armor or 1))
				end
				return
			end
			pos, vel = nextPos, vel - Vector3.new(0, gun.drop * dt, 0)
			t += dt
			dt = task.wait(PROJECTILE_STEP) -- the real time passed, so the bolt keeps its speed at any frame rate
		end
	end)
end)

-- ===== reloading =====
local function finishReload(player: Player, token: number)
	local s = gunStates[player]
	if not s or not s.reloading or token ~= s.reloadToken then return end
	LoadoutService.loaded(player)
	player:SetAttribute("Reloading", false)
	s.reloading = false
end

ReloadGun.OnServerEvent:Connect(function(player: Player, action: any)
	if player:GetAttribute("Dropping") then return end
	if not equippedGun(player) then return end
	if action ~= nil and typeof(action) ~= "string" then return end
	local s = gunState(player)
	if action == "Commit" then
		if s.reloading and time() - s.reloadStartedAt >= s.reloadDuration * RELOAD_COMMIT_MIN_FRACTION then
			finishReload(player, s.reloadToken)
		end
		return
	elseif action ~= nil then
		return
	end
	if s.reloading then return end
	if (player:GetAttribute("CurrentAmmo") or 0) >= (player:GetAttribute("MaxAmmo") or 0) or not LoadoutService.canLoad(player) then return end
	s.reloading = true
	s.reloadToken += 1
	local token = s.reloadToken
	s.reloadStartedAt = time()
	local gun, id = gunOf(player)
	s.reloadDuration = GunRules.of(player, id, "Reload")
	s.takes[id] = if ReloadTakes.beats(id, "B") ~= ReloadTakes.beats(id, "A") then ReloadTakes.pick(player:GetAttribute("CurrentAmmo") or 0, gun.mag == 1, s.takes[id], random:NextNumber()) else "A"
	player:SetAttribute("ReloadTake", s.takes[id]) -- looks only; there before the reload starts, so everybody plays the same one
	player:SetAttribute("Reloading", true)
	task.delay(s.reloadDuration + RELOAD_FALLBACK_GRACE, finishReload, player, token)
end)

-- Another gun in hand: whatever was being loaded into the last one is dropped.
LoadoutService.onSwitch = function(player: Player)
	local s = gunState(player)
	s.reloading = false
	s.reloadToken += 1
	s.nextFire = time() + 0.25
	player:SetAttribute("Reloading", false)
end
