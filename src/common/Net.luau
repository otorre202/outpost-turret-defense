--!strict
--[[ Net: every remote declared once, validated and rate-limited on the server.
	Lives at ReplicatedStorage.Shared.Net; remotes live in ReplicatedStorage.Remotes.
	The place already has hand-made remotes there, so the server only creates the
	ones that are missing, and existing WaitForChild("Remotes") callers keep working.

	Server: Net.on("CallPickup", {}, function(player) ... end, 2)
	        Net.fireClient(player, "UINotice", "text") / Net.fireAll("UINotice", "text")
	Client: Net.fire("CallPickup") / Net.listen("UINotice", fn)

	`types` lists typeof() per argument ("any" skips one). NaN and infinite numbers
	are rejected; extra arguments are rejected. Range/ownership checks stay in handlers. ]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local FOLDER_NAME = "Remotes"

local REMOTES: { [string]: { unreliable: boolean? } } = {
	CallPickup = {},
	PlaceTurret = {}, -- client -> server: (where: Vector3, facing: radians, a name from TurretRules.KINDS)
	MoveTurret = {}, -- client -> server: (my turret's Model, where: Vector3, facing: radians)
	CallAir = {}, -- client -> server: (what I want: "Air" for my Guardian, or a kind from StrikeRules)
	Unlock = {}, -- client -> server: (what to buy for good: a turret from TurretRules.KINDS, a gun from Arsenal.GUNS, or a kind from StrikeRules)
	AirShot = {}, -- server -> all: (the Guardian's Model, which missile, where it hits: Vector3, seconds until then)
	FireMortar = {}, -- client -> server: (the mortar's Model, where to drop the round: Vector3)
	MortarShot = {}, -- server -> all: (the mortar's Model, from, speed: Vector3, seconds in the air)
	TankShot = {}, -- server -> all: (the tank's Model, its gun: 1 right or -1 left, where the shell bursts: Vector3, seconds until then, where it comes from if not from a tank's gun: Vector3)
	SamShot = {}, -- server -> all: (the SAM's Model, which tube, where it hits: Vector3, seconds until then)
	SetPaused = {},
	SaveTouch = {}, -- client -> server: ({ button = { x, y, times the usual size } }), how they want the phone buttons
	SaveLook = {}, -- client -> server: (a switch from the save's Look, on: boolean)
	RunResult = {}, -- server -> client: one settled run, for the result screen
	UpgradeGun = {}, -- client -> server: (a gun from Arsenal.GUNS, one of its lines)
	TrainingChoice = {}, -- client -> server: (true: do the training, false: skip it for good)
	UpgradeTurret = {}, -- client -> server: (a kind from TurretRules.SHOP, one of its stats)
	UINotice = {},
	PointsGained = {},
	KillChain = {}, -- server -> the killer: (how long the chain is, the points it added, seconds it holds)
	Loot = {}, -- server -> who gets it: (where it bursts out: Vector3, pieces, points each, Xenite)
	PickPerk = {}, -- client -> server: (which of the three power-ups)
	PerkFx = {}, -- server -> all: ("Arc", from, to: Vector3)
	KillFx = {}, -- server -> all: (a kill effect from UnlockRules, where: Vector3)
	Wear = {}, -- client -> server: (a kind from UnlockRules, one of its looks or "")
	HitConfirmed = {}, -- server -> shooter: (the enemy it hit, and where: GunRules.ZONES, nil for a blast)
	EnemyDamaged = {},
	Hurt = {}, -- server -> the player hit: (where the shot came from)
	FireGun = {}, -- client -> server: (where you look, aiming: boolean)
	TakeGun = {}, -- client -> server: (a slot from Arsenal.SLOTS), into your hands
	PickGun = {}, -- client -> server: (a gun from Arsenal.GUNS, a slot it fits in), in the Armory
	Blast = {}, -- server -> all: (where a launcher's round burst, true if it burns)
	ReloadGun = {},
	Stance = {}, -- client -> server: "stand", "run", "crouch" or "dash", for the others to see
	AimPitch = {}, -- client -> server: (degrees up or down I look), for the others to see
	TracerShot = {},
	CapsuleDrop = {}, -- server -> all: (owner: Player?, kind, spot: CFrame, startTime)
	PickClass = {}, -- client -> server: (a class from ClassRules.CLASSES), aboard
	ThrowGrenade = {}, -- client -> server: (a kind from GrenadeRules, where it left my hand: Vector3, where I look: Vector3)
	GrenadeThrown = {}, -- server -> all: (who, kind, from, speed, where it bursts, what way that faces: Vector3, seconds until then, studs it reaches)
	Slash = {}, -- client -> server: (where I look: Vector3), a cut with the sword in hand
	Cut = {}, -- server -> all: (who, which of the three cuts, where they look: Vector3)
	Dash = {}, -- client -> server: (from, to: Vector3), for the others to see
	Dashed = {}, -- server -> the others: (who, from, to: Vector3)
	BuySuit = {}, -- client -> server: the next suit (ArmorRules), aboard
	ShowSuit = {}, -- client -> server: (a suit you own, or 0: the best one)
	Knife = {}, -- client -> server: the enemy right in front of me
	Takedown = {}, -- server -> all: (who, the trooper's Model, a take from KnifeRules, the floor it starts on: CFrame, its slope: Vector3)
	UseGadget = {}, -- client -> server: my class's gadget, now
	RideDone = {}, -- client -> server: "I skipped the ride home"
	DropDone = {}, -- client -> server: "I skipped or finished my drop"
}

local Net = {}
Net.REMOTES = REMOTES
Net._ensured = false

-- Server, running game only: create any declared remote that is missing.
local function ensure(): Folder
	local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if not f then
		local nf = Instance.new("Folder")
		nf.Name = FOLDER_NAME
		nf.Parent = ReplicatedStorage
		f = nf
	end
	local folder = f :: Folder
	for name, opt in REMOTES do
		if not folder:FindFirstChild(name) then
			local r: Instance = if opt.unreliable then Instance.new("UnreliableRemoteEvent") else Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	Net._ensured = true
	return folder
end

local function folder(): Folder
	if RunService:IsServer() and RunService:IsRunning() and not Net._ensured then
		return ensure()
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local function remote(name: string): any
	assert(REMOTES[name], `Net: unknown remote "{name}" (add it to REMOTES)`)
	return folder():WaitForChild(name)
end

function Net._validArgs(types: { string }, args: { any }, n: number): boolean
	if n > #types then
		return false
	end
	for i, t in types do
		local v = args[i]
		if t ~= "any" then
			if typeof(v) ~= t then
				return false
			end
			if t == "number" and (v ~= v or v == math.huge or v == -math.huge) then
				return false
			end
		end
	end
	return true
end

-- server ---------------------------------------------------------------
function Net.on(name: string, types: { string }, handler: (Player, ...any) -> (), maxPerSecond: number?)
	assert(RunService:IsServer(), "Net.on is server-only")
	local limit = maxPerSecond or 10
	local buckets: { [Player]: { t: number, n: number } } = {}
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
	end)
	remote(name).OnServerEvent:Connect(function(player: Player, ...)
		local now = os.clock()
		local b = buckets[player]
		if not b or now - b.t >= 1 then
			b = { t = now, n = 0 }
			buckets[player] = b
		end
		b.n += 1
		if b.n > limit then
			return -- rate limited: dropped silently
		end
		local args = table.pack(...)
		if not Net._validArgs(types, args, args.n) then
			return
		end
		handler(player, ...)
	end)
end

function Net.fireClient(player: Player, name: string, ...: any)
	remote(name):FireClient(player, ...)
end

function Net.fireAll(name: string, ...: any)
	remote(name):FireAllClients(...)
end

-- client ---------------------------------------------------------------
function Net.fire(name: string, ...: any)
	remote(name):FireServer(...)
end

function Net.listen(name: string, fn: (...any) -> ()): RBXScriptConnection
	return remote(name).OnClientEvent:Connect(fn)
end

if RunService:IsServer() and RunService:IsRunning() then
	ensure()
end

return Net
