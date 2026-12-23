--!strict
return function(Shared: any)
	local Loader = require(Shared.Rules.Loader) :: any
	local STEP = 1 / 30
	return {
		["his round never ends and never jumps"] = function(t)
			local last = Loader.at(0)
			for i = 1, math.floor(Loader.ROUND * 6 / STEP) do
				local now = Loader.at(i * STEP)
				t.ok((now.place - last.place).Magnitude <= Loader.EMPTY * STEP * 1.25, `he jumps at {i * STEP}`)
				local turn = math.abs((now.yaw - last.yaw + math.pi) % (2 * math.pi) - math.pi)
				t.ok(turn < math.rad(14), `he snaps round at {i * STEP}: {math.deg(turn)}`)
				t.ok(math.abs(now.door - last.door) < 0.2, `the door snaps at {i * STEP}`)
				last = now
			end
		end,
		["the door is open whenever he is in it, and shut while the boxes change"] = function(t)
			local was = Loader.at(0).inHand
			for i = 1, math.floor(Loader.ROUND * 6 / STEP) do
				local now = Loader.at(i * STEP)
				if now.place.X > -30.6 and now.place.X < -26.6 then
					t.ok(now.door > 0.95, `door {now.door} at {i * STEP}`)
				end
				if now.inHand ~= was and now.place.X < -30 then
					t.ok(now.door < 0.01, "the swap is behind a shut door")
				end
				was = now.inHand
			end
		end,
		["he goes in with one box and comes out with another kind"] = function(t)
			for n = 0, 5 do
				local out, back = Loader.at(n * Loader.ROUND + 2), Loader.at((n + 1) * Loader.ROUND - Loader.DWELL - 0.2)
				t.ok(out.inHand and back.inHand, "carrying both ways")
				t.ok(out.inHand ~= back.inHand, "takes a different one back")
				t.ok(Loader.at((n + 1) * Loader.ROUND + 2).inHand ~= back.inHand, "and fetches a different one")
			end
		end,
		["the pile holds one or two boxes, each on its own spot, and he only lets go of a box that is standing"] = function(t)
			for i = 0, math.floor(Loader.ROUND * 6 / STEP) do
				local now = Loader.at(i * STEP)
				local count = (if now.pile[1] then 1 else 0) + (if now.pile[2] then 1 else 0)
				t.ok(count + (if now.inHand then 1 else 0) >= 1 and count <= 2)
				if now.inHand and now.grip < 0.99 then
					t.ok(now.held < 0.01, `half held at {i * STEP}`)
				end
			end
		end,
		["both hands reach what they are told to hold"] = function(t)
			for _, waist in { Vector3.zero, Vector3.new(-25, 0, 0), Vector3.new(4, 3, 2) } do
				for _, side in { -1, 1 } do
					local want = Vector3.new(side * 1.25, -0.2, -1.1) + Vector3.new(0, 0, waist.X / 60)
					local shoulder, elbow = Loader.arm(side, waist, want)
					local hand = Loader.hand(side, waist, shoulder, elbow)
					t.near((hand - want).Magnitude, 0, 0.02, `side {side}, waist {waist}`)
				end
			end
		end,
	}
end
