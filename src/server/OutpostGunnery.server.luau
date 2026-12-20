--!strict
-- OutpostGunnery — server side of the R15 FPS plasma machine gun.
--  * every player spawns holding a PlasmaMG tool (auto-equipped)
--  * the tool's gun parts are Motor6D-rigged (GunRig) and joined to the
--    character's UpperTorso (GunGrip); IKControls put the R15 hands on it
--  * firing is server-authoritative: origin = the shooter's head, true
--    projectile flight with per-step raycasts, per-player ammo/cooldown/reload
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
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

-- Gun pivot (bore line above the pistol grip) in UpperTorso space: right of
-- center, at shoulder height, forward of the chest -- inside R15 arm reach
-- for both grip points. The client re-aims this joint to the camera every
-- frame for the first-person view; this is the pose other players see.
local GRIP_C0 = CFrame.new(0.4, 0.7, -0.7)

-- Projectile: finite speed + gentle gravity, re-raycast every step against
-- where enemies are now (leading targets matters). Range ~1650 studs.
local PROJECTILE_SPEED = 550
local PROJECTILE_GRAVITY = 6
local PROJECTILE_MAX_FLIGHT_TIME = 3
local PROJECTILE_STEP = 1 / 30

-- Reload: the gunner's reload animation sends ReloadGun("Commit") at its
-- AmmoRefill marker; honored only after this fraction of the reload time, and
-- the fallback timer finishes the reload on schedule regardless.
local RELOAD_COMMIT_MIN_FRACTION = 0.85
-- The client's "Ready" marker (cover shut) normally ends the reload; this
-- fallback only fires if that never arrives, so firing can't re-enable while
-- the feed cover is still open on the gunner's screen.
local RELOAD_FALLBACK_GRACE = 0.35

type GunState = {
	lastFireTime: number,
	reloading: boolean,
	reloadToken: number,
	reloadStartedAt: number,
	reloadDuration: number,
}
local gunStates: { [Player]: GunState } = {}
local function gunState(player: Player): GunState
	local s = gunStates[player]
	if not s then
		s = { lastFireTime = 0, reloading = false, reloadToken = 0, reloadStartedAt = 0, reloadDuration = 0 }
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

-- ===== hands on the gun =====
local IK_NAMES = { Right = "PlasmaMG_RightHandIK", Left = "PlasmaMG_LeftHandIK" }
local function addHandIK(humanoid: Humanoid, character: Model, side: string, target: Attachment)
	local upper = character:FindFirstChild(side .. "UpperArm")
	local hand = character:FindFirstChild(side .. "Hand")
	if not (upper and hand) then return end
	local ik = Instance.new("IKControl")
	ik.Name = IK_NAMES[side]
	ik.Type = Enum.IKControlType.Transform
	ik.ChainRoot = upper
	ik.EndEffector = hand
	ik.Target = target
	ik.SmoothTime = 0
	ik.Priority = 1
	ik.Parent = humanoid
end
local function removeHandIK(humanoid: Humanoid?)
	if not humanoid then return end
	for _, n in IK_NAMES do
		local ik = humanoid:FindFirstChild(n)
		if ik then ik:Destroy() end
	end
end

local function setupTool(tool: Tool)
	GunRig.buildJoints(tool)
	tool.Equipped:Connect(function()
		local character = tool.Parent
		if not (character and character:IsA("Model")) then return end
		local upperTorso = character:FindFirstChild("UpperTorso")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not (upperTorso and upperTorso:IsA("BasePart") and humanoid) then
			warn("OutpostGunnery: PlasmaMG needs an R15 character (UpperTorso)")
			return
		end
		GunRig.attachGrip(tool, upperTorso, GRIP_C0)
		local root = tool:FindFirstChild(GunRig.ROOT) :: BasePart
		removeHandIK(humanoid)
		addHandIK(humanoid, character, "Right", root:FindFirstChild("RightGripAtt") :: Attachment)
		addHandIK(humanoid, character, "Left", root:FindFirstChild("LeftGripAtt") :: Attachment)
	end)
	tool.Unequipped:Connect(function()
		local owner = tool:FindFirstAncestorOfClass("Player")
		local character = owner and owner.Character
		removeHandIK(character and character:FindFirstChildOfClass("Humanoid") or nil)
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

FireGun.OnServerEvent:Connect(function(player: Player, direction: any)
	if player:GetAttribute("Dropping") then return end -- no shooting from inside the capsule
	local character, _, tool = equippedGun(player)
	if not (character and tool) then return end
	if typeof(direction) ~= "Vector3" then return end
	if not (direction.Magnitude >= 0.5 and direction.Magnitude <= 2) then return end -- this way round also rejects NaN
	local s = gunState(player)
	if s.reloading then return end
	local now = time()
	if now - s.lastFireTime < GunneryConfig.GetFireCooldown(player:GetAttribute("FireRateLevel") or 0) then return end
	local ammo = player:GetAttribute("CurrentAmmo") or 0
	if ammo <= 0 then return end
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end

	s.lastFireTime = now
	player:SetAttribute("CurrentAmmo", ammo - 1)

	local origin = head.Position
	local velocity = (direction :: Vector3).Unit * PROJECTILE_SPEED
	TracerShot:FireAllClients(player, origin, velocity, PROJECTILE_GRAVITY)

	local damage = GunneryConfig.GetDamage(player:GetAttribute("DamageLevel") or 0)
	task.spawn(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local pos, vel, t = origin, velocity, 0
		local dt = PROJECTILE_STEP
		while t < PROJECTILE_MAX_FLIGHT_TIME do
			local nextPos = pos + vel * dt
			local result = Workspace:Raycast(pos, nextPos - pos, params)
			if result then
				local target = findHumanoid(result.Instance)
				if target and target.Health > 0 then
					-- credit the shooter (OutpostDefense awards hit/kill points from this)
					target:SetAttribute("LastHitBy", player.UserId)
					target:TakeDamage(damage)
				end
				return
			end
			pos, vel = nextPos, vel - Vector3.new(0, PROJECTILE_GRAVITY * dt, 0)
			t += dt
			dt = task.wait(PROJECTILE_STEP) -- the real time passed, so the bolt keeps its speed at any frame rate
		end
	end)
end)

-- ===== reloading =====
local function finishReload(player: Player, token: number)
	local s = gunStates[player]
	if not s or not s.reloading or token ~= s.reloadToken then return end
	player:SetAttribute("CurrentAmmo", player:GetAttribute("MaxAmmo"))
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
	if (player:GetAttribute("CurrentAmmo") or 0) >= (player:GetAttribute("MaxAmmo") or 0) then return end
	s.reloading = true
	s.reloadToken += 1
	local token = s.reloadToken
	s.reloadStartedAt = time()
	s.reloadDuration = GunneryConfig.GetReloadTime(player:GetAttribute("ReloadLevel") or 0)
	player:SetAttribute("Reloading", true)
	task.delay(s.reloadDuration + RELOAD_FALLBACK_GRACE, finishReload, player, token)
end)
