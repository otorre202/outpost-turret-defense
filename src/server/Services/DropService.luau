--!strict
-- Capsule drops: who drops, where, and when they land.
-- Spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md
-- The server owns the clock. A drop lands at start + DURATION[kind], sooner on an
-- accepted DropDone (skip, or the client finished), so a frozen or slow client can
-- never hold anyone up. Clients only animate (Outpost/Drop.client).
-- Player attributes: Dropping (true while held, and on the ride home), DropSkippable (skip button allowed),
-- DropStart (server time the drop began) and Aboard (on the
-- Long Watch, waiting to deploy). Players arrive aboard, and wake up aboard after dying; PhaseService decides when they deploy.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BayPlan = require(Shared.Rules.BayPlan)
local GameConfig = require(Shared.Config.GameConfig)
local DropRules = require(Shared:WaitForChild("Rules"):WaitForChild("DropRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local DropService = { Priority = 60 }

local TAG = "DropSpot" -- Parts on the ground; attribute Index; LookVector = the way the soldier faces
local SHIP_TAG = "ShipSpot" -- arrival spots on the Long Watch (tools/build_long_watch.luau), same attributes
local HOLD_DEPTH = 20 -- studs under the spot while the capsule falls (keeps streaming around it)
local STEP_OUT = 6 -- studs in front of the hatch where the soldier lands

type Drop = { kind: string, start: number, land: number, index: number, seen: boolean, carved: boolean? }

local drops: { [Player]: Drop } = {}
local aboard: { [Player]: boolean } = {} -- on the Long Watch, not deployed
local spotOf: { [Player]: number } = {} -- each player keeps one spot for the session

local function tagged(tag: string, index: number): CFrame?
	for _, p in CollectionService:GetTagged(tag) do
		if p:IsA("BasePart") and p:GetAttribute("Index") == index then
			return p.CFrame
		end
	end
	return nil
end

local function spotCFrame(index: number): CFrame
	local cf = tagged(TAG, index)
	if cf then
		return cf
	end
	local arena = Workspace:FindFirstChild("OutpostArena")
	local base = if arena and arena:IsA("Model") then arena:GetPivot() else CFrame.new()
	return base * CFrame.new((index - 1) * 12, 0, -20) -- fallback when the map has no spots
end

local function indexOf(player: Player): number
	local i = spotOf[player]
	if i then
		return i
	end
	local taken: { [number]: boolean } = {}
	for _, n in spotOf do
		taken[n] = true
	end
	i = DropRules.landingIndex(taken, #CollectionService:GetTagged(TAG))
	spotOf[player] = i
	return i
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- Stand the character on its spot, facing along the spot's LookVector.
local function standAt(player: Player, cf: CFrame)
	local char, r = player.Character, rootOf(player)
	if not char or not r then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local up = (if humanoid then humanoid.HipHeight else 2) + r.Size.Y / 2
	local pos = cf.Position + Vector3.new(0, up, 0)
	char:PivotTo(CFrame.lookAt(pos, pos + cf.LookVector * Vector3.new(1, 0, 1)))
	r.Anchored = false
end

-- On the Long Watch (persistent model, so it is loaded on every client before the teleport).
local function toShip(player: Player)
	aboard[player] = true
	player:SetAttribute("Aboard", true)
	player:SetAttribute("Dropping", false)
	local index = indexOf(player)
	local cf = tagged(SHIP_TAG, index)
	if not cf then
		local ship = Workspace:FindFirstChild("LongWatch")
		cf = if ship and ship:IsA("Model") then ship:GetPivot() * CFrame.new((index - 1) * 6, 0, 20) else CFrame.new(0, 1000, 700)
	end
	standAt(player, cf :: CFrame)
end

local function hold(player: Player)
	local r = rootOf(player)
	if r then
		r.Anchored = true
		(player.Character :: Model):PivotTo(spotCFrame(indexOf(player)) * CFrame.new(0, -HOLD_DEPTH, 0))
	end
end

-- The crater (dirt ring + dish) is real terrain, dug once per drop at the slam, so every
-- player sees and walks on the same ground. Re-digging a used spot gives the same shape.
local function carve(d: Drop)
	if d.carved then
		return
	end
	d.carved = true
	local cf = spotCFrame(d.index)
	local terrain = Workspace.Terrain
	for _, e in DropRules.crater(cf.Position, cf.LookVector) do
		local ok, err = pcall(terrain.FillBall, terrain, e.pos, e.radius, if e.fill then Enum.Material.Mud else Enum.Material.Air)
		if not ok then
			warn("[DropService] crater: " .. tostring(err))
		end
	end
end

local function land(player: Player, d: Drop)
	if drops[player] ~= d then
		return -- already landed, superseded by a newer drop, or left
	end
	drops[player] = nil
	carve(d) -- skipped before the slam: dig it now
	local cf = spotCFrame(d.index)
	standAt(player, cf + cf.LookVector * STEP_OUT)
	player:SetAttribute("Dropping", false)
	if not d.seen then
		DataService.update(player, function(data)
			data.SeenIntro = true -- saved only on landing (Review Focus 1)
		end)
	end
end

-- Start a drop for a loaded player: the whole film, every time.
local function drop(player: Player)
	local data = DataService.get(player)
	if not data or player.Parent ~= Players then
		return
	end
	local kind: DropRules.Kind = "full"
	local now = Workspace:GetServerTimeNow()
	local d: Drop = { kind = kind, start = now, land = now + DropRules.DURATION[kind], index = indexOf(player), seen = data.SeenIntro }
	drops[player] = d
	player:SetAttribute("DropSkippable", DropRules.canSkip(data.SeenIntro))
	player:SetAttribute("DropStart", now) -- server time; a client that loads late can still sync
	player:SetAttribute("Dropping", true)
	hold(player)
	Net.fireAll("CapsuleDrop", player, kind, spotCFrame(d.index), now)
	task.delay(DropRules.IMPACT[kind], carve, d)
	task.delay(DropRules.DURATION[kind], land, player, d)
end

-- A supply capsule (Task 8): same model and client code, no owner. Returns the land time.
function DropService.playCapsule(kind: "supply", spot: CFrame): number
	local now = Workspace:GetServerTimeNow()
	Net.fireAll("CapsuleDrop", nil, kind, spot, now)
	return now + DropRules.DURATION.short
end

-- Leave the ship in a capsule. False if the player isn't aboard or their save isn't loaded.
function DropService.deploy(player: Player): boolean
	if not aboard[player] or not DataService.isLoaded(player) then
		return false
	end
	aboard[player] = nil
	player:SetAttribute("Aboard", false)
	drop(player)
	return true
end

-- Off the ship and onto this place, without a pod: Studio's test map.
function DropService.place(player: Player, at: CFrame)
	aboard[player] = nil
	player:SetAttribute("Aboard", false)
	standAt(player, at)
end

-- The drop pods on the ship: E at one takes it down (owner, 2026-12-24). Their prompts, by index.
function DropService.doors(): { ProximityPrompt }
	local doors, ship = {}, Workspace:FindFirstChild("LongWatch") :: Model
	for index = 1, GameConfig.MAX_PLAYERS do
		local pod = ship and ship:FindFirstChild("Pod" .. index, true)
		if pod and pod:IsA("PVInstance") then
			local turn, side = BayPlan.pod(index)
			local bay = ship:GetPivot() * turn
			local at = bay:PointToObjectSpace(pod:GetPivot().Position)
			local door, prompt = Instance.new("Part"), Instance.new("ProximityPrompt")
			door.Name, door.Anchored, door.CanCollide, door.CanQuery, door.CanTouch, door.Transparency, door.Size = "DropPod", true, false, false, false, 1, Vector3.one
			door.CFrame, door.Parent = bay * CFrame.new(at.X - side * 5.5, at.Y + 6, at.Z + 1.5), ship -- its hatch looks at the bridge between them
			prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Board and drop", `Drop pod 0{index}`, 0.3
			prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = 15, false, door
			door:SetAttribute("Index", index)
			doors[index] = prompt
		end
	end
	return doors
end

-- Who went down in this pod, or sits in it (ready). nil: it is free.
function DropService.holder(index: number, ready: (Player) -> boolean): number?
	for player, theirs in spotOf do
		if theirs == index and (not aboard[player] or ready(player)) then
			return player.UserId
		end
	end
	return nil
end

-- This pod, and the landing spot that goes with it. False: somebody else holds it.
function DropService.choose(player: Player, index: number, ready: (Player) -> boolean): boolean
	local holder = DropService.holder(index, ready)
	if holder and holder ~= player.UserId then
		return false
	end
	for other, theirs in spotOf do
		if other ~= player and theirs == index then
			spotOf[other] = indexOf(player)
		end
	end
	spotOf[player] = index
	return true
end

-- On the craft home: the clients show the film with a copy of the soldier, the real one waits under the ground there, as in a drop.
function DropService.ride(player: Player, at: Vector3)
	player:SetAttribute("Dropping", true) -- in a film: the HUD, the gun and the camera go by this
	local r = rootOf(player)
	if r then
		r.Anchored = true;
		(player.Character :: Model):PivotTo(CFrame.new(at - Vector3.new(0, HOLD_DEPTH, 0)))
	end
end

function DropService.returnToShip(player: Player)
	drops[player] = nil
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = humanoid.MaxHealth -- the medics have you
	end
	toShip(player)
end

function DropService.aboard(player: Player): boolean
	return aboard[player] == true
end

-- Not on the ground: aboard the ship or inside a falling capsule.
function DropService.dropping(player: Player): boolean
	return drops[player] ~= nil or aboard[player] == true
end

-- Death: the soldier comes apart at the limbs. The engine's own version also breaks the armour's welds, and it falls through
-- the ground, so StarterCharacter has BreakJointsOnDeath off.
local function comeApart(char: Model)
	for _, limb in char:GetChildren() do
		local joint = limb:FindFirstChildOfClass("AnimationConstraint")
		if joint and limb:IsA("BasePart") then
			joint:Destroy()
		end
	end
end

local function onCharacter(player: Player, char: Model)
	char:WaitForChild("HumanoidRootPart", 10)
	if player.Character ~= char then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Once(function()
			comeApart(char)
		end)
	end
	if drops[player] then
		player:SetAttribute("Dropping", true)
		hold(player) -- a respawn mid-drop stays out of sight until the capsule lands
	else
		toShip(player) -- arriving, or died on the planet (ship loop spec: "back on the ship")
	end
end

function DropService:Start()
	local ship = Workspace:FindFirstChild("LongWatch")
	if ship and ship:IsA("Model") then
		BayPlan.apply(ship)
	end
	local function added(player: Player)
		aboard[player] = true -- everyone arrives on the Long Watch
		player:SetAttribute("Aboard", true)
		player.CharacterAdded:Connect(function(char)
			onCharacter(player, char)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		drops[player] = nil -- not landed, so SeenIntro stays false
		aboard[player] = nil
		spotOf[player] = nil
	end)
	Net.on("DropDone", {}, function(player: Player)
		local d = drops[player]
		if d and (DropRules.canSkip(d.seen) or Workspace:GetServerTimeNow() >= d.land - 0.25) then
			land(player, d)
		end
	end, 2)
end

return DropService
