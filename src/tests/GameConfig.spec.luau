--!strict
return function(Shared: any)
	local C = require(Shared.Config.GameConfig) :: any
	return {
		["coopScale is 1x solo, 1.6 budget / 1.25 health for two, and grows by less for the third and fourth"] = function(t)
			t.eq(C.coopScale(1).budget, 1)
			t.eq(C.coopScale(1).health, 1)
			t.eq(C.coopScale(2).budget, 1.6)
			t.eq(C.coopScale(2).health, 1.25)
			local budget, health = {}, {}
			for n = 1, C.MAX_PLAYERS do
				budget[n], health[n] = C.coopScale(n).budget, C.coopScale(n).health
			end
			for n = 3, C.MAX_PLAYERS do
				t.ok(budget[n] > budget[n - 1] and health[n] > health[n - 1], `{n} players meet more, and tougher`)
				t.ok(budget[n] / n < budget[n - 1] / (n - 1), `{n} players: fewer for each of them`)
			end
			t.eq(C.coopScale(0).budget, 1)
			t.eq(C.coopScale(9).budget, budget[4])
		end,
		["kill rewards"] = function(t)
			t.eq(C.KILL_REWARD.Trooper, 10)
			t.eq(C.KILL_REWARD.Heavy, 25)
			t.eq(C.KILL_REWARD.Tank, 60)
			t.eq(C.KILL_REWARD.Dropship, 60)
		end,
		["armorMax is 50 + 20 per level, capped at 150"] = function(t)
			t.eq(C.armorMax(0), 50)
			t.eq(C.armorMax(5), 150)
			t.eq(C.armorMax(9), 150)
		end,
		["constants"] = function(t)
			t.eq(C.MAX_PLAYERS, 4)
		end,
	}
end
