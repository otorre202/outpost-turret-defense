--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.GaitRules) :: any
	return {
		["a foot lands half a stance ahead of its hip and leaves as far behind it, at any speed"] = function(t)
			for _, speed in { 3, 9.5, 17 } do
				local long, down = Rules.cycle(speed)
				t.ok(math.abs(long * down - Rules.STANCE) < 1e-6, "the hip passes over it once")
				t.ok(math.abs(Rules.ahead(1, long, down) - Rules.STANCE / 2) < 1e-6)
				local spot = 0.3 * (1 - down) * long + Rules.ahead(0.3, long, down) -- the same place, whenever you ask
				t.ok(math.abs(spot - Rules.ahead(0, long, down)) < 1e-6)
			end
		end,
		["the two feet take turns"] = function(t)
			local _, down = Rules.cycle(10)
			for i = 0, 99 do
				local left, right = Rules.foot(i / 100, false, down), Rules.foot(i / 100, true, down)
				t.ok(not (left and right), "it runs: never both")
			end
			t.eq(Rules.foot(0, false, down), true)
			t.eq(Rules.foot(0.5, true, down), true)
		end,
		["a knee can always be placed"] = function(t)
			for _, far in { 0, 0.5, 1.6, 9 } do
				local along, off, d = Rules.knee(0.85, 0.8, far)
				t.ok(off == off and along == along and d < 1.65)
				t.ok(math.abs(math.sqrt(along * along + off * off) - 0.85) < 1e-3)
			end
		end,
	}
end
