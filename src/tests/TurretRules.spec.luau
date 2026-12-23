--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.TurretRules) :: any
	local at = CFrame.new(10, 0, 5) * CFrame.Angles(0, math.rad(90), 0) -- faces -X
	return {
		["bearings: ahead is 0, left is positive"] = function(t)
			local ahead, far = Rules.bearing(at, Vector3.new(-10, 3, 5))
			t.ok(math.abs(ahead) < 1e-3 and math.abs(far - 20) < 1e-3)
			local left = Rules.bearing(at, Vector3.new(10, 0, 25)) -- facing -X, left is +Z
			t.ok(math.abs(left - 90) < 1e-3, tostring(left))
		end,
		["the sweep covers the whole slice and never leaves it"] = function(t)
			local low, high = 0, 0
			for i = 0, 100 do
				local yaw = Rules.sweep(i / 20)
				low, high = math.min(low, yaw), math.max(high, yaw)
			end
			t.ok(math.abs(high - 60) < 1 and math.abs(low + 60) < 1)
		end,
		["it only notices what the sweep passes over, then holds on"] = function(t)
			t.eq(Rules.sees(40, 20, 0, false), false)
			t.eq(Rules.sees(40, 20, 35, false), true)
			t.eq(Rules.sees(40, 20, 0, true), true)
		end,
		["nothing outside the slice or past 30 studs, held or not"] = function(t)
			t.eq(Rules.sees(80, 20, 80, true), false)
			t.eq(Rules.sees(0, 30.1, 0, true), false)
			t.eq(Rules.sees(0, 30, 0, false), true)
		end,
		["right next to it, any side will do"] = function(t)
			t.eq(Rules.sees(170, 12, 0, false), true)
			t.eq(Rules.sees(170, 12.1, 0, true), false)
		end,
		["it turns at its own speed and stops on the target"] = function(t)
			t.eq(Rules.turn(0, 60, 0.1), 24)
			t.eq(Rules.turn(50, 60, 0.1), 60)
			t.eq(Rules.turn(0, -60, 0.1), -24)
		end,
	}
end
