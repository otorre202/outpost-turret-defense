--!strict
return function(Shared: any)
	local R = require(Shared.Rules.AirRules) :: any
	local FLAT = Vector3.new(1, 0, 1)
	return {
		["it comes and goes in one smooth line, never low over the beachhead"] = function(t)
			for _, side in { 1, -1 } do
				local last, was = R.at(0, side), R.speed(0.1, side)
				for k = 0.05, R.TOTAL - 0.1, 0.05 do
					local now, speed = R.at(k, side), R.speed(k, side)
					t.ok((now - last).Magnitude < 12, `jumps at {k}`)
					t.ok((speed - was).Magnitude < 14, `{side}: jerks at {k}: {(speed - was).Magnitude}`)
					t.ok(now.Y > 27, `{now} at {k}`)
					last, was = now, speed
				end
				for _, k in { 0, R.TOTAL } do
					local at = R.at(k, side)
					t.ok(at.Z > 500 and at.Y > 200, "far out at sea")
				end
			end
		end,
		["on station it stays on our side, with the enemy in front of it"] = function(t)
			for k = R.IN, R.LEAVES, 0.25 do
				local at = R.at(k, 1)
				t.near(((at - R.HOLD) * FLAT).Magnitude, R.WIDE, 0.01)
				t.ok(at.Z > -45 and at.Z < 5, "over the landing zone, not behind you and not among them")
				t.ok(R.speed(k, 1).Magnitude < 22)
				t.near(R.hover(k), 1)
			end
			t.eq(R.hover(0), 0)
			t.eq(R.hover(R.TOTAL), 0)
		end,
		["two of them keep clear of each other"] = function(t)
			for k = 0, R.TOTAL, 0.1 do
				t.ok(k < 1 or k > R.TOTAL - 2 or (R.at(k, 1) - R.at(k, -1)).Magnitude > 9, `{k}`)
			end
		end,
		["it turns its nose to its prey, the short way round"] = function(t)
			local at = R.at(10, 1)
			local want = R.facing(10, 1, at + Vector3.new(50, -30, -50))
			t.near(want, -math.pi / 4, 1e-4)
			local yaw = 3
			for _ = 1, 60 do
				yaw = R.turn(yaw, want, 0.1)
			end
			t.near(R.off(yaw, want), 0, 1e-4)
			t.ok(R.turn(3.1, -3.1, 0.01) > 3.1, "over the back, not all the way round")
			local look = R.pose(10, 1, want).LookVector
			t.ok((look * FLAT).Unit:Dot(Vector3.new(1, 0, -1).Unit) > 0.995)
			t.ok(R.pose(10, 1, want).UpVector.Y > 0.9)
		end,
		["shot down, it goes on from where it was and comes down on the spot"] = function(t)
			local Ship = require(Shared.Rules.DropshipRules) :: any
			local from, speed, spot = R.pose(12, 1, 0.4), R.speed(12, 1), Vector3.new(30, 2, 60)
			local fall = Ship.fall(from.Y - spot.Y)
			local start = Ship.tumble(from, speed, 0, fall, spot)
			t.ok((start.Position - from.Position).Magnitude < 0.01 and start.LookVector:Dot(from.LookVector) > 0.999, "no jump")
			t.ok((Ship.tumble(from, speed, fall, fall, spot).Position - spot).Magnitude < 0.01, "on the spot")
			local high = math.huge
			for k = 0.2, 1, 0.1 do
				local y = Ship.tumble(from, speed, fall * k, fall, spot).Y
				t.ok(y <= high, `climbs at {k}`)
				high = y
			end
		end,
		["troopers fire at it only from where their rifle can point at it"] = function(t)
			local Trooper = require(Shared.Rules.TrooperRules) :: any
			local up = Vector3.new(0, R.UP, 0)
			t.ok(not Trooper.skyward(Vector3.new(10, 3, 0), up), "not from under it")
			t.ok(Trooper.skyward(Vector3.new(60, 3, 0), up))
			t.ok(not Trooper.skyward(Vector3.new(120, 3, 0), up), "nor from across the map")
			for x = 0, 120, 2 do
				local from = Vector3.new(x, 3, 0)
				t.ok(not Trooper.skyward(from, up) or math.atan2(R.UP - 3, x) <= 0.6, `{x}: Troopers.client can't tilt it further`)
			end
		end,
		["it helps whoever is in the most trouble"] = function(t)
			t.eq(R.pick({ { away = 60, near = 40 }, { away = 120, near = 9 }, { away = R.RANGE + 1, near = 2 } }), 2)
			t.eq(R.pick({}), nil)
		end,
		["its missiles can finish a tank or a dropship, and the wait is longer than the visit"] = function(t)
			local Tank, Ship, Sam = require(Shared.Rules.TankRules) :: any, require(Shared.Rules.DropshipRules) :: any, require(Shared.Rules.SamRules) :: any
			t.ok(R.MISSILES * Tank.ROCKET >= Tank.health(5, 1))
			t.ok(R.MISSILES * Sam.WORTH >= Ship.health(5))
			t.eq(#R.RAILS, R.MISSILES)
			t.ok(not R.spare(1000, 2, 400) and R.spare(1000, 3, 400), "and never one more than it takes")
			t.ok(R.WAIT > R.TOTAL * 2)
		end,
	}
end
