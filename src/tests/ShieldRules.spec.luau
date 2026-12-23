--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.ShieldRules) :: any
	local middle, R = Vector3.new(4, 1, -6), Rules.RADIUS
	local function out(x: number, y: number, z: number): Vector3
		return middle + Vector3.new(x, y, z)
	end
	return {
		["a bolt from outside stops on the dome, where it first touches it"] = function(t)
			local at = Rules.enters(out(R + 10, 3, 0), out(R - 10, 3, 0), middle)
			t.ok(at and math.abs((at - middle).Magnitude - R) < 1e-2 and at.X > middle.X)
			local through = Rules.enters(out(-R - 30, 2, 5), out(R + 30, 2, 5), middle) -- one long step right across
			t.ok(through and through.X < middle.X, "the near side")
		end,
		["what starts inside flies on: yours out, and theirs once they are in"] = function(t)
			t.eq(Rules.enters(out(3, 2, 0), out(R + 20, 2, 0), middle), nil)
			t.eq(Rules.enters(out(3, 2, 0), out(-3, 2, 0), middle), nil)
		end,
		["a bolt that misses the dome, stops short of it or flies away is not touched"] = function(t)
			t.eq(Rules.enters(out(R + 10, R + 1, 0), out(-R, R + 1, 0), middle), nil)
			t.eq(Rules.enters(out(R + 10, 1, 0), out(R + 2, 1, 0), middle), nil)
			t.eq(Rules.enters(out(R + 1, 1, 0), out(R + 9, 1, 0), middle), nil)
			t.eq(Rules.enters(out(R + 1, 1, 0), out(R + 1, 1, 0), middle), nil, "no length")
		end,
		["it burns whoever is inside"] = function(t)
			t.eq(Rules.inside(out(R - 1, 0, 0), middle), true)
			t.eq(Rules.inside(out(0, 0, R + 0.1), middle), false)
		end,
		["troopers walk into it: it is wider than the ring they fight from"] = function(t)
			t.ok(R > (require(Shared.Rules.TrooperRules) :: any).RING)
		end,
		["it is one for the whole run"] = function(t)
			local kind = (require(Shared.Rules.TurretRules) :: any).KINDS.Shield
			t.ok(kind and kind.once == true and kind.health == Rules.HEALTH)
		end,
	}
end
