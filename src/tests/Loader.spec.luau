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
				last = now
			end
		end,
		["there are three boxes, and none of them ever comes from nowhere"] = function(t)
			local where: { [number]: number } = {}
			for i = 0, math.floor(Loader.ROUND * 6 / STEP) do
				local now = Loader.at(i * STEP)
				local seen, count = {}, 0
				for spot, kind in now.pile do
					t.eq(seen[kind], nil, `two of kind {kind} at {i * STEP}`)
					seen[kind], count = spot, count + 1
				end
				if now.inHand then
					t.eq(seen[now.inHand], nil, `kind {now.inHand} is in his hands and on the pile at {i * STEP}`)
					seen[now.inHand], count = if now.held < 0.01 then now.spot else 0, count + 1
				end
				t.eq(count, 3, `boxes at {i * STEP}`)
				for kind, spot in seen do -- from a spot to his hands or back, never from one spot to another
					t.ok(where[kind] == nil or where[kind] == spot or where[kind] == 0 or spot == 0, `kind {kind} jumps from {where[kind]} to {spot} at {i * STEP}`)
					where[kind] = spot
				end
			end
		end,
		["he only lets go of a box that is standing, and stands at its spot while he handles it"] = function(t)
			for i = 0, math.floor(Loader.ROUND * 6 / STEP) do
				local now = Loader.at(i * STEP)
				if now.inHand and now.grip < 0.99 then
					t.ok(now.held < 0.01, `half held at {i * STEP}`)
				end
				if now.inHand and now.held < 0.99 then
					local off = now.place - Loader.SPOTS[now.spot]
					t.ok(off.X > 1.9 and off.X < 2.2 and math.abs(off.Z) < 0.01, `out of reach at {i * STEP}`)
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
