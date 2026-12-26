--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.TurretRules) :: any
	local at = CFrame.new(10, 0, 5) * CFrame.Angles(0, math.rad(90), 0) -- faces -X
	return {
		["bearings: ahead is 0, left is positive"] = function(t)
			local ahead, far = Rules.bearing(at, Vector3.new(-10, 3, 5))
			t.ok(math.abs(ahead) < 1e-3 and math.abs(far - 20) < 1e-3)
			local left = Rules.bearing(at, Vector3.new(10, 0, 25)) -- facing -X, left is +Z
			t.ok(math.abs(left - 90) < 1e-3, tostring(left))
		end,
		["the sweep covers the whole slice and never leaves it"] = function(t)
			local low, high = 0, 0
			for i = 0, 100 do
				local yaw = Rules.sweep(i / 20)
				low, high = math.min(low, yaw), math.max(high, yaw)
			end
			t.ok(math.abs(high - 60) < 1 and math.abs(low + 60) < 1)
		end,
		["it only notices what the sweep passes over, then holds on"] = function(t)
			t.eq(Rules.sees(40, 20, 0, false), false)
			t.eq(Rules.sees(40, 20, 35, false), true)
			t.eq(Rules.sees(40, 20, 0, true), true)
		end,
		["nothing outside the slice or past 30 studs, held or not"] = function(t)
			t.eq(Rules.sees(80, 20, 80, true), false)
			t.eq(Rules.sees(0, 30.1, 0, true), false)
			t.eq(Rules.sees(0, 30, 0, false), true)
		end,
		["right next to it, any side will do"] = function(t)
			t.eq(Rules.sees(170, 12, 0, false), true)
			t.eq(Rules.sees(170, 12.1, 0, true), false)
		end,
		["it turns at its own speed and stops on the target"] = function(t)
			t.eq(Rules.turn(0, 60, 0.1), 24)
			t.eq(Rules.turn(50, 60, 0.1), 60)
			t.eq(Rules.turn(0, -60, 0.1), -24)
		end,
		["it breaks piece by piece on the way down, never before it is hit"] = function(t)
			t.eq(Rules.broken(1), 0)
			local last = 0
			for i = 100, 0, -1 do
				local n = Rules.broken(i / 100)
				t.ok(n >= last and n - last <= 1)
				last = n
			end
			t.eq(last, #Rules.BREAKS)
		end,
		["without upgrades it is the turret it always was"] = function(t)
			t.eq(Rules.stat("Damage", 0), Rules.DAMAGE)
			t.eq(Rules.stat("Health", 0), Rules.HEALTH)
			t.eq(Rules.stat("Recall", 0), Rules.COOLDOWN)
		end,
		["every level helps, up to twice the damage and health and half the wait"] = function(t)
			for name, info in Rules.UPGRADES do
				for level = 1, Rules.MAX_LEVEL do
					t.ok((Rules.stat(name, level) - Rules.stat(name, level - 1)) * info.step > 0, `{name} {level}`)
				end
			end
			t.ok(Rules.stat("Damage", Rules.MAX_LEVEL) <= 2 * Rules.DAMAGE)
			t.ok(Rules.stat("Health", Rules.MAX_LEVEL) <= 2 * Rules.HEALTH)
			t.ok(Rules.stat("Recall", Rules.MAX_LEVEL) >= Rules.COOLDOWN / 2)
		end,
		["prices climb, and Xenite is only asked for from the third level"] = function(t)
			local last = 0
			for level = 0, Rules.MAX_LEVEL - 1 do
				local points, xenite = Rules.price(level)
				t.ok(points > last, `level {level + 1}`)
				t.eq(xenite > 0, level >= 2, `xenite for level {level + 1}`)
				last = points
			end
			t.eq((Rules.price(0)), 150)
		end,
		["every turret is bought once and runs on a power cell"] = function(t)
			local Training = require(Shared.Rules.TrainingRules) :: any
			local least = math.huge
			for kind, info in Rules.KINDS do
				t.ok(info.price > 0 and info.life >= 30, kind)
				least = math.min(least, info.price)
			end
			t.eq(Rules.KINDS.MG.price, least, "the gun turret is the first one you can afford")
			t.ok(Training.POINTS - 100 >= least, "training pays for a gun upgrade and that turret")
		end,
		["a cell that runs out hurts what stands near, less further off"] = function(t)
			t.eq(Rules.burst(0), Rules.BURST)
			t.ok(Rules.burst(7) < Rules.burst(3) and Rules.burst(7) > 0)
			t.eq(Rules.burst(Rules.BURST_REACH + 1), 0)
		end,
		["a turret's bar says how it is doing, worse and worse"] = function(t)
			t.eq(Rules.mood(1), "good")
			t.eq(Rules.mood(0.5), "worn")
			t.eq(Rules.mood(0.25), "bad")
			t.eq(Rules.mood(0), "bad")
		end,
		["the Guardian's upgrades follow the same rules, for more points"] = function(t)
			local Air = require(Shared.Rules.AirRules) :: any
			t.eq(Rules.stat("Damage", 0, "Guardian"), Air.DAMAGE)
			t.eq(Rules.stat("Health", 0, "Guardian"), Air.HEALTH)
			t.eq(Rules.stat("Recall", 0, "Guardian"), Air.WAIT)
			for name, info in Rules.SHOP.Guardian.stats do
				for level = 1, Rules.MAX_LEVEL do
					t.ok((Rules.stat(name, level, "Guardian") - Rules.stat(name, level - 1, "Guardian")) * info.step > 0, `{name} {level}`)
				end
			end
			t.ok(Rules.stat("Damage", Rules.MAX_LEVEL, "Guardian") <= 2 * Air.DAMAGE)
			t.ok(Rules.stat("Recall", Rules.MAX_LEVEL, "Guardian") >= Air.WAIT / 2)
			for level = 0, Rules.MAX_LEVEL - 1 do
				local gun, xenite = Rules.price(level)
				local air, same = Rules.price(level, "Guardian")
				t.ok(air > gun and same == xenite, `level {level + 1}`)
			end
		end,
	}
end
