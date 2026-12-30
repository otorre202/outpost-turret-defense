--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.BlastRules) :: any
	return {
		["a blast is nearly full size within 8 frames, and never shrinks"] = function(t)
			t.eq(Rules.size(0), Rules.START)
			t.ok(Rules.size(8 / 60) > 0.85, tostring(Rules.size(8 / 60)))
			local last = 0
			for f = 0, 120 do
				t.ok(Rules.size(f / 60) >= last and Rules.size(f / 60) <= 1)
				last = Rules.size(f / 60)
			end
		end,
		["what goes off decides the shape, and nothing throws earth up in the air"] = function(t)
			t.eq(Rules.kind(nil, true), "Fire")
			t.eq(Rules.kind("Ground", true), "Ground")
			t.eq(Rules.kind("Fuel", false), "Air")
			t.eq(Rules.kind("nonsense", true), "Fire")
			t.eq(Rules.KINDS.Air.dirt + Rules.KINDS.Air.dust, 0)
			t.ok(Rules.KINDS.Ground.fire < Rules.KINDS.Fire.fire and Rules.KINDS.Ground.dirt > Rules.KINDS.Fire.dirt)
		end,
		["its light holds while the fire burns, then goes out"] = function(t)
			t.eq(Rules.light(0), 1)
			t.eq(Rules.light(3 / 60), 1)
			t.ok(Rules.light(26 / 60) > 0.3, "still lit at frame 26")
			t.eq(Rules.light(1), 0)
			for f = 0, 80 do
				local share = Rules.light(f / 60)
				t.ok(share >= 0 and share <= 1, `frame {f}: {share}`)
			end
		end,
		["the light cools from white to orange"] = function(t)
			local _, first = Rules.light(0)
			local _, late = Rules.light(40 / 60)
			t.ok(first.B > 0.9 and late.B < 0.3 and late.R > 0.9)
		end,
		["the smoke of one right next to you is thin, of one further off it isn't"] = function(t)
			t.eq(Rules.veil(0, 14), 1)
			t.eq(Rules.veil(14 * Rules.CLOSE, 14), 0)
			t.eq(Rules.veil(500, 14), 0)
			t.eq(Rules.veil(1.5 * 14, 14), 1)
			t.ok(Rules.veil(30, 14) > Rules.veil(40, 14))
			t.ok(Rules.VEIL >= 0.6 and Rules.VEIL < 1, "thin, but still smoke")
		end,
		["the fireball's foot stays on the ground while it grows"] = function(t)
			local width = 30
			local y, v, dt = Rules.size(0) * width / 2, Rules.lift(width), 1 / 600
			for i = 1, 300 do
				y += v * dt
				v *= 0.5 ^ (Rules.DRAG * dt)
				t.ok(math.abs(y - Rules.size(i * dt) * width / 2) < 0.3, `{i}: {y}`)
			end
		end,
	}
end
