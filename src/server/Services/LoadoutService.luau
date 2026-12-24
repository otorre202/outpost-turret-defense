--!strict
-- What each player carries: the gun for every slot (Primary is chosen at the Gun Locker and saved), which one is in hand, and how many
-- rounds each has left. Player attributes for the clients: Gun (an id from Arsenal), Primary, Secondary, Launcher, MaxAmmo, CurrentAmmo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local DropService = require(script.Parent:WaitForChild("DropService"))

local LoadoutService = {}
LoadoutService.onSwitch = nil :: ((player: Player) -> ())? -- the gunnery stops a reload that was going on

local left: { [Player]: { [string]: number } } = {} -- rounds in the guns that are not in hand

local function gunOf(player: Player): string
	local id = player:GetAttribute("Gun")
	return if type(id) == "string" and Arsenal.GUNS[id] then id else Arsenal.START.Primary
end

local function capacity(player: Player, id: string): number
	local d = DataService.get(player)
	return Arsenal.rounds(id, GunneryConfig.GetMaxAmmo(if d then d.Weapons.PlasmaMG.Ammo else 0))
end

local function hold(player: Player, id: string)
	local most = capacity(player, id)
	player:SetAttribute("Gun", id)
	player:SetAttribute("MaxAmmo", most)
	player:SetAttribute("CurrentAmmo", math.min(most, left[player][id] or most))
end

-- Every gun full again, the big one in hand: landing, and after an ammo upgrade.
function LoadoutService.refill(player: Player)
	left[player] = {}
	hold(player, (player:GetAttribute("Primary") :: string?) or gunOf(player))
end

local function show(player: Player)
	local d = DataService.get(player)
	for slot, id in Arsenal.loadout(d and d.Loadout) do
		player:SetAttribute(slot, id)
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

-- At the Gun Locker: which gun goes in its slot.
local function pick(player: Player, id: string)
	local gun = Arsenal.GUNS[id]
	if not gun or not DropService.aboard(player) or not DataService.isLoaded(player) then
		return
	end
	DataService.update(player, function(d)
		d.Loadout[gun.slot] = id
	end)
	show(player)
	left[player] = {}
	hold(player, id)
end

local function setup(player: Player)
	left[player] = {}
	show(player)
	hold(player, player:GetAttribute("Primary") :: string)
end

function LoadoutService:Start()
	Net.on("TakeGun", { "string" }, LoadoutService.take, 6)
	Net.on("PickGun", { "string" }, pick, 4)
	DataService.onLoaded:Connect(setup)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			setup(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		left[player] = nil
	end)
end

return LoadoutService
