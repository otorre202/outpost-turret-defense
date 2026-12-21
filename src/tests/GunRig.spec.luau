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
