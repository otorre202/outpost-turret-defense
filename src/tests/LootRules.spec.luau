--!strict
return function(Shared: any)
	local L, R = require(Shared.Rules.LootRules) :: any, require(Shared.Rules.RunRules) :: any
	return {
		["a piece comes out, lies there and ends in your hands"] = function(t)
			local from, rest, you = Vector3.new(0, 5, 0), Vector3.new(6, 0, 0), Vector3.new(40, 3, 10)
			t.ok((L.path(from, rest, you, 0) - from).Magnitude < 1e-3)
			t.ok((L.path(from, rest, you, L.UP + L.HOLD / 2) - rest).Magnitude < 1e-3)
			local at, done = L.path(from, rest, you, L.UP + L.HOLD + L.FLY + 0.01)
			t.ok(done and (at - you).Magnitude < 1e-3)
			t.eq(select(2, L.path(from, rest, you, L.UP + L.HOLD)), false)
		end,
		["loot goes into the haul, double with the power-up"] = function(t)
			local run = R.newRun()
			R.loot(run, L.of("Gold", 2))
			t.eq(run.haul, 2 * 18 * 8)
			t.eq(run.xenite, 4)
			t.eq(L.OF.Gold.points, 8, "the table itself stays")
		end,
		["the crawler comes between the core and the assault's reward, and pays most"] = function(t)
			t.ok(R.BOSS_AT >= 330 and R.BOSS_AT <= 420)
			t.ok(R.EVENTS.Boss.points > R.EVENTS.Assault.points)
		end,
	}
end
