--!strict
-- CinematicGrade: per-shot grade and the white-flash cut (spec: capsule drop intro, "Lighting and colour").
return function(Shared: any)
	local G = require(Shared.Rules.CinematicGrade) :: any
	local CUT = 4.4
	return {
		["flash is off before the rise and full white at the cut"] = function(t)
			t.eq(G.flash(CUT - 1, CUT), 0)
			t.near(G.flash(CUT - G.FLASH.rise, CUT), 0, 1e-9, "rise starts at 0")
			t.near(G.flash(CUT - G.FLASH.rise / 2, CUT), 0.125, 1e-6, "ease-in: slow start (u^3)")
			t.eq(G.flash(CUT, CUT), 1)
			t.eq(G.flash(CUT + G.FLASH.hold * 0.9, CUT), 1, "held white while the cut happens")
		end,
		["flash decays fast after the hold and ends at 0"] = function(t)
			t.near(G.flash(CUT + G.FLASH.hold + G.FLASH.decay / 2, CUT), 0.25, 1e-6, "(1-u)^2")
			t.near(G.flash(CUT + G.FLASH.hold + G.FLASH.decay, CUT), 0, 1e-9)
			t.eq(G.flash(CUT + 5, CUT), 0)
		end,
		["flash rises monotonically and stays in 0..1"] = function(t)
			local last = -1
			for i = 0, 100 do
				local v = G.flash(CUT - G.FLASH.rise + i * G.FLASH.rise / 100, CUT)
				t.ok(v >= last and v >= 0 and v <= 1, `step {i}: {v}`)
				last = v
			end
		end,
		["space shots: night sky, no atmosphere, cold"] = function(t)
			for _, id in { "establish", "space" } do
				local g = G.shot(id, 0.5)
				t.eq(g.clock, "night", id)
				t.eq(g.atmosphere, 0, id)
				t.ok(g.tint.B > g.tint.R, id .. " is cold")
			end
		end,
		["entry heats from cold to white-hot exposure as it nears the cut"] = function(t)
			local a, b = G.shot("entry", 0), G.shot("entry", 1)
			t.near(a.exposure, -0.3, 1e-6)
			t.near(b.exposure, 1.0, 1e-6)
			t.near(b.atmosphere, 1, 1e-6)
			t.ok(b.tint.R > b.tint.B, "hot at the cut")
			t.eq(a.clock, "map")
		end,
		["live shots use the map's twilight with a warm grade"] = function(t)
			for _, id in { "herowide", "slam", "hatch", "hero", "unknown" } do
				local g = G.shot(id, 0)
				t.eq(g.clock, "map", id)
				t.eq(g.exposure, 0, id)
				t.eq(g.atmosphere, 1, id)
				t.ok(g.tint.R >= g.tint.B, id .. " is warm")
			end
		end,
	}
end
