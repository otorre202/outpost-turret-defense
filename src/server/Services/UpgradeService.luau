--!strict
-- Per-player PlasmaMG upgrades bought with points aboard the ship, saved in the
-- profile, and the turret's from the Turret Workshop. Also owns each player's magazine size (MaxAmmo/CurrentAmmo).
-- Mirrors <Stat>Level (DataService) and <Stat>Cost (here) as player attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local UpgradeRules = require(Shared:WaitForChild("Rules"):WaitForChild("UpgradeRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig")) :: any
local DataService = require(script.Parent:WaitForChild("DataService"))
local DropService = require(script.Parent:WaitForChild("DropService"))

local UpgradeService = { Priority = 40 }

UpgradeService.costFor = UpgradeRules.costFor

local function mirrorCosts(player: Player)
	local d = DataService.get(player)
	if not d then
		return
	end
	for stat, info in UpgradeRules.STATS do
		player:SetAttribute(info.costAttr, UpgradeRules.costFor(stat :: any, d.Weapons.PlasmaMG[stat]))
	end
end

-- Sets MaxAmmo from the player's Ammo level. refill: fill the magazine;
-- otherwise add only the newly gained capacity.
function UpgradeService.applyMaxAmmo(player: Player, refill: boolean)
	local d = DataService.get(player)
	local level = if d then d.Weapons.PlasmaMG.Ammo else 0
	local newMax = GunneryConfig.GetMaxAmmo(level)
	local oldMax = player:GetAttribute("MaxAmmo")
	player:SetAttribute("MaxAmmo", newMax)
	if refill or typeof(oldMax) ~= "number" then
		player:SetAttribute("CurrentAmmo", newMax)
	else
		local current = player:GetAttribute("CurrentAmmo")
		player:SetAttribute("CurrentAmmo", math.min(newMax, (if typeof(current) == "number" then current else 0) + (newMax - oldMax)))
	end
end

function UpgradeService.purchase(player: Player, stat: UpgradeRules.Stat): (boolean, string)
	local d = DataService.get(player)
	if not d then
		return false, "Your save is still loading."
	end
	local level = d.Weapons.PlasmaMG[stat]
	local cost = UpgradeRules.costFor(stat, level)
	local ok, msg = UpgradeRules.check(DropService.aboard(player), level, d.Points, cost)
	if not ok then
		return false, msg :: string
	end
	if not DataService.spend(player, cost) then
		return false, "Not enough points."
	end
	DataService.update(player, function(data)
		data.Weapons.PlasmaMG[stat] += 1
		data.CareerPower += 1
	end)
	mirrorCosts(player)
	if stat == "Ammo" then
		UpgradeService.applyMaxAmmo(player, false)
	end
	return true, `{stat} upgraded to level {level + 1}.`
end

function UpgradeService.purchaseTurret(player: Player, stat: string): (boolean, string)
	local d = DataService.get(player)
	if not d then
		return false, "Your save is still loading."
	elseif not TurretRules.UPGRADES[stat] then
		return false, "There is no such upgrade."
	end
	local level = d.Turrets.LaserGun[stat]
	local points, xenite = TurretRules.price(level)
	local ok, msg = UpgradeRules.check(DropService.aboard(player), level, d.Points, points, TurretRules.MAX_LEVEL, d.Xenite, xenite)
	if not ok then
		return false, msg :: string
	end
	DataService.update(player, function(data)
		data.Points -= points
		data.Xenite -= xenite
		data.Turrets.LaserGun[stat] += 1
		data.CareerPower += 1
	end)
	return true, `Turret {stat} upgraded to level {level + 1}.`
end

local function setupPlayer(player: Player)
	player:SetAttribute("Reloading", false)
	UpgradeService.applyMaxAmmo(player, true)
	mirrorCosts(player)
end

function UpgradeService:Start()
	for stat, info in UpgradeRules.STATS do
		Net.on(info.remote, {}, function(player)
			local ok, msg = UpgradeService.purchase(player, stat :: any)
			if not ok then
				Net.fireClient(player, "UINotice", msg)
			end
		end, 4)
	end
	Net.on("UpgradeTurret", { "string" }, function(player, stat)
		local ok, msg = UpgradeService.purchaseTurret(player, stat)
		if not ok then
			Net.fireClient(player, "UINotice", msg)
		end
	end, 4)
	DataService.onLoaded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		if DataService.isLoaded(player) then
			setupPlayer(player)
		end
	end
end

return UpgradeService
