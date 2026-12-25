--!strict
return function(Shared: any)
	local U = require(Shared.Rules.UpgradeRules) :: any
	return {
		["check refuses on the planet"] = function(t)
			local ok, msg = U.check(false, 0, 9999, 100, 5)
			t.eq(ok, false)
			t.eq(msg, "Upgrades are only available aboard the Long Watch.")
		end,
		["check refuses at max level"] = function(t)
			local ok, msg = U.check(true, 5, 9999, 100, 5)
			t.eq(ok, false)
			t.eq(msg, "That upgrade is already maxed out.")
		end,
		["check refuses without enough points"] = function(t)
			local ok, msg = U.check(true, 0, 99, 100, 5)
			t.eq(ok, false)
			t.eq(msg, "Not enough points.")
		end,
		["check allows a valid purchase"] = function(t)
			t.eq((U.check(true, 0, 100, 100, 5)), true)
		end,
		["check goes by the ceiling and the Xenite price it is given"] = function(t)
			t.eq((U.check(true, 4, 500, 500, 5, 2, 2)), true)
			t.eq((U.check(true, 5, 9999, 500, 5, 9, 0)), false)
			local ok, msg = U.check(true, 4, 500, 500, 5, 1, 2)
			t.eq(ok, false)
			t.eq(msg, "Not enough Xenite. Elite enemies drop it.")
		end,
	}
end
