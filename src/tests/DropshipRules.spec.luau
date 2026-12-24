--!strict
return function(Shared: any)
	local R = require(Shared.Rules.DropshipRules) :: any
	return {
		["it flies in one smooth line, never jumping or spinning"] = function(t)
			local last = R.at(0)
			for k = 0.05, R.TOTAL, 0.05 do
				local now = R.at(k)
				t.ok((now.Position - last.Position).Magnitude < 14, `{k}: {(now.Position - last.Position).Magnitude}`)
				t.ok(now.LookVector:Dot(last.LookVector) > math.cos(math.rad(4)), `it snaps round at {k}`)
				last = now
			end
		end,
		["it comes from far out over the sea and goes back there"] = function(t)
			for _, k in { 0, R.TOTAL } do
				local at = R.at(k).Position
				t.ok(at.X < -500 and at.Y > 150)
			end
		end,
		["it is high over everything but its own field"] = function(t)
			for k = 0, R.TOTAL, 0.1 do
				local at = R.at(k).Position
				t.ok((at * Vector3.new(1, 0, 1)).Magnitude < 14 or at.Y > 25, `{at} at {k}`)
				t.ok(at.X > -300 or at.Y > 125, `{at}: into the wreck`)
			end
		end,
		["while the ramps are out it hangs still, level, facing the beachhead"] = function(t)
			for k = R.LANDED, R.LEAVES, 0.25 do
				local at = R.at(k)
				t.near(at.Position.Y, R.HOVER, 0.05)
				t.ok(at.LookVector.Z > 0.999 and at.UpVector.Y > 0.999)
			end
			t.near(R.ramp(0), R.SHUT)
			t.near(R.ramp(R.LANDED + 2), R.OPEN)
			t.near(R.ramp(R.LEAVES), R.SHUT)
			-- the end of a ramp, 5 studs out, comes down to the ground
			local tip = R.HOVER + R.HINGE.Y - 5 * math.sin(math.rad(R.OPEN))
			t.ok(tip > 0.3 and tip < 1.4, `{tip}`)
		end,
		["the whole squad is off before it leaves, two at a time"] = function(t)
			t.eq(R.squad(1), 3)
			t.eq(R.squad(10), 8)
			for i = 1, R.squad(10) do
				local at, side = R.leaves(i)
				t.ok(at > R.LANDED + 1 and at < R.LEAVES - 3)
				t.eq(side, if i % 2 == 1 then 1 else -1)
			end
		end,
		["two launcher rounds bring it down at the start, three later"] = function(t)
			t.ok(R.health(1) > 1 and R.health(4) <= 2)
			t.ok(R.health(5) > 2 and R.health(20) <= 3)
		end,
		["a round meets its hull from any side, and only its hull"] = function(t)
			for _, k in { 3, R.LANDED + 2, R.LEAVES + 6 } do
				local ship = R.at(k)
				local middle = ship * Vector3.new(0, 6.5, 0)
				for _, way in { Vector3.new(60, 5, 3), Vector3.new(-50, 30, 40), Vector3.new(2, 70, 1), Vector3.new(4, 2, -90) } do
					local share = R.struck(ship, middle + way, middle)
					t.ok(share ~= nil and share > 0.2 and share < 1, `{k} {way}: {share}`)
					t.near(R.away(ship, (middle + way):Lerp(middle, share)), 0, 0.01)
					t.ok(R.struck(ship, middle + way, middle + way * 1.5) == nil, "going away from it")
				end
				t.ok(R.struck(ship, middle + Vector3.new(-90, 60, 0), middle + Vector3.new(90, 60, 0)) == nil, "over it")
				t.near(R.away(ship, middle), 0)
			end
			t.near(R.away(CFrame.identity, Vector3.new(31.5, 6.5, 0)), 20)
		end,
		["shot down anywhere, it falls to its spot without a jump and never through the ground"] = function(t)
			for k = 0.2, R.TOTAL - 0.2, 0.6 do
				local from = R.at(k)
				local fall = R.fall(from.Position.Y)
				t.ok(fall > 0.4 and fall < 3.8, `{fall}`)
				local spot = (from.Position + R.speed(k) * fall * 0.6) * Vector3.new(1, 0, 1)
				local last = R.falling(k, 0, fall, spot)
				t.ok((last.Position - from.Position).Magnitude < 0.01)
				for u = 0.05, fall, 0.05 do
					local now = R.falling(k, u, fall, spot)
					t.ok((now.Position - last.Position).Magnitude < 16, `{k} {u}`)
					t.ok(now.Position.Y > -0.01)
					last = now
				end
				t.ok((R.falling(k, fall, fall, spot).Position - spot).Magnitude < 0.01)
			end
		end,
	}
end
