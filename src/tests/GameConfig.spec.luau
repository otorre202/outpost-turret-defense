--!strict
return function(Shared: any)
	local C = require(Shared.Config.GameConfig) :: any
	return {
		["coopScale is 1x solo and 1.6 budget / 1.25 health for two"] = function(t)
			t.eq(C.coopScale(1).budget, 1)
			t.eq(C.coopScale(1).health, 1)
			t.eq(C.coopScale(2).budget, 1.6)
			t.eq(C.coopScale(2).health, 1.25)
		end,
		["kill rewards"] = function(t)
			t.eq(C.KILL_REWARD.Trooper, 10)
			t.eq(C.KILL_REWARD.Heavy, 25)
			t.eq(C.KILL_REWARD.Tank, 60)
			t.eq(C.KILL_REWARD.Dropship, 120)
		end,
		["armorMax is 50 + 20 per level, capped at 150"] = function(t)
			t.eq(C.armorMax(0), 50)
			t.eq(C.armorMax(5), 150)
			t.eq(C.armorMax(9), 150)
		end,
		["constants"] = function(t)
			t.eq(C.MAX_PLAYERS, 2)
		end,
	}
end
