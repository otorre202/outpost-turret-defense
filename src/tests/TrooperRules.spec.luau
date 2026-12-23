--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.TrooperRules) :: any
	local prey = Vector3.new(10, 3, 5)
	local function away(p: Vector3): number
		return ((p - prey) * Vector3.new(1, 0, 1)).Magnitude
	end
	return {
		["it closes in between bursts, and stops at its ring"] = function(t)
			t.near(away(Rules.step(prey + Vector3.new(0, 0, 50), prey, 0)), 50 - Rules.ADVANCE, 1e-3)
			t.near(away(Rules.step(prey + Vector3.new(0, 0, 20), prey, 0)), Rules.RING, 1e-3)
			t.near(away(Rules.step(prey + Vector3.new(0, 0, 4), prey, 0)), Rules.RING, 1e-3, "backs off when you rush it")
		end,
		["it circles to the side it chose"] = function(t)
			local from = prey + Vector3.new(0, 0, 40)
			local a, b = Rules.step(from, prey, 1), Rules.step(from, prey, -1)
			t.ok(a.X * b.X < 0 or (a.X - prey.X) * (b.X - prey.X) < 0, "two sides")
			t.near(away(a), away(b), 1e-3)
		end,
		["standing on top of you gives a place, not NaN"] = function(t)
			local p = Rules.step(prey, prey, 1)
			t.ok(p == p)
			t.near(away(p), Rules.RING, 1e-3)
		end,
		["its ring is inside a turret's reach"] = function(t)
			t.ok(Rules.RING < (require(Shared.Rules.TurretRules) :: any).RANGE - 5)
		end,
		["scatter keeps the direction a direction, within its cone"] = function(t)
			for i = 0, 8 do
				local d = Rules.scatter(Vector3.new(0, 0.2, -1), i / 8, 1)
				t.near(d.Magnitude, 1, 1e-4)
				t.ok(math.deg(d:Angle(Vector3.new(0, 0.2, -1))) <= Rules.SPREAD + 0.01)
			end
			t.ok(Rules.scatter(Vector3.yAxis, 0.3, 1) == Rules.scatter(Vector3.yAxis, 0.3, 1), "straight up works too")
		end,
		["it leads by as much as it is told"] = function(t)
			local from, at = Vector3.zero, Vector3.new(0, 0, -Rules.BOLT) -- one second of flight
			t.eq(Rules.lead(from, at, Vector3.new(8, 0, 0), 0), at)
			t.near(Rules.lead(from, at, Vector3.new(8, 5, 0), 1).X, 8, 1e-3)
			t.near(Rules.lead(from, at, Vector3.new(8, 5, 0), 1).Y, 0, 1e-3, "a jump is not led")
		end,
		["a bolt that passes near enough has hit"] = function(t)
			t.eq(Rules.passes(Vector3.zero, Vector3.new(10, 0, 0), Vector3.new(5, 1, 0), 1.5), true)
			t.eq(Rules.passes(Vector3.zero, Vector3.new(10, 0, 0), Vector3.new(5, 2, 0), 1.5), false)
			t.eq(Rules.passes(Vector3.zero, Vector3.new(10, 0, 0), Vector3.new(12, 0, 0), 1.5), false)
			t.eq(Rules.passes(Vector3.zero, Vector3.zero, Vector3.new(1, 0, 0), 1.5), true)
		end,
		["they keep apart: a goal next to another trooper moves away from it"] = function(t)
			local goal = Vector3.new(0, 0, 0)
			local moved = Rules.apart(goal, { Vector3.new(2, 0, 0), Vector3.new(50, 0, 0) })
			t.near((moved - Vector3.new(2, 0, 0)).Magnitude, Rules.SPACE, 1e-3)
			t.ok(moved.X < 0, "away, not through")
			t.eq(Rules.apart(goal, { Vector3.new(0, 0, 30) }), goal, "far ones don't matter")
			local on = Rules.apart(goal, { goal })
			t.ok(on == on and on ~= goal, "exactly on top: somewhere, not NaN")
		end,
		["a dodge goes across your aim, both ways"] = function(t)
			local from = prey + Vector3.new(0, 0, 40)
			local a, b = Rules.dodge(from, prey, 1), Rules.dodge(from, prey, -1)
			t.near((a - from):Dot((prey - from).Unit), 0, 1e-3)
			t.near((a - from).Magnitude, Rules.DODGE_FAR, 1e-3)
			t.ok((a - from):Dot(b - from) < 0)
		end,
	}
end
