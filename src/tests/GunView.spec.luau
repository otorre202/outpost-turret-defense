--!strict
-- The first-person motion baked from Blender: whole, continuous, and back at rest when it should be.
return function(Shared: any)
	local V = require(Shared:WaitForChild("GunView"))
	local rest = CFrame.identity
	local function apart(a: CFrame, b: CFrame): number
		local _, angle = a:ToObjectSpace(b):ToAxisAngle()
		return (a.Position - b.Position).Magnitude + math.abs(angle)
	end
	local FINGERS = {}
	for _, n in { "Index", "Middle", "Ring", "Little", "Thumb" } do
		for i = 0, 3 do
			table.insert(FINGERS, "Left" .. n .. i)
		end
	end
	return {
		["idle, fire and reload use their own part of the motion"] = function(t)
			t.eq(V.frame(5, 0, nil), 0)
			t.eq(V.frame(0, 0, nil), 10)
			t.eq(V.frame(0, 1, nil), 27)
			t.eq(V.frame(0, 3, nil), 10) -- three takes, then round again
			t.eq(V.frame(-1, 0, nil), 0)
			t.eq(V.frame(0.1, 0, 0), 65) -- a reload wins over a shot
			t.eq(V.frame(5, 0, 1), 155)
			t.eq(V.frame(5, 0, 7), 155)
		end,
		["the drum is seated outside the reload, leaves in it, and is never seen swapping"] = function(t)
			for _, f in { 0, 10, 27, 44, 155 } do
				t.ok(apart(V.sample("Drum", f), rest) < 0.02, "seated at " .. f)
			end
			t.ok(V.sample("Drum", 98).Position.Magnitude > 0.8, "out of the gun")
			t.ok(V.drumHidden(100.5) and not V.drumHidden(98) and not V.drumHidden(103), "hidden for the swap only")
		end,
		["fingers rest on the grip, open on the way back, and end where they began"] = function(t)
			local opened = 0
			for _, n in FINGERS do
				t.ok(apart(V.sample(n, 0), rest) < 0.01, n .. " rests")
				t.ok(apart(V.sample(n, 155), rest) < 0.03, n .. " returns")
				opened += apart(V.sample(n, 139), rest)
			end
			t.ok(opened > 5, "the hand opens")
		end,
		["nothing jumps between frames (the hand springs open at up to 36 degrees a frame)"] = function(t)
			for _, n in { "Gun", "LeftHand", "RightHand", "LeftFore", "RightFore", table.unpack(FINGERS) } do
				for f = 65, 154 do
					local d = apart(V.sample(n, f), V.sample(n, f + 1))
					t.ok(d < 0.9, `{n} at {f}: {d}`)
				end
			end
		end,
	}
end
