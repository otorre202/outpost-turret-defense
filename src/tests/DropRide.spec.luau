--!strict
-- DropRide: boarding and the chute, inside the ship.
return function(Shared: any)
	local R = require(Shared.Rules.DropRide) :: any
	local T = R.T
	local sides = { "left", "right" }
	return {
		["parked until the clamps let go, then only faster, and out of the ship by story 0"] = function(t)
			t.eq(R.travel(T.release), 0)
			t.ok(R.travel(0) > 74 and R.travel(0) < 95, `out of the mouth: {R.travel(0)}`)
			local last = -1
			for i = 0, 60 do
				local v = R.speed(T.release + i / 60 * -T.release)
				t.ok(v >= last, "never slows")
				last = v
			end
		end,
		["the hatch is moving before the cut, shuts on the slam and settles"] = function(t)
			t.ok(R.hatch(T.seal) < 0.999, "match on action")
			t.near(R.hatch(T.start), 1, 1e-6)
			t.near(R.hatch(T.slam), 0, 1e-3)
			t.near(R.hatch(T.release), 0, 1e-3)
			local last = R.hatch(T.seal - 1)
			for i = 0, 120 do
				local v = R.hatch(T.seal - 1 + i / 60)
				t.ok(v >= 0 and math.abs(v - last) < 0.13, `jumps to {v} at {T.seal - 1 + i / 60}`)
				last = v
			end
		end,
		["the soldier's beats are the ride's beats, and he is let go before we cut outside"] = function(t)
			local A = require(Shared.Rules.DropActor) :: any
			t.eq(A.BOARD.start, T.start)
			t.eq(A.BOARD.slam, T.slam)
			t.eq(A.BOARD.lock, T.harness)
			t.eq(A.BOARD.release, T.release)
			t.ok(T.release < T.drop and T.drop - T.release < 0.2, "the jolt carries over the cut")
		end,
		["the slide has no kinks, also past its last row"] = function(t)
			for _, side in sides do
				for d = 0, 95 do
					local a, b = R.frame(side, d), R.frame(side, d + 1)
					t.near((b.Position - a.Position).Magnitude, 1, 0.05, `{side} {d}: length`)
					t.ok(a.UpVector:Dot(b.UpVector) > math.cos(math.rad(6)), `{side} {d}: turn`)
				end
			end
		end,
		["the two lanes are filmed as mirror images"] = function(t)
			for i = 0, 26 do
				local s = T.start + i * 0.25
				local a, b = R.shot(s, "left"), R.shot(s, "right")
				t.eq(a.id, b.id)
				t.ok((a.cf.Position * Vector3.new(-1, 1, 1) - b.cf.Position).Magnitude < 0.05, `{a.id} at {s}`)
			end
		end,
		["the chase stays in the tube, behind the engines"] = function(t)
			for i = 0, 20 do
				local s = T.chase + (T.mouth - T.chase - 0.01) * i / 20
				local cam = R.shot(s, "right").cf
				local tail = R.frame("right", R.travel(s) - 15.5).Position
				local gap = (tail - cam.Position).Magnitude
				t.ok(gap > 3 and gap < 12, `gap {gap} at {s}`)
				t.ok(cam:PointToObjectSpace(tail).Z < 0, "the pod is ahead")
			end
		end,
	}
end
