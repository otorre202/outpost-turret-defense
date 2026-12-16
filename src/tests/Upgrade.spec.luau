--!strict
return function(Shared: any)
	local U = require(Shared.Rules.UpgradeRules) :: any
	local G = require(game:GetService("ReplicatedStorage"):WaitForChild("GunneryConfig")) :: any
	return {
		["costFor starts at 100 for Damage/FireRate and 80 for Ammo/Reload"] = function(t)
			t.eq(U.costFor("Damage", 0), 100)
			t.eq(U.costFor("FireRate", 0), 100)
			t.eq(U.costFor("Ammo", 0), 80)
			t.eq(U.costFor("Reload", 0), 80)
		end,
		["costFor applies NextCost once per level"] = function(t)
			t.eq(U.costFor("Damage", 2), G.NextCost(G.NextCost(100)))
		end,
		["check refuses outside Intermission"] = function(t)
			local ok, msg = U.check("Wave", 0, 9999, 100)
			t.eq(ok, false)
			t.eq(msg, "Upgrades are only available between waves.")
		end,
		["check refuses at max level"] = function(t)
			local ok, msg = U.check("Intermission", G.MaxLevel, 9999, 100)
			t.eq(ok, false)
			t.eq(msg, "That upgrade is already maxed out.")
		end,
		["check refuses without enough points"] = function(t)
			local ok, msg = U.check("Intermission", 0, 99, 100)
			t.eq(ok, false)
			t.eq(msg, "Not enough points.")
		end,
		["check allows a valid purchase"] = function(t)
			t.eq((U.check("Intermission", 0, 100, 100)), true)
		end,
		["STATS lists the four upgrades with their remotes"] = function(t)
			t.eq(U.STATS.Damage.remote, "UpgradeDamage")
			t.eq(U.STATS.FireRate.remote, "UpgradeFireRate")
			t.eq(U.STATS.Ammo.remote, "UpgradeAmmo")
			t.eq(U.STATS.Reload.remote, "UpgradeReloadSpeed")
		end,
	}
end
