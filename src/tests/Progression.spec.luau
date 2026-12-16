--!strict
return function(Shared: any)
	local P = require(Shared.Config.Progression) :: any
	return {
		["xpToNext is 100 + 50 per level after the first"] = function(t)
			t.eq(P.xpToNext(1), 100)
			t.eq(P.xpToNext(2), 150)
		end,
		["addXP crosses one level and keeps the leftover"] = function(t)
			local l, x = P.addXP(1, 90, 70)
			t.eq(l, 2)
			t.eq(x, 60)
		end,
		["addXP crosses several levels at once"] = function(t)
			local l, x = P.addXP(1, 0, 260)
			t.eq(l, 3)
			t.eq(x, 10)
		end,
		["addXP below the threshold stays on the level"] = function(t)
			local l, x = P.addXP(4, 10, 5)
			t.eq(l, 4)
			t.eq(x, 15)
		end,
	}
end
