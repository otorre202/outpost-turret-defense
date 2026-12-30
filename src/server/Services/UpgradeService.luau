--!strict
-- Everything points buy aboard the ship: guns and their upgrades in the Armory, turrets, strikes and theirs in the Turret Workshop.
-- Saved in the profile; DataService shows it to the client as player attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local UpgradeRules = require(Shared:WaitForChild("Rules"):WaitForChild("UpgradeRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local StrikeRules = require(Shared.Rules:WaitForChild("StrikeRules"))
local GunRules = require(Shared.Rules:WaitForChild("GunRules"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local ArmorRules = require(Shared.Rules:WaitForChild("ArmorRules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local DropService = require(script.Parent:WaitForChild("DropService"))
local LoadoutService = require(script.Parent:WaitForChild("LoadoutService"))

local UpgradeService = { Priority = 40 }

function UpgradeService.purchaseGun(player: Player, id: string, stat: string): (boolean, string)
	local gun, d = Arsenal.GUNS[id], DataService.get(player)
	if not d then
		return false, "Your save is still loading."
	elseif not gun or not table.find(gun.lines, stat) then
		return false, "There is no such upgrade."
	elseif not GunRules.owns(d.Purchases, id) then
		return false, "Buy the gun first."
	end
	local level = (d.Weapons[id] or {})[stat] or 0
	local cost = GunRules.cost(level)
	local ok, msg = UpgradeRules.check(DropService.aboard(player), level, d.Points, cost, GunRules.MAX)
	if not ok then
		return false, msg :: string
	end
	DataService.update(player, function(data)
		data.Points -= cost
		data.Weapons[id] = data.Weapons[id] or {}
		data.Weapons[id][stat] = level + 1
		data.CareerPower += 1
	end)
	LoadoutService.refill(player)
	return true, `{gun.label} {stat} upgraded to level {level + 1}.`
end

function UpgradeService.purchaseTurret(player: Player, kind: string, stat: string): (boolean, string)
	local shop = TurretRules.SHOP[kind]
	local d = DataService.get(player)
	if not d then
		return false, "Your save is still loading."
	elseif not shop or not shop.stats[stat] then
		return false, "There is no such upgrade."
	elseif kind == "LaserGun" and not d.Purchases.MG then
		return false, "Buy the Twin MG first."
	end
	local level = d.Turrets[kind][stat]
	local points, xenite = TurretRules.price(level, kind)
	local ok, msg = UpgradeRules.check(DropService.aboard(player), level, d.Points, points, TurretRules.MAX_LEVEL, d.Xenite, xenite)
	if not ok then
		return false, msg :: string
	end
	DataService.update(player, function(data)
		data.Points -= points
		data.Xenite -= xenite
		data.Turrets[kind][stat] += 1
		data.CareerPower += 1
	end)
	return true, `{shop.word} {stat} upgraded to level {level + 1}.`
end

-- A gun, a turret or an air strike, once and for good.
function UpgradeService.unlock(player: Player, name: string): (boolean, string)
	local d, strike, turret, gun = DataService.get(player), StrikeRules.KINDS[name], TurretRules.KINDS[name], Arsenal.GUNS[name]
	local once = if turret then turret.price elseif gun then gun.price else nil
	local price = if once then { points = once, xenite = 0 } else strike and strike.unlock
	local key = if strike then name .. "Run" else name
	if not d then
		return false, "Your save is still loading."
	elseif not price then
		return false, "There is nothing to unlock."
	end
	local ok, msg = UpgradeRules.check(DropService.aboard(player), if d.Purchases[key] then 1 else 0, d.Points, price.points, 1, d.Xenite, price.xenite)
	if not ok then
		return false, msg :: string
	end
	DataService.update(player, function(data)
		data.Points -= price.points
		data.Xenite -= price.xenite
		data.Purchases[key] = true
	end)
	if gun then
		LoadoutService.pick(player, name) -- straight into your hands
		return true, `The {gun.name} is yours.`
	end
	return true, `The {if turret then turret.title else strike.word:lower()} is yours. Call it down on the planet.`
end

function UpgradeService.buySuit(player: Player): (boolean, string)
	local d = DataService.get(player)
	if not d then
		return false, "Your save is still loading."
	elseif not DropService.aboard(player) then
		return false, "Suits are only fitted aboard the Long Watch."
	end
	local suit, why = ArmorRules.buy(ArmorRules.tier(d.Suit.Tier), d.Level, d.Points, d.Xenite)
	if not suit then
		return false, why :: string
	end
	DataService.update(player, function(data)
		data.Points -= suit.points
		data.Xenite -= suit.xenite
		data.Suit.Tier = ArmorRules.tier(data.Suit.Tier) + 1
		data.Suit.Shown = 0
		data.CareerPower += 1
	end)
	return true, `The {suit.word} suit is yours. Armor {suit.armor}.`
end

local function setupPlayer(player: Player)
	player:SetAttribute("Reloading", false)
end

function UpgradeService:Start()
	Net.on("UpgradeGun", { "string", "string" }, function(player, id, stat)
		local ok, msg = UpgradeService.purchaseGun(player, id, stat)
		if not ok then
			Net.fireClient(player, "UINotice", msg)
		end
	end, 4)
	Net.on("UpgradeTurret", { "string", "string" }, function(player, kind, stat)
		local ok, msg = UpgradeService.purchaseTurret(player, kind, stat)
		if not ok then
			Net.fireClient(player, "UINotice", msg)
		end
	end, 4)
	Net.on("Unlock", { "string" }, function(player, name)
		local _, msg = UpgradeService.unlock(player, name)
		Net.fireClient(player, "UINotice", msg)
	end, 4)
	Net.on("BuySuit", {}, function(player)
		local _, msg = UpgradeService.buySuit(player)
		Net.fireClient(player, "UINotice", msg)
	end, 3)
	Net.on("ShowSuit", { "number" }, function(player, n)
		DataService.update(player, function(data)
			if n % 1 == 0 and n >= 0 and n <= ArmorRules.tier(data.Suit.Tier) then
				data.Suit.Shown = n
			end
		end)
	end, 4)
	DataService.onLoaded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			setupPlayer(player)
		end
	end
end

return UpgradeService
