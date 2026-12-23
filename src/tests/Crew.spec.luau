--!strict
return function(Shared: any)
	local Crew = require(Shared.Rules.Crew) :: any
	return {
		["the loader carries there, comes back empty, and never jumps"] = function(t)
			local far = 20
			local round = 2 * (far / Crew.PACE + Crew.HANDS)
			t.eq(Crew.trip(1, far).load, 1)
			t.eq(Crew.trip(far / Crew.PACE + Crew.HANDS + 1, far).load, 0)
			local last = Crew.trip(0, far).along
			for i = 1, math.floor(round * 20) do
				local now = Crew.trip(i / 20, far)
				t.ok(math.abs(now.along - last) <= Crew.PACE / 20 + 1e-6, "no jumps")
				t.ok(now.along >= -1e-6 and now.along <= far + 1e-6, "stays on the path")
				last = now.along
			end
		end,
		["the crate only changes hands while he bends"] = function(t)
			local far, last = 20, 1
			for i = 1, 400 do
				local now = Crew.trip(i / 20, far)
				if now.load ~= last then
					t.ok(now.bend > 0.9, "bent at " .. i / 20)
				end
				last = now.load
			end
		end,
		["a downed soldier is on his knees, never standing or under the ground"] = function(t)
			local DropActor = require(Shared.Rules.DropActor) :: any
			for i = 0, 100 do
				local up = DropActor.reach(Crew.downed(i / 10, i / 25))
				t.ok(up > 2 and up < 2.7, "root height " .. up)
			end
		end,
		["the arc only burns while he leans in"] = function(t)
			for i = 0, 200 do
				if Crew.welding(i / 20) then
					t.ok(Crew.weld(i / 20).Waist.X < -8)
				end
			end
		end,
	}
end
