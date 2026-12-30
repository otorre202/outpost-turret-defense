--!strict
return function(Shared: any)
	local R = require(Shared.Rules.ArmorRules) :: any
	local Jet = require(Shared.Rules.JetRules) :: any
	return {
		["every suit takes more, costs more and comes later than the one before"] = function(t)
			for i = 2, #R.LIST do
				local a, b = R.LIST[i - 1], R.LIST[i]
				t.ok(b.armor > a.armor and b.points > a.points and b.level > a.level and b.xenite >= a.xenite, b.id)
			end
		end,
		["bought in order, and only when you can"] = function(t)
			t.eq(R.buy(1, 3, 9999, 99), nil)
			t.eq(R.buy(1, 4, 799, 0), nil)
			t.eq(R.buy(1, 4, 800, 0).id, "Specialist")
			t.eq(R.buy(2, 8, 2000, 1), nil)
			t.eq(R.buy(6, 99, 1e9, 1e9), nil)
		end,
		["a broken number is the first suit"] = function(t)
			t.eq(R.tier(nil), 1)
			t.eq(R.tier(0 / 0), 1)
			t.eq(R.tier(99), 6)
		end,
		["a jet trooper keeps to its ring, and dives past you"] = function(t)
			local prey = Vector3.new(5, 0, 5)
			for _, at in { Vector3.new(80, 12, 0), Vector3.new(5, 12, 5) } do
				t.near((Jet.orbit(at, prey, 1) - prey).Magnitude, Jet.RING, 1e-3)
			end
			t.near((Jet.dive(Vector3.new(-20, 12, 5), prey) - Vector3.new(7.5, 0, 5)).Magnitude, 0, 1e-3)
			t.eq(Jet.most(1), 0)
		end,
	}
end
