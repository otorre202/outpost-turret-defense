--!strict
-- DropFilm: the staged space half of the drop (spec: capsule drop intro, "Space sequence").
return function(Shared: any)
	local F = require(Shared.Rules.DropFilm) :: any
	local T = F.T
	return {
		["load both lanes through the same lock before release"] = function(t)
			for _,side in {-1,1} do
				local a = F.transfer(-3,side)
				t.near(a.X,9*side,0.001,"boarding stand")
				local b = F.transfer(-0.05,side)
				t.near(b.X,0,0.001,"inside collar")
				t.ok((F.transfer(0,side).Position-F.pod(0).Position).Magnitude<0.001,"aligned")
				for i=0,120 do
					local v=F.transfer(-2+i/60,side)
					t.ok(v.Y>=0 and math.abs(v.X)<=9.01,"no overshoot")
					if v.Y<5 then t.ok(math.abs(v.X)<0.01,"centred before lowering") end
				end
			end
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
					local a = math.atan2(y - 1.9, 120)
					t.ok(math.abs(a-angle)<half, `pod clipped at {h}`)
				end
			end
		end,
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
	}
end
