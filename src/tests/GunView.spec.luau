--!strict
-- The first-person motion baked from Blender: whole, continuous, and back at rest when it should be.
return function(Shared: any)
	local V = require(Shared:WaitForChild("GunView"))
	local rest = CFrame.identity
	local function apart(a: CFrame, b: CFrame): number
		local _, angle = a:ToObjectSpace(b):ToAxisAngle()
		return (a.Position - b.Position).Magnitude + math.abs(angle)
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
		["the block arms follow the hands, keep their place from the wrist, and come back after the reload"] = function(t)
			local source, seat = Instance.new("Model"), CFrame.new(0.2, -0.1, 0.4) * CFrame.Angles(0, math.pi, 0)
			for _, n in { "Arm_Left", "Glow_Left", "Arm_Right", "Glow_Right" } do
				local p = Instance.new("Part")
				p.Name, p.Anchored, p.CFrame, p.Parent = n, true, seat, source
			end
			local view, camera = V.build(source), CFrame.new(40, 900, -12) * CFrame.Angles(0.3, 2, 0)
			for _, f in { 0, 90, 112 } do
				view.pose(camera, f)
				for _, side in { "Left", "Right" } do
					local want = camera * V.sample(side .. "Hand", f) * V.sample(side .. "Fore", f) * seat
					t.ok(apart(view.model["Arm_" .. side].CFrame, want) < 0.01, `{side} arm at {f}`)
					t.ok(apart(view.model["Glow_" .. side].CFrame, want) < 0.01, `{side} light at {f}`)
				end
			end
			for _, n in { "LeftHand", "RightHand", "LeftFore", "RightFore" } do
				t.ok(apart(V.sample(n, 155), V.sample(n, 0)) < 0.05, n .. " returns")
			end
			view.destroy()
			source:Destroy()
		end,
		["nothing jumps between frames"] = function(t)
			for _, n in { "Gun", "LeftHand", "RightHand", "LeftFore", "RightFore" } do
				for f = 65, 154 do
					local d = apart(V.sample(n, f), V.sample(n, f + 1))
					t.ok(d < 0.9, `{n} at {f}: {d}`)
				end
			end
		end,
	}
end
