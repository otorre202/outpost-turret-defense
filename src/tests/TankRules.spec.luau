--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.TankRules) :: any
	local Roads = require(Shared.Config.TankRoads) :: any
	local Run = require(Shared.Rules.RunRules) :: any
	local hull = CFrame.new(20, 3, -40) * CFrame.Angles(0, 0.7, 0)
	return {
		["it follows its road from end to end without a jump or a sharp turn"] = function(t)
			for _, road in Roads do
				local far = Rules.length(road.points)
				local was, facing = Rules.along(road.points, 0)
				for s = 1, far do
					local at, way = Rules.along(road.points, s)
					t.ok((at - was).Magnitude < 1.6, `{road.lane} {s}: {(at - was).Magnitude}`)
					t.ok(way:Dot(facing) > math.cos(math.rad(9)), `{road.lane} turns too fast at {s}`)
					was, facing = at, way
				end
				t.ok((was - road.points[#road.points]).Magnitude < 6)
			end
		end,
		["three rockets finish it, two never do, whatever the threat"] = function(t)
			for threat = Rules.FROM, Run.THREAT_MAX do
				t.ok(Rules.ROCKET * 2 < Rules.health(threat, 1), `threat {threat}`)
				t.ok(Rules.ROCKET * 4 >= Rules.health(threat, 1))
			end
			t.ok(Rules.ROCKET * 3 >= Rules.health(Rules.FROM, 1))
		end,
		["none before threat 3, two from threat 7"] = function(t)
			t.eq(Rules.most(2), 0)
			t.eq(Rules.most(3), 1)
			t.eq(Rules.most(7), 2)
		end,
		["the turret turns the short way and the guns point at what it aims for"] = function(t)
			t.near(Rules.turn(170, -170, 0.1), 176, 1e-3)
			for _, at in { Vector3.new(60, 2, -90), Vector3.new(-40, 6, 10), Vector3.new(24, 1, 30) } do
				local yaw, tilt = Rules.aim(hull, at)
				local right, left = Rules.muzzle(hull, yaw, tilt, 1), Rules.muzzle(hull, yaw, tilt, -1)
				local ring = hull * Rules.RING
				local mouth = (right + left) / 2
				t.ok(((mouth - ring) * Vector3.new(1, 0, 1)).Unit:Dot(((at - ring) * Vector3.new(1, 0, 1)).Unit) > 0.999, tostring(at))
			end
		end,
		["what finishes it decides how it goes"] = function(t)
			t.eq(Rules.fate(Rules.ROCKET, 0), "Toss")
			t.eq(Rules.fate(Rules.ROCKET, 9), "Nose")
			t.eq(Rules.fate(Rules.ROCKET, -9), "Nose")
			t.eq(Rules.fate(20, 9), "Cook")
		end,
		["there is time to get out of a shell's way"] = function(t)
			t.ok(Rules.FROZEN * 16 > Rules.SPLASH * 0.6) -- at a walk, out of the worst of it, before the shell has even left
			t.ok(Rules.damage(0) * 2 < 100 + Run.SUIT_ARMOR, "a salvo never kills a healthy soldier")
			t.eq(Rules.damage(Rules.SPLASH + 0.1), 0)
		end,
		["it goes for a turret before a player, if it is not much further"] = function(t)
			t.eq(Rules.pick({ { away = 40, turret = false }, { away = 70, turret = true } }), 2)
			t.eq(Rules.pick({ { away = 20, turret = false }, { away = 90, turret = true } }), 1)
			t.eq(Rules.pick({ { away = 200, turret = true } }), nil)
		end,
		["a burst on its skin counts in full, one beside it by how far off"] = function(t)
			t.near(Rules.away(hull, hull * Vector3.new(2, 2, 5)), 0, 1e-3)
			t.near(Rules.away(hull, hull * Vector3.new(5.3 + 4, 2, 0)), 4, 1e-2)
			t.near(Rules.away(hull, hull * Vector3.new(0, 7.2 + 3, 0.7)), 3, 1e-2)
		end,
		["drawn from places that come in steps, it still rolls along evenly"] = function(t)
			local at, speed, want = Vector3.zero, Vector3.zero, Vector3.zero
			local clock, sent, k = 0, 0, 0
			local least, most = math.huge, 0
			while clock < 5 do
				clock += 1 / 60
				while sent <= clock do -- as the server's ticks fall: every third or fourth frame
					want, k = Vector3.new(Rules.SPEED * sent, 0, 0), k + 1
					sent += if k % 2 == 0 then 0.05 else 0.067
				end
				at, speed = Rules.follow(at, speed, want, 1 / 60)
				if clock > 2.5 then
					least, most = math.min(least, speed.X), math.max(most, speed.X)
				end
			end
			t.ok(least > Rules.SPEED * 0.9 and most < Rules.SPEED * 1.1, `{least} to {most}`)
			t.ok(Rules.SPEED * clock - at.X < 3.2, "and not far behind")
			for _ = 1, 120 do
				at, speed = Rules.follow(at, speed, want, 1 / 60)
				t.ok(at.X < want.X + 0.01, "it doesn't roll past where it stops")
			end
			t.near(at.X, want.X, 0.01)
		end,
	}
end
