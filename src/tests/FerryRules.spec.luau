--!strict
return function(Shared: any)
	local R = require(Shared.Rules.FerryRules) :: any
	local LEAVES = R.COMES + 5
	local function limb(v: Vector3?): number
		return if v then math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)) else 0
	end
	return {
		["it comes in and leaves in one smooth line, never jumping"] = function(t)
			local last = R.at(R.COMES - R.FLIES, LEAVES)
			for k = R.COMES - R.FLIES, LEAVES + R.T.space, 0.05 do
				local now = R.at(k, LEAVES)
				t.ok((now.Position - last.Position).Magnitude < 13, `{k}: {(now.Position - last.Position).Magnitude}`)
				t.ok(now.LookVector:Dot(last.LookVector) > math.cos(math.rad(7)), `it snaps round at {k}`)
				last = now
			end
		end,
		["it hangs still and level while you board, and waits when nobody has told it to go"] = function(t)
			for _, k in { R.COMES, R.COMES + 3, LEAVES } do
				local at = R.at(k, nil)
				t.near(at.Position.Y, R.HOVER, 0.01)
				t.ok(at.UpVector.Y > 0.999 and at.LookVector.Z < -0.999)
				t.near(R.hover(k, nil), 1)
			end
		end,
		["it stays over its zone until it is up, then clears the hills"] = function(t)
			for w = 0, R.T.space, 0.1 do
				local at = R.at(LEAVES + w, LEAVES).Position
				local out = (at * Vector3.new(1, 0, 1)).Magnitude
				t.ok(out < 6 or at.Y > 20, `{w}: {out} out at {at.Y}`)
				t.ok(out < 60 or at.Y > 40, `{w}: {out} out at {at.Y}`)
			end
		end,
		["four seats, two a side, room for four"] = function(t)
			for a = 1, R.SEATS do
				local at = R.seat(a)
				t.ok(at.LookVector.X * R.side(a) > 0.999, "it faces out")
				for b = a + 1, R.SEATS do
					t.ok((at.Position - R.seat(b).Position).Magnitude > 3.5)
				end
			end
		end,
		["he ends up in his seat and stays there, and no joint is bent past what the suit can do"] = function(t)
			local Actor = require(Shared.Rules.DropActor) :: any
			for seat = 1, R.SEATS do
				t.ok((R.soldier(R.SAT, seat).Position - R.soldier(9, seat).Position).Magnitude < 0.05)
				t.ok(R.soldier(9, seat).LookVector.X * R.side(seat) > 0.999)
				t.ok(R.soldier(0, seat).Position.Y + R.HOVER < 3.1, "he starts on the ground")
				for w = -2, R.FILM, 0.25 do
					local pose = R.pose(w + 3, w, seat)
					for joint, v in pose do
						local range = Actor.LIMITS[joint:gsub("^Left", ""):gsub("^Right", "")]
						t.ok(v.X >= range[1] - 0.01 and v.X <= range[2] + 0.01, `{joint} {v.X} at {w}`)
						t.ok(limb(v) < 121)
					end
				end
			end
		end,
		["the shots follow each other and the film is over when it is black"] = function(t)
			local seen, last = {}, ""
			for w = -2, R.FILM, 0.1 do
				local shot = R.shot(w, 2)
				if shot.id ~= last then
					t.ok(not seen[shot.id], `{shot.id} twice`)
					seen[shot.id], last = true, shot.id
				end
				t.ok(shot.mm >= 16 and shot.mm <= 60)
			end
			t.eq(last, "home")
			t.ok(R.T.black < R.FILM)
		end,
	}
end
