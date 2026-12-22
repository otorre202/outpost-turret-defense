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
			for _, id in { "launch", "pass" } do
				local g = G.shot(id, 0.5)
				t.eq(g.clock, "night", id)
				t.eq(g.atmosphere, 0, id)
				t.ok(g.tint.B > g.tint.R, id .. " is cold")
				t.ok(g.sun ~= nil and g.contrast <= 0.2, id .. ": a real sun on the hull, and shadows that aren't crushed to black")
				t.ok(g.space.Ambient.B < 0.15 and g.space.Brightness >= 4, id .. ": one hard sun on black")
				t.eq(g.space.ColorShift_Top, Color3.new(), id .. ": the map's orange shift doesn't tint the pod")
			end
		end,
		["entry stays in space; the heat is in the effects, not the grade (user reference 2026-12-20)"] = function(t)
			local a, b = G.shot("entry", 0), G.shot("entry", 1)
			for _, g in { a, b } do
				t.eq(g.clock, "night", "space sky and the planet's edge, still above the atmosphere")
				t.eq(g.atmosphere, 0, "no map haze before the cut")
				t.ok(math.abs(g.tint.R - g.tint.B) < 0.1, "no orange cast over the whole frame")
			end
			t.ok(b.exposure > a.exposure and b.exposure <= 0.6, "brightens toward the flash")
			t.ok(b.saturation >= 0.2, "colour comes back: blue planet edge, orange-pink plasma")
		end,
		["live shots use the map's twilight with a warm grade"] = function(t)
			for _, id in { "herowide", "slam", "hatch", "hero", "unknown" } do
				local g = G.shot(id, 0)
				t.eq(g.clock, "map", id)
				t.eq(g.sun, nil, id .. " keeps the map's own sun")
				t.eq(g.space, nil, id .. " keeps the map's own light")
				t.ok(g.exposure <= 0, id .. " is never pushed brighter than the map")
				t.eq(g.atmosphere, 1, id)
				t.ok(g.tint.R >= g.tint.B, id .. " is warm")
			end
		end,
		["the close-up on the soldier is held back so a light avatar isn't blown out (2026-12-21)"] = function(t)
			local g = G.shot("hero", 0)
			t.ok(g.exposure <= -0.2 and g.contrast <= 0.1, "darker and softer than the wide shots")
		end,
	}
end
