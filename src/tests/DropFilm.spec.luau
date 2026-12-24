--!strict
-- DropFilm: the staged space half of the drop (spec: capsule drop intro, "Space sequence").
return function(Shared: any)
	local F = require(Shared.Rules.DropFilm) :: any
	local T = F.T
	return {
		["it starts hidden in the hull and clears the keel at T.out, at the chute's speed"] = function(t)
			local keel = F.MOUTH.Y
			t.ok(F.position(0).Y > keel + 10, "inside at the cut")
			t.near(F.position(T.out).Y, keel, 0.5, "the shield is in the opening")
			t.near(F.position(0).Z, F.MOUTH.Z, 0.01, "in the middle of it")
			for lane, x in { left = -11.5, right = 11.5 } do -- the model's chute mouths, 42.5 below its middle
				t.near((F.ship(lane) * Vector3.new(x, -42.5, -27.5) - F.MOUTH).Magnitude, 0, 0.01, lane)
			end
			local R = require(Shared.Rules.DropRide) :: any
			t.near(F.speed(0), R.speed(0), 4, "no jump in speed over the cut")
		end,
		["entry keeps losing altitude until the flash"] = function(t)
			local h = math.huge
			for i = 0, 150 do
				local s = T.entry + (T.cut - T.entry) * i / 150
				local nextH = (F.position(s) - F.PLANET).Magnitude
				t.ok(nextH < h, `pod climbs at {s}`)
				h = nextH
			end
		end,
		["flyby holds the capsule on screen without a whip reversal"] = function(t)
			local last = F.shot(T.pass).cf
			for i = 0, 131 do
				local s = T.pass + i / 60
				local shot = F.shot(s)
				local m = shot.cf:PointToObjectSpace(F.middle(s))
				t.ok(m.Z < -12 and math.abs(m.X/m.Z)*shot.mm < 13 and math.abs(m.Y/m.Z)*shot.mm < 8, `flyby frame {s}`)
				t.ok(last.LookVector:Dot(shot.cf.LookVector) > math.cos(math.rad(5)), `whip at {s}`)
				last = shot.cf
			end
		end,
		["the beach lens holds the descending shield and crown inside the bars"] = function(t)
			for i = 0, 56 do
				local h = i * 5
				local angle, mm = F.beachLens(h)
				local half = math.atan(12 / mm * 0.76)
				for _,y in {h - 1.65, h + 14} do
					local a = math.atan2(y - 1.9, F.BEACH_FAR)
					t.ok(math.abs(a-angle)<half, `pod clipped at {h}`)
				end
			end
		end,
		["out of the ship it only gets faster"] = function(t)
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
				local s = T.out + i / 72 * (T.cut - T.out - 0.01) -- before that it is still in the hull
				local shot = F.shot(s)
				local mid = F.middle(s)
				local rel = shot.cf:PointToObjectSpace(mid)
				local half = 12 / shot.mm
				t.ok(rel.Z < 0 and math.abs(rel.Y / rel.Z) < half and math.abs(rel.X / rel.Z) < half * 16 / 9, `{shot.id} at {s}: in frame`)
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
		["the planet hides the real map from every space camera"] = function(t)
			local stage = F.stage(Vector3.new(-0.696, 0.402, 0.595).Unit, Vector3.zero) -- the space shots' sun
			t.ok((stage * F.PLANET).Y - F.PLANET_RADIUS > 1000, "the whole set hangs clear of the ground and the ship room")
			for i = 0, 144 do
				local s = i / 144 * (T.cut - 0.01)
				local eye = F.shot(s).cf.Position
				local middle = F.PLANET - eye
				local edge = math.asin(F.PLANET_RADIUS / middle.Magnitude)
				for _, x in { -1450, 0, 1450 } do -- all a client streams in around the beach
					for _, z in { -1450, 0, 1450 } do
						local to = stage:PointToObjectSpace(Vector3.new(x, 0, z)) - eye
						local off = math.acos(math.clamp(to.Unit:Dot(middle.Unit), -1, 1))
						t.ok(off < edge - math.rad(2) and to.Magnitude > middle.Magnitude, `the map shows beside the planet at {s}`)
					end
				end
			end
		end,
	}
end
