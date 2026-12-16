--!strict
return function(Shared: any)
	local C = require(Shared.Config.GameConfig) :: any
	return {
		["waveDuration starts at 150 s, adds 10 s a wave, caps at 300"] = function(t)
			t.eq(C.waveDuration(1), 150)
			t.eq(C.waveDuration(5), 190)
			t.eq(C.waveDuration(16), 300)
			t.eq(C.waveDuration(40), 300)
		end,
		["spawnCutoff is 75% of the wave timer"] = function(t)
			t.eq(C.spawnCutoff(1), 112.5)
		end,
		["enemyLevel adds a level per 10 career power"] = function(t)
			t.eq(C.enemyLevel(3, 0), 3)
			t.eq(C.enemyLevel(3, 25), 5)
		end,
		["coopScale is 1x solo and 1.6 budget / 1.25 health for two"] = function(t)
			t.eq(C.coopScale(1).budget, 1)
			t.eq(C.coopScale(1).health, 1)
			t.eq(C.coopScale(2).budget, 1.6)
			t.eq(C.coopScale(2).health, 1.25)
		end,
		["rewards follow 50 + 15 x wave and the kill table"] = function(t)
			t.eq(C.waveSurviveReward(4), 110)
			t.eq(C.KILL_REWARD.Trooper, 10)
			t.eq(C.KILL_REWARD.Heavy, 25)
			t.eq(C.KILL_REWARD.Tank, 60)
			t.eq(C.KILL_REWARD.Dropship, 120)
		end,
		["milestone every 5 gives points and ammo, no strafe chance"] = function(t)
			local m = C.milestone(5)
			t.ok(m.ammoRefill)
			t.eq(m.bonusPoints, 200)
			t.eq(m.strafeChance, 0)
			t.ok(not m.bombingRun)
		end,
		["milestone every 10 adds a 25% strafe chance, every 25 a bombing run"] = function(t)
			t.eq(C.milestone(10).strafeChance, 0.25)
			t.ok(C.milestone(25).bombingRun)
		end,
		["non-milestone waves give nothing"] = function(t)
			local m = C.milestone(7)
			t.eq(m.bonusPoints, 0)
			t.ok(not m.ammoRefill)
		end,
		["armorMax is 50 + 20 per level, capped at 150"] = function(t)
			t.eq(C.armorMax(0), 50)
			t.eq(C.armorMax(5), 150)
			t.eq(C.armorMax(9), 150)
		end,
		["constants"] = function(t)
			t.eq(C.TUTORIAL_CORE_FLOOR, 50)
			t.eq(C.MAX_PLAYERS, 2)
		end,
	}
end
