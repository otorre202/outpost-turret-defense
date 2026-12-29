--!strict
return function(Shared: any)
	local C = require(Shared.Rules.CrawlerRules) :: any
	local V = Vector3.new
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-3
	end
	local function flat(at: Vector3): Vector3
		return V(at.X, 0, at.Z)
	end
	return {
		["both bones keep their length and the knee stays on top"] = function(t)
			for _, foot in { V(12, -9, 0), V(20, -4, 6), V(4, -9, 1), V(0, -9, 0) } do
				local knee, at = C.leg(Vector3.zero, foot, Vector3.yAxis)
				t.ok(near(knee.Magnitude, C.UPPER), "upper")
				t.ok(near((at - knee).Magnitude, C.LOWER), "lower")
				t.ok((at - foot).Magnitude < 1e-3, "reaches")
				t.ok(knee.Y > at.Y, "knee above the foot")
			end
		end,
		["a foot too far away stops short, stretched, without a broken leg"] = function(t)
			local knee, at = C.leg(Vector3.zero, V(90, 0, 0), Vector3.yAxis)
			t.ok(near((at - knee).Magnitude, C.LOWER) and near(at.Magnitude, C.UPPER + C.LOWER - 0.1))
			t.ok(knee == knee, "no NaN")
		end,
		["walking: one foot in the air at most, the others don't slide, every hip can reach"] = function(t)
			local body = CFrame.new(0, C.HIGH, 0)
			local legs = C.legs(body, flat)
			local steps, reach = 0, C.UPPER + C.LOWER - 0.1
			local move = V(0, 0, -C.SPEED)
			for _ = 1, 60 * 12 do
				body += move / 60
				local before = {}
				for i, leg in legs do
					before[i] = if leg.u == 1 then leg.foot else nil
				end
				local landed = C.walk(legs, body, move, 1 / 60, flat)
				steps += if landed then 1 else 0
				local up = 0
				for i, leg in legs do
					up += if leg.u < 1 then 1 else 0
					t.ok(not before[i] or leg.u < 1 or (leg.foot - before[i]).Magnitude < 1e-6, "slides")
					t.ok((leg.foot - body * C.HIPS[i]).Magnitude < reach, "out of reach")
				end
				t.ok(up <= 1, "two in the air")
			end
			t.ok(steps > 15, "it walks")
		end,
		["it stands still when the body does"] = function(t)
			local body = CFrame.new(0, C.HIGH, 0)
			local legs = C.legs(body, flat)
			for _ = 1, 60 do
				t.eq(C.walk(legs, body, Vector3.zero, 1 / 60, flat), nil)
			end
		end,
		["the slam is worst in the middle and nothing outside"] = function(t)
			t.eq(C.slam(0), C.SLAM.damage)
			t.eq(C.slam(C.SLAM.radius + 0.1), 0)
			t.ok(C.SLAM.radius / 16 < C.SLAM.wind, "you can walk out of it")
		end,
	}
end
