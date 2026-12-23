--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.MortarRules) :: any
	local pivot = Vector3.new(10, 6, -4)
	return {
		["a round lands where you pointed, near or far, up or down"] = function(t)
			for _, spot in { Vector3.new(28, 2, -4), Vector3.new(-60, 14, -90), Vector3.new(10, -3, 120) } do
				local from, speed, time = Rules.solve(pivot, spot)
				t.ok((Rules.at(from, speed, time) - spot).Magnitude < 1e-2, tostring(spot))
				t.ok(math.abs((from - pivot).Magnitude - Rules.BARREL) < 1e-2)
			end
		end,
		["the tube points along the shot, always well up"] = function(t)
			for _, away in { Rules.CLOSE, 60, Rules.RANGE } do
				local from, speed = Rules.solve(pivot, pivot + Vector3.new(away, -4, 0))
				t.ok((from - pivot).Unit:Dot(speed.Unit) > 0.9999)
				t.ok(speed.Unit.Y > 0.7, `{away} studs`)
			end
		end,
		["a spot out of reach is pulled to the edge, the same way"] = function(t)
			local far = Rules.reach(pivot, pivot + Vector3.new(500, 9, 0))
			t.ok((far - (pivot + Vector3.new(Rules.RANGE, 0, 0))).Magnitude < 1e-3)
			local close = Rules.reach(pivot, pivot + Vector3.new(0, 0, 2))
			t.ok((close - (pivot + Vector3.new(0, 0, Rules.CLOSE))).Magnitude < 1e-3)
			t.ok(Rules.reach(pivot, pivot).Magnitude < 1e4) -- straight down: still a real place
		end,
		["it kills a trooper in the middle, hurts at the edge, and not past it"] = function(t)
			t.ok(Rules.damage(0) >= 70)
			t.ok(Rules.damage(Rules.SPLASH) > 20 and Rules.damage(Rules.SPLASH) < 70)
			t.eq(Rules.damage(Rules.SPLASH + 0.1), 0)
		end,
	}
end
