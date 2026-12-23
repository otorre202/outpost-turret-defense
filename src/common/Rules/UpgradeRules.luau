--!strict
-- Per-player PlasmaMG upgrades: names, costs and the purchase check.
-- Shared so the server decides and the UI can show the same costs.
local GunneryConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GunneryConfig")) :: any

local UpgradeRules = {}

export type Stat = "Damage" | "FireRate" | "Ammo" | "Reload"

UpgradeRules.STATS = table.freeze({
	Damage = table.freeze({ base = 100, remote = "UpgradeDamage", attr = "DamageLevel", costAttr = "DamageCost" }),
	FireRate = table.freeze({ base = 100, remote = "UpgradeFireRate", attr = "FireRateLevel", costAttr = "FireRateCost" }),
	Ammo = table.freeze({ base = 80, remote = "UpgradeAmmo", attr = "AmmoLevel", costAttr = "AmmoCost" }),
	Reload = table.freeze({ base = 80, remote = "UpgradeReloadSpeed", attr = "ReloadLevel", costAttr = "ReloadCost" }),
})

function UpgradeRules.costFor(stat: Stat, level: number): number
	local cost = UpgradeRules.STATS[stat].base
	for _ = 1, level do
		cost = GunneryConfig.NextCost(cost)
	end
	return cost
end

-- maxLevel: the gun's when not given.
function UpgradeRules.check(aboard: boolean, level: number, points: number, cost: number, maxLevel: number?, xenite: number?, xeniteCost: number?): (boolean, string?)
	if not aboard then
		return false, "Upgrades are only available aboard the Long Watch."
	elseif level >= (maxLevel or GunneryConfig.MaxLevel) then
		return false, "That upgrade is already maxed out."
	elseif points < cost then
		return false, "Not enough points."
	elseif (xenite or 0) < (xeniteCost or 0) then
		return false, "Not enough Xenite. Elite enemies drop it."
	end
	return true, nil
end

return UpgradeRules
