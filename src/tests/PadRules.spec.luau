--!strict
return function(Shared: any)
	local P = require(Shared.Rules.PadRules) :: any
	return {
		["a button is called what is printed on it"] = function(t)
			t.eq(P.word("ButtonX", false), "X")
			t.eq(P.word("ButtonX", true), "Square")
			t.eq(P.word("ButtonR2", true), "R2")
			t.eq(P.word("DPadLeft", true), "D-pad left")
		end,
		["nothing in the fight shares a button"] = function(t)
			local seen = { ButtonA = true } -- jump
			for _, key in { P.FIRE, P.AIM, P.RELOAD, P.SWAP, P.RUN, P.LOW, P.MENU, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadDown, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonR3 } do
				t.ok(not seen[key.Name], key.Name)
				seen[key.Name] = true
			end
		end,
		["the view turns slower near an enemy and on the sights, never backwards and never stuck"] = function(t)
			t.eq(P.pace(nil, 1), 1)
			t.eq(P.pace(P.NEAR + 3, 1), 1)
			t.near(P.pace(0, 1), P.SLOWEST)
			t.ok(P.pace(1, 1) < P.pace(3, 1))
			t.near(P.pace(nil, 0.6), 0.6)
			t.ok(P.pace(0, 0.4) > 0.15)
		end,
		["turning past the back goes the short way round"] = function(t)
			t.near(P.turn(math.rad(170), math.rad(-170)), math.rad(20), 1e-6)
			t.near(P.turn(math.rad(-170), math.rad(170)), math.rad(-20), 1e-6)
			local yaw, pitch = P.angles(Vector3.new(0, 1, -1))
			t.near(yaw, 0)
			t.near(math.deg(pitch), 45, 1e-3)
		end,
	}
end
