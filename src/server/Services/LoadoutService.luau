--!strict
-- What each player carries: the gun for every slot (Primary is chosen in the Armory and saved), which one is in hand, and how many
-- rounds each has left. A launcher also has rockets in the pack, which makes a new one every GunRules.REFILL seconds.
-- Player attributes for the clients: Gun (an id from Arsenal), Primary, Secondary, Launcher (nil: an empty slot), MaxAmmo, CurrentAmmo,
-- and Spare, the rockets in the pack (nil: this gun never runs out).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local GunRules = require(Shared:WaitForChild("Rules"):WaitForChild("GunRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local DropService = require(script.Parent:WaitForChild("DropService"))

local LoadoutService = {}
LoadoutService.onSwitch = nil :: ((player: Player) -> ())? -- the gunnery stops a reload that was going on

local left: { [Player]: { [string]: number } } = {} -- rounds in the guns that are not in hand
local before: { [Player]: string } = {} -- the gun somebody had in hand when they went down
local packs: { [Player]: { spare: number, wait: number } } = {} -- rockets on your back, and seconds since the last one was made

local function gunOf(player: Player): string
	local id = player:GetAttribute("Gun")
	return if type(id) == "string" and Arsenal.GUNS[id] then id else Arsenal.START.Primary
end

local function capacity(player: Player, id: string): number
	return GunRules.of(player, id, "Ammo")
end

local function hold(player: Player, id: string)
	local most = capacity(player, id)
	player:SetAttribute("Gun", id)
	player:SetAttribute("MaxAmmo", most)
	player:SetAttribute("CurrentAmmo", math.min(most, left[player][id] or most))
	player:SetAttribute("Spare", if Arsenal.GUNS[id].carry then packs[player].spare else nil)
end

-- Everything full, on nobody's gun in particular.
local function fill(player: Player)
	left[player] = {}
	local id = player:GetAttribute("Launcher")
	packs[player] = { spare = if type(id) == "string" then GunRules.of(player, id, "Carry") - 1 else 0, wait = 0 }
end

function LoadoutService.canLoad(player: Player): boolean
	return player:GetAttribute("Spare") ~= 0
end

-- The gun in hand is loaded again.
function LoadoutService.loaded(player: Player)
	player:SetAttribute("CurrentAmmo", player:GetAttribute("MaxAmmo"))
	if player:GetAttribute("Spare") then
		packs[player].spare -= 1
		player:SetAttribute("Spare", packs[player].spare)
	end
end

local function makeRockets(dt: number)
	for player, pack in packs do
		local id = player:GetAttribute("Launcher")
		if type(id) ~= "string" or player:GetAttribute("Aboard") ~= false then
			continue
		end
		local held = gunOf(player) == id
		local tube = if held then player:GetAttribute("CurrentAmmo") :: number else left[player][id] or 1
		if pack.spare + tube >= GunRules.of(player, id, "Carry") then
			pack.wait = 0
			continue
		end
		pack.wait += dt
		if pack.wait >= GunRules.REFILL then
			pack.wait, pack.spare = 0, pack.spare + 1
			if held then
				player:SetAttribute("Spare", pack.spare)
			end
		end
	end
end

-- Every gun full again, the big one in hand: landing, and after an upgrade.
function LoadoutService.refill(player: Player)
	fill(player)
	hold(player, (player:GetAttribute("Primary") :: string?) or gunOf(player))
end

local function show(player: Player)
	local d = DataService.get(player)
	local slots = Arsenal.loadout(d and d.Loadout, d and d.Purchases)
	for _, slot in Arsenal.SLOTS do
		player:SetAttribute(slot, slots[slot])
	end
end

function LoadoutService.take(player: Player, slot: string)
	local id = player:GetAttribute(slot)
	if not table.find(Arsenal.SLOTS, slot) or type(id) ~= "string" or id == gunOf(player) or player:GetAttribute("Downed") or player:GetAttribute("Dropping") then
		return
	end
	left[player] = left[player] or {}
	left[player][gunOf(player)] = (player:GetAttribute("CurrentAmmo") :: number?) or 0
	if LoadoutService.onSwitch then
		LoadoutService.onSwitch(player)
	end
	hold(player, id)
end

-- Down on the ground you have your pistol, loaded, however empty it was (owner, 2026-12-25). Up again: the gun you had.
function LoadoutService.sidearm(player: Player, down: boolean)
	local id = if down then player:GetAttribute("Secondary") else before[player]
	if down and type(id) == "string" and Arsenal.GUNS[id].melee then
		id = Arsenal.START.Secondary -- no swinging a sword from your knees
	end
	if not left[player] or type(id) ~= "string" then
		return
	end
	local held = gunOf(player)
	before[player] = if down then held else nil
	left[player][held] = (player:GetAttribute("CurrentAmmo") :: number?) or 0
	if down then
		left[player][id] = nil
	end
	if LoadoutService.onSwitch then
		LoadoutService.onSwitch(player)
	end
	hold(player, id)
end

-- In the Armory: which gun goes in its slot. at: which one, for a gun that fits in two.
function LoadoutService.pick(player: Player, id: string, at: string?)
	local gun, d = Arsenal.GUNS[id], DataService.get(player)
	local slot = at or gun and gun.slot
	if not gun or not d or not Arsenal.fits(gun, slot) or not DropService.aboard(player) or not GunRules.owns(d.Purchases, id) then
		return
	end
	DataService.update(player, function(data)
		for other, had in data.Loadout do
			if had == id then
				data.Loadout[other] = nil -- it moves: the free one is back where it was
			end
		end
		data.Loadout[slot] = id
	end)
	show(player)
	fill(player)
	hold(player, id)
end

local function setup(player: Player)
	show(player)
	fill(player)
	hold(player, player:GetAttribute("Primary") :: string)
end

function LoadoutService:Start()
	Net.on("TakeGun", { "string" }, LoadoutService.take, 6)
	Net.on("PickGun", { "string", "string" }, LoadoutService.pick, 4)
	task.spawn(function()
		while true do
			makeRockets(task.wait(1))
		end
	end)
	DataService.onLoaded:Connect(setup)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			setup(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		left[player], packs[player], before[player] = nil, nil, nil
	end)
end

return LoadoutService
