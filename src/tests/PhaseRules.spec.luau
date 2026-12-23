--!strict
return function(Shared: any)
	local R = require(Shared.Rules.PhaseRules) :: any
	return {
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
		["deploy: together from the ship, straight down to a partner, never twice in one mission"] = function(t)
			t.eq(R.deploy("Ship", false), "ready")
			t.eq(R.deploy("Ship", true), "ready")
			for _, phase in { "Deploying", "OnPlanet", "Extracting" } do
				t.eq(R.deploy(phase, false), "join")
				t.eq(R.deploy(phase, true), "wait")
			end
		end,
	}
end
