--!strict
return function(Shared: any)
	local Net = require(Shared.Net) :: any
	local v = Net._validArgs
	return {
		["accepts a matching number"] = function(t)
			t.ok(v({ "number" }, { 5 }, 1))
		end,
		["rejects NaN"] = function(t)
			t.ok(not v({ "number" }, { 0 / 0 }, 1))
		end,
		["rejects infinity"] = function(t)
			t.ok(not v({ "number" }, { math.huge }, 1))
			t.ok(not v({ "number" }, { -math.huge }, 1))
		end,
		["rejects extra arguments"] = function(t)
			t.ok(not v({ "boolean" }, { true, 1 }, 2))
		end,
		["'any' skips the check, even for nil"] = function(t)
			t.ok(v({ "any", "string" }, { nil, "x" }, 2))
		end,
		["rejects the wrong type"] = function(t)
			t.ok(not v({ "boolean" }, { "true" }, 1))
		end,
		["every existing remote name is declared"] = function(t)
			for _, name in { "Deploy", "SetPaused", "CallPortal", "RunResult", "UpgradeDamage", "UpgradeFireRate", "UpgradeAmmo",
				"UpgradeReloadSpeed", "UINotice", "PointsGained", "HitConfirmed", "EnemyDamaged", "FireGun", "ReloadGun", "TracerShot" } do
				t.ok(Net.REMOTES[name], name)
			end
		end,
		["capsule drop remotes are declared"] = function(t)
			t.ok(Net.REMOTES.CapsuleDrop, "CapsuleDrop")
			t.ok(Net.REMOTES.DropDone, "DropDone")
		end,
		["requiring in Edit creates no remotes"] = function(t)
			t.eq(Net._ensured, false)
		end,
	}
end
