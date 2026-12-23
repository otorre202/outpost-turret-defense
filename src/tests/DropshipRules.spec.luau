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
	}
end
