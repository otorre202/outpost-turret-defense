--!strict
-- GunRig held pose: where the gun sits on the body and where the hands go
-- (user reference 2026-12-20: shouldered, right hand at the trigger, left hand under the barrel).
return function(_Shared: any)
	-- a clone, so edits aren't served from the module cache (BUG-015)
	local GunRig = require(game:GetService("ReplicatedStorage"):WaitForChild("GunRig"):Clone()) :: any
	local function torso(size: Vector3): BasePart
		local p = Instance.new("Part")
		p.Size = size
		return p
	end
	local SIZES = { Vector3.new(2, 1.6, 1), Vector3.new(1.85, 1.62, 1.43) } -- classic R15, deep blocky avatar
	return {
		["Blender clips have live elbow tracks and recover to neutral"] = function(t)
			local _, start = GunRig.drawC0(CFrame.identity, 0)
			local _, lift = GunRig.drawC0(CFrame.identity, 8/27)
			t.ok(lift > start and start > 0, "elbow opens during lift")
			local kick, flex = GunRig.kick(1/30)
			t.ok(kick.Z > 0.1 and flex > 0, "gun moves back and elbows yield")
			local recovered, endFlex = GunRig.kick(0.25)
			t.near(recovered.Position.Magnitude, 0, 1e-5, "settled")
			t.near(endFlex, 0, 1e-5, "relaxed")
			local first = GunRig.breathe(0)
			local last = GunRig.breathe(3.6)
			t.near((first.Position - last.Position).Magnitude, 0, 1e-5, "seamless breath")
		end,
		["reach correction keeps a bent elbow without shifting reachable grips"] = function(t)
			local start = Vector3.new(1, 2, 3)
			local near = GunRig.reachCorrection(start, start + Vector3.xAxis, 1.5)
			t.near(near.Magnitude, 0, 1e-5, "no drift")
			local target = start + Vector3.new(0, 0, -2)
			local fix = GunRig.reachCorrection(start, target, 1.5)
			t.near((target + fix - start).Magnitude, 1.5, 1e-5, "support hand within reach")
			t.near(fix.Z, 0.5, 1e-5, "back along the reach direction")
		end,
		["draw starts muzzle down and seats at the exact shoulder pose"] = function(t)
			local ready = GunRig.restC0(torso(SIZES[2]))
			t.ok(GunRig.drawC0(ready, 0).LookVector.Y < -0.4, "low ready")
			local final = GunRig.drawC0(ready, 1)
			t.near((final.Position - ready.Position).Magnitude, 0, 1e-5, "stock seated")
			t.near(final.LookVector:Dot(ready.LookVector), 1, 1e-5, "level")
		end,
		["the gun points body-forward once the chest turns by BLADE"] = function(t)
			for _, size in SIZES do
				local body = CFrame.Angles(0, -GunRig.BLADE, 0) * GunRig.restC0(torso(size))
				local look = body.LookVector
				t.near(look.X, 0, 1e-6, tostring(size))
				t.near(look.Z, -1, 1e-6, tostring(size))
			end
		end,
		["the stock sits at the chest front, right of centre, scaled by the torso"] = function(t)
			for _, size in SIZES do
				local c0 = GunRig.restC0(torso(size))
				local butt = c0.Position - c0.LookVector * 0.47
				t.near(butt.Z, -0.5 * size.Z + 0.12, 1e-6, "just inside the chest front " .. tostring(size))
				t.near(butt.X, 0.2 * size.X, 1e-6, "right shoulder side " .. tostring(size))
				t.ok(butt.Y > 0.3 * size.Y, "shoulder height " .. tostring(size))
			end
		end,
		["hands: right on the gun's right side at the grip, left under the barrel ahead of the ammo box"] = function(t)
			local r, l = GunRig.GRIPS.Right.Position, GunRig.GRIPS.Left.Position
			t.ok(r.X < 0 and r.Z < -0.8 and r.Z > -1.1, "right on the pistol grip " .. tostring(r))
			t.ok(l.Y < -0.24 and l.Z > 0.03, "left under the barrel, ahead of the box front (z 0.03) " .. tostring(l))
			t.ok(GunRig.GRIPS.Left.RightVector.Y > 0.9, "left palm up")
		end,
	}
end
