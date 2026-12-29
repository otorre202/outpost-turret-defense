--!strict
return function(Shared: any)
	local C, R = require(Shared.Rules.ChainRules) :: any, require(Shared.Rules.RunRules) :: any
	return {
		["a kill in time is a link, a late one starts over"] = function(t)
			t.eq(C.add(3, 5, 5), 4)
			t.eq(C.add(3, 5.1, 5), 1)
			t.eq(C.add(0, math.huge, 5), 1)
		end,
		["each link pays more, up to a cap, and the first pays nothing"] = function(t)
			t.eq(C.bonus(1), 0)
			t.eq(C.bonus(2), 2)
			t.eq(C.bonus(500), C.MOST)
		end,
		["the note never goes down and stops rising"] = function(t)
			t.eq(C.pitch(1), 1)
			for n = 2, 40 do
				t.ok(C.pitch(n) >= C.pitch(n - 1) and C.pitch(n) <= 4, tostring(n))
			end
		end,
		["the run keeps its longest chain and banks the links"] = function(t)
			local run = R.newRun()
			R.link(run, 10, 5)
			R.link(run, 12, 5)
			local n, more = R.link(run, 14, 5)
			t.eq(n, 3)
			t.eq(more, 4)
			t.eq(R.link(run, 60, 5), 1)
			t.eq(run.best, 3)
			t.eq(run.haul, 6)
			t.eq(run.xp, 6)
			t.eq(run.kills, 4)
		end,
	}
end
