--!strict
return function(Shared: any)
	local R = require(Shared.Rules.PhaseRules) :: any
	return {
		["canStart only in Intermission or Tutorial when not paused"] = function(t)
			t.eq(R.canStart("Intermission", false), true)
			t.eq(R.canStart("Tutorial", false), true)
			t.eq(R.canStart("Wave", false), false)
			t.eq(R.canStart("Defeat", false), false)
			t.eq(R.canStart("Intermission", true), false)
		end,
		["allReady needs every present player ready"] = function(t)
			t.eq(R.allReady({ [1] = true }, { 1, 2 }), false)
			t.eq(R.allReady({ [1] = true, [2] = true }, { 1, 2 }), true)
		end,
		["allReady is false with nobody present"] = function(t)
			t.eq(R.allReady({}, {}), false)
		end,
		["allReady ignores a ready flag left by a player who left"] = function(t)
			t.eq(R.allReady({ [1] = true, [2] = true }, { 1 }), true)
			t.eq(R.allReady({ [2] = true }, { 1 }), false)
		end,
		["applyCoreDamage floors at 50 in the Tutorial"] = function(t)
			t.eq(R.applyCoreDamage("Tutorial", 55, 20), 50)
			t.eq(R.applyCoreDamage("Tutorial", 50, 20), 50)
		end,
		["applyCoreDamage floors at 0 elsewhere"] = function(t)
			t.eq(R.applyCoreDamage("Wave", 10, 20), 0)
			t.eq(R.applyCoreDamage("Wave", 100, 5), 95)
		end,
		["retreatDue when the wave timer runs out"] = function(t)
			t.eq(R.retreatDue(149, 1), false)
			t.eq(R.retreatDue(150, 1), true)
			t.eq(R.retreatDue(299, 40), false)
			t.eq(R.retreatDue(300, 40), true)
		end,
		["spawnDue stops spawning at 75% of the timer"] = function(t)
			t.eq(R.spawnDue(112, 1), true)
			t.eq(R.spawnDue(112.5, 1), false)
		end,
		["robotCount scales with the wave and co-op budget"] = function(t)
			t.eq(R.robotCount(1, 1), 7)
			t.eq(R.robotCount(1, 2), 11) -- 7 x 1.6 = 11.2 -> 11
			t.eq(R.robotCount(20, 1), 28)
		end,
		["deploy: everyone aboard gathers and drops together; joining a partner on the planet drops at once"] = function(t)
			t.eq(R.deployMode({ [1] = true, [2] = true }, { 1, 2 }), "gather")
			t.eq(R.deployMode({ [1] = true }, { 1 }), "gather") -- solo
			t.eq(R.deployMode({ [2] = true }, { 1, 2 }), "now") -- player 1 is already down there
			t.eq(R.deployMode({ [3] = true, [1] = true }, { 1 }), "gather") -- flags of players who left are ignored
		end,
	}
end
