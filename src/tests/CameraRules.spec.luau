--!strict
return function(Shared: any)
	local C = require(Shared.Rules.CameraRules) :: any
	local GunRig = require(game:GetService("ReplicatedStorage"):WaitForChild("GunRig"):Clone()) :: any
	return {
		["over the shoulder: beside and behind you, closer when you aim, mirrored on the left"] = function(t)
			local right, left, aimed = C.offset(0, false), C.offset(0, true), C.offset(1, false)
			t.ok(right.X > 0 and right.Z > 0)
			t.eq(left, Vector3.new(-right.X, right.Y, right.Z))
			t.ok(aimed.Z < right.Z)
		end,
		["a wall pulls the camera in, never past you and never into the wall"] = function(t)
			t.eq(C.reach(7, nil), 7)
			t.near(C.reach(7, 3), 3 - C.GAP, 1e-6)
			t.eq(C.reach(7, 0.1), 0)
			t.eq(C.reach(2, 5), 2)
		end,
		["your soldier fades before the camera is inside it"] = function(t)
			t.eq(C.seen(0), 0)
			t.eq(C.seen(2), 0)
			t.eq(C.seen(7), 1)
			t.ok(C.seen(3) > 0 and C.seen(3) < 1)
		end,
		["the crosshair warns only when something is in the way of the gun"] = function(t)
			t.eq(C.blocked(50, nil), false)
			t.eq(C.blocked(50, 49.6), false) -- the target itself
			t.eq(C.blocked(50, 10), true)
		end,
		["only a sane pitch gets to the others"] = function(t)
			t.eq(C.pitch(12.4), 12)
			t.eq(C.pitch(500), 80)
			t.eq(C.pitch(-500), -80)
		end,
		["the gun and the head go where you look, the chest halfway"] = function(t)
			local torso = Instance.new("Part")
			torso.Size = Vector3.new(1.85, 1.62, 1.43)
			local blade = CFrame.Angles(0, GunRig.BLADE, 0)
			for _, deg in { -60, 0, 35, 70 } do
				local p = math.rad(deg)
				local waist, neck, gun = GunRig.pitched(torso, p, CFrame.identity)
				local chest = waist * blade:Inverse()
				local want = CFrame.Angles(p, 0, 0).LookVector
				t.near((chest * gun).LookVector:Dot(want), 1, 1e-4, `gun {deg}`)
				t.near((chest * (neck * blade)).LookVector:Dot(want), 1, 1e-4, `head {deg}`)
			end
			local _, _, level = GunRig.pitched(torso, 0, CFrame.identity)
			t.near((level.Position - GunRig.restC0(torso).Position).Magnitude, 0, 1e-5, "level is the pose as it was")
		end,
	}
end
