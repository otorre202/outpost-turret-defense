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
		["a pod is shut when somebody else has it, or when pressing it would only be refused"] = function(t)
			t.eq(R.shut("Ship", false, nil, 1), nil)
			t.eq(R.shut("Ship", false, 1, 1), nil)
			t.eq(R.shut("Ship", false, 2, 1), "TAKEN")
			t.eq(R.shut("OnPlanet", false, nil, 1), nil)
			t.eq(R.shut("OnPlanet", true, nil, 1), "SQUAD STILL OUT")
			t.eq(R.shut("Deploying", false, nil, 1), "LAUNCHING")
		end,
	}
end
