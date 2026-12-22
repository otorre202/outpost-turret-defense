--!strict
-- DropFilm: the staged space half of the drop (spec: capsule drop intro, "Space sequence").
return function(Shared: any)
	local F = require(Shared.Rules.DropFilm) :: any
	local T = F.T
	return {
		["the pod sits still until release, then only gets faster"] = function(t)
			t.ok((F.position(T.release) - F.position(0)).Magnitude < 1e-3, "clamped")
			local last = -1
			for i = 0, 100 do
				local v = F.speed(i / 100 * T.cut)
				t.ok(v >= last, "never slows in space")
				last = v
			end
		end,
		["one continuous path: no jump across the camera cuts"] = function(t)
			for i = 0, math.floor(T.cut * 60) do
				local s = i / 60
				t.ok((F.position(s + 1 / 60) - F.position(s)).Magnitude < 3, `step at {s}`)
			end
		end,
		["it closes on the planet but never touches it"] = function(t)
			local a, b = (F.position(0) - F.PLANET).Magnitude, (F.position(T.cut) - F.PLANET).Magnitude
			t.ok(b < a - 200, "clearly nearer at the end")
			t.ok(b > F.PLANET_RADIUS + 20, "above the surface at the cut")
		end,
		["every camera sees the pod, right way in front, and stays out of the planet"] = function(t)
			for i = 0, 72 do
				local s = i / 72 * (T.cut - 0.01)
				local shot = F.shot(s)
				local mid = F.middle(s)
				local rel = shot.cf:PointToObjectSpace(mid)
				if s < T.pass or s > T.pass + 0.55 then -- it enters from behind the camera at the start of the pass
					local half = 12 / shot.mm
					t.ok(rel.Z < 0 and math.abs(rel.Y / rel.Z) < half and math.abs(rel.X / rel.Z) < half * 16 / 9, `{shot.id} at {s}: in frame`)
				end
				t.ok((shot.cf.Position - F.PLANET).Magnitude > F.PLANET_RADIUS + 20, "camera above the surface")
				t.near(shot.cf.RightVector:Dot(shot.cf.UpVector), 0, 1e-4, "a true rotation")
			end
		end,
		["the entry reads left to right and downward"] = function(t)
			local s = (T.entry + T.cut) / 2
			local v = F.shot(s).cf:VectorToObjectSpace(F.heading(s))
			t.ok(v.X > 0.8 and v.Y < -0.2 and v.Y > -0.5, `heading on screen {v}`)
		end,
		["the stage puts the sun where the light comes from"] = function(t)
			local sun = Vector3.new(0.3, 0.4, -0.8).Unit
			local stage = F.stage(sun, Vector3.new(1, 2, 3))
			t.ok((stage:VectorToWorldSpace(F.SUN) - sun).Magnitude < 1e-4, "sun direction matches")
		end,
	}
end
