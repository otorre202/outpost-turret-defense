--!strict
return function(Shared: any)
	local R = require(Shared.Rules.DropshipRules) :: any
	local FIELDS = { CFrame.new(-120, 0, -146), CFrame.new(12, 0, -152), CFrame.new(126, 0, -146), CFrame.new(130, 0, 5) * CFrame.Angles(0, math.rad(266), 0), CFrame.new(-118, 0, 60) * CFrame.Angles(0, math.rad(118), 0) }
	-- every way there is to a field
	local function ways(field: CFrame, circles: boolean): { any }
		local list = {}
		for _, from in R.WAYS do
			for _, mirror in { false, true } do
				table.insert(list, R.flight(field, from, mirror, circles))
			end
		end
		return list
	end
	local HOME = Vector3.new(0, 3, -4)
	return {
		["a cleared field brings the next one early, but never on top of the last"] = function(t)
			t.eq(R.early(R.EARLY, 1, 4, 1), true)
			t.eq(R.early(R.EARLY, 1, 4, 2), false)
			t.eq(R.early(R.EARLY, 1, 0, 2), true)
			t.eq(R.early(R.EARLY, 2, 0, 1), false)
			t.eq(R.early(R.EARLY - 1, 0, 0, 1), false)
		end,
		["it flies in one smooth line, never jumping or spinning"] = function(t)
			for _, way in ways(FIELDS[1], false) do
				local last = R.at(0, way)
				for k = 0.05, R.TOTAL, 0.05 do
					local now = R.at(k, way)
					t.ok((now.Position - last.Position).Magnitude < 14, `{k}: {(now.Position - last.Position).Magnitude}`)
					t.ok(now.LookVector:Dot(last.LookVector) > math.cos(math.rad(4)), `it snaps round at {k}`)
					t.ok(now.RightVector:Cross(now.UpVector):Dot(-now.LookVector) > 0.999, "a mirrored flight is still a flight")
					last = now
				end
			end
		end,
		["they come from all over the sky, nose first, and land facing the beachhead"] = function(t)
			for _, field in FIELDS do
				local seen = {}
				for _, way in ways(field, false) do
					local far = (field * R.at(0, way)).Position * Vector3.new(1, 0, 1)
					t.ok(far.Magnitude > 450)
					for _, other in seen do
						t.ok(math.deg(far.Unit:Angle(other)) > 15, "each its own direction")
					end
					table.insert(seen, far.Unit)
					local on = R.at(0.1, way).Position - R.at(0, way).Position
					t.ok(R.at(0, way).LookVector:Dot(on.Unit) > 0.8, "it flies the way it points")
					local down = field * R.at(R.LANDED + 1, way)
					t.ok(down.LookVector:Dot(((HOME - field.Position) * Vector3.new(1, 0, 1)).Unit) > 0.6)
				end
				t.eq(#seen, 6)
			end
		end,
		["it comes from far out and goes back there"] = function(t)
			for _, k in { 0, R.TOTAL } do
				local at = R.at(k).Position
				t.ok(at.X < -500 and at.Y > 150)
			end
		end,
		["it is high over everything but its own field"] = function(t)
			for k = 0, R.TOTAL, 0.1 do
				local at = R.at(k).Position
				t.ok((at * Vector3.new(1, 0, 1)).Magnitude < 14 or at.Y > 25, `{at} at {k}`)
				t.ok(at.X > -300 or at.Y > 125, `{at}: into the wreck or the hills`)
			end
		end,
		["while the ramps are out it hangs still, level, facing the beachhead"] = function(t)
			for k = R.LANDED, R.LEAVES, 0.25 do
				local at = R.at(k)
				t.near(at.Position.Y, R.HOVER, 0.05)
				t.ok(at.LookVector.Z > 0.999 and at.UpVector.Y > 0.999)
			end
			t.near(R.ramp(0), R.SHUT)
			t.near(R.ramp(R.LANDED), R.OPEN)
			t.near(R.ramp(R.LEAVES), R.SHUT)
			-- the end of a ramp, 5 studs out, comes down to the ground
			local tip = R.HOVER + R.HINGE.Y - 5 * math.sin(math.rad(R.OPEN))
			t.ok(tip > 0.3 and tip < 1.4, `{tip}`)
		end,
		["the whole squad is off before it leaves, two at a time"] = function(t)
			for i = 1, 12 do
				local at, side = R.leaves(i)
				t.ok(at > R.LANDED + 0.5 and at < R.LEAVES - 3)
				t.eq(side, if i % 2 == 1 then 1 else -1)
			end
		end,
		["they stand in its bay as it comes down, each in a place of his own by his door"] = function(t)
			for squad = 1, 12 do
				for i = 1, squad do
					local at, _, side = R.bunk(i, squad), R.leaves(i)
					t.eq(math.sign(at.X), side)
					t.ok(math.abs(at.X) < 5.5 and math.abs(at.Z) < 3 and math.abs(at.Y - R.FLOOR) < 0.01, `{i} of {squad}: {at}`)
					for j = 1, i - 1 do
						t.ok((R.bunk(j, squad) - at).Magnitude > 2, `{i} stands in {j}`)
					end
				end
			end
		end,
		["a ship brings what the director wants, never more than there is room for"] = function(t)
			local Run = require(Shared.Rules.RunRules) :: any
			t.eq(R.squad(Run.director(1, 1, false).every, 99), 3)
			t.eq(R.squad(Run.director(10, 2, true).every, 99), 12)
			t.eq(R.squad(1.2, 5), 5)
			t.eq(R.squad(1.2, -3), 0)
			for threat = 1, 10 do -- three fields, each taken until its ship has left: enough for everybody
				local every = Run.director(threat, 1, false).every
				t.ok(3 * R.squad(every, 99) / R.LEAVES >= 0.95 / every, `threat {threat}`)
			end
		end,
		["two launcher rounds bring it down at the start, three later"] = function(t)
			t.ok(R.health(1) > 1 and R.health(4) <= 2)
			t.ok(R.health(5) > 2 and R.health(20) <= 3)
		end,
		["a round meets its hull from any side, and only its hull"] = function(t)
			for _, k in { 3, R.LANDED + 2, R.LEAVES + 6 } do
				local ship = R.at(k)
				local middle = ship * Vector3.new(0, 6.5, 0)
				for _, way in { Vector3.new(60, 5, 3), Vector3.new(-50, 30, 40), Vector3.new(2, 70, 1), Vector3.new(4, 2, -90) } do
					local share = R.struck(ship, middle + way, middle)
					t.ok(share ~= nil and share > 0.2 and share < 1, `{k} {way}: {share}`)
					t.near(R.away(ship, (middle + way):Lerp(middle, share)), 0, 0.01)
					t.ok(R.struck(ship, middle + way, middle + way * 1.5) == nil, "going away from it")
				end
				t.ok(R.struck(ship, middle + Vector3.new(-90, 60, 0), middle + Vector3.new(90, 60, 0)) == nil, "over it")
				t.near(R.away(ship, middle), 0)
			end
			t.near(R.away(CFrame.identity, Vector3.new(31.5, 6.5, 0)), 20)
		end,
		["shot down anywhere, it falls to its spot without a jump and never through the ground"] = function(t)
			for k = 0.2, R.TOTAL - 0.2, 0.6 do
				local from = R.at(k)
				local fall = R.fall(from.Position.Y)
				t.ok(fall > 0.4 and fall < 3.8, `{fall}`)
				local spot = (from.Position + R.speed(k) * fall * 0.6) * Vector3.new(1, 0, 1)
				local last = R.falling(k, 0, fall, spot)
				t.ok((last.Position - from.Position).Magnitude < 0.01)
				for u = 0.05, fall, 0.05 do
					local now = R.falling(k, u, fall, spot)
					t.ok((now.Position - last.Position).Magnitude < 16, `{k} {u}`)
					t.ok(now.Position.Y > -0.01)
					last = now
				end
				t.ok((R.falling(k, fall, fall, spot).Position - spot).Magnitude < 0.01)
			end
		end,
		["high up it goes down flat or tail first, in turn, low down it only rolls over"] = function(t)
			t.eq(R.way(10, "Spin"), "Roll")
			t.eq(R.way(80, nil), "Spin")
			t.eq(R.way(80, "Spin"), "Tail")
			t.eq(R.way(80, "Tail"), "Spin")
			t.eq(R.way(35, "Spin"), "Spin", "no room to stand on its tail")
			for _, way in { "Roll", "Spin", "Tail" } do
				local k = 2.4
				local from = R.at(k)
				local fall = R.fall(from.Position.Y)
				local spot = (from.Position + R.speed(k) * fall * 0.6) * Vector3.new(1, 0, 1)
				local last = R.falling(k, 0, fall, spot, nil, way)
				t.ok((last.Position - from.Position).Magnitude < 0.01 and last.LookVector:Dot(from.LookVector) > 0.999, `{way} jumps`)
				local over = R.ends(fall, way)
				for u = 0.05, over, 0.05 do
					local now = R.falling(k, u, fall, spot, nil, way)
					t.ok((now.Position - last.Position).Magnitude < 16, `{way} {u}`)
					if way == "Tail" then
						t.ok((now * Vector3.new(0, 0, R.LONG)).Y > -0.01, `its tail is in the ground at {u}`)
					end
					last = now
				end
				local done = R.falling(k, over, fall, spot, nil, way)
				t.ok((done.Position - spot).Magnitude < 0.01, `{way} misses`)
				if way ~= "Roll" then
					t.ok(done.UpVector.Y > 0.95, `{way} lies on its belly`)
				end
			end
		end,
		["it goes straight home early on, and from threat 2 round the beachhead first"] = function(t)
			t.ok(R.flight(FIELDS[1], 0, false, false).tour == nil)
			t.eq(R.total(nil), R.TOTAL)
			t.eq(R.CIRCLES, 2)
			t.ok(R.total(R.flight(FIELDS[1], 0, false, true)) < R.CIRCLE_EVERY - 2, "gone before the next one is due")
		end,
		["its round is one smooth line from every field, high over the land, leaning in"] = function(t)
			for _, field in FIELDS do for _, tour in ways(field, true) do
				local from, to = R.circling()
				local last = R.at(R.LEAVES - 0.05, tour)
				for k = R.LEAVES, R.total(tour), 0.05 do
					local now = R.at(k, tour)
					local place = field * now.Position
					t.ok((now.Position - last.Position).Magnitude < 9, `{field}: jumps at {k}`)
					t.ok(now.LookVector:Dot(last.LookVector) > math.cos(math.rad(5)), `{field}: snaps round at {k}`)
					t.ok((now.Position * Vector3.new(1, 0, 1)).Magnitude < 14 or now.Position.Y > 25, `{field}: {now.Position} at {k}`)
					if k > from and k < to then
						local out = (place - R.HOLD) * Vector3.new(1, 0, 1)
						t.near(out.Magnitude, R.WIDE, 0.1)
						t.near(math.deg(math.asin((field * now).UpVector:Dot(-out.Unit))), R.LEAN, 0.5)
					end
					last = now
				end
				t.ok((field * last.Position * Vector3.new(1, 0, 1)).Magnitude > 450 and last.Position.Y > 150)
			end end
		end,
		["its guns reach the beachhead from most of the round, but nobody close under it"] = function(t)
			for _, field in FIELDS do for _, tour in ways(field, true) do
				local from, to = R.circling()
				local hits, all = 0, 0
				for k = from, to, 0.5 do
					local ship = field * R.at(k, tour)
					for i = 1, 2 do
						local yaw, tilt, can = R.aim(ship, i, HOME)
						all += 1
						if can then
							hits += 1
							local muzzle = R.muzzle(ship, i, yaw, tilt)
							t.ok((HOME - muzzle).Unit:Dot(R.gun(ship, i, yaw, tilt).LookVector) > 0.9999, "it points where it shoots")
							t.ok((HOME - muzzle).Magnitude < R.REACH)
						end
						local under = (ship.Position + (R.HOLD - ship.Position).Unit * 25) * Vector3.new(1, 0, 1)
						local _, _, close = R.aim(ship, i, under)
						t.ok(not close, `under it at {k}`)
					end
				end
				t.ok(hits > all * 0.7, `{field}: {hits} of {all}`)
			end end
		end,
		["a burst walks from this side of you to just past you, and is over before the next"] = function(t)
			local ship, spot = Vector3.new(100, 50, 0), Vector3.new(0, 3, 0)
			t.near(R.row(ship, spot, 1).X, -R.SHORT)
			t.near(R.row(ship, spot, R.BURST).X, -R.LONG)
			t.near(R.row(ship, spot, 1).Y, 3)
			t.ok(R.WARN >= 0.8, "time to see the line")
			t.ok(R.WARN + R.BURST * R.BEAT < R.REST - 1)
			t.ok(R.DAMAGE * R.BURST < 60, "a whole burst never takes a full suit")
		end,
		["shot down on its round it falls the same way"] = function(t)
			local tour = R.flight(FIELDS[3], 35, true, true)
			for k = R.LEAVES + 0.5, R.total(tour) - 0.2, 1.1 do
				local from = R.at(k, tour)
				local fall = R.fall(from.Position.Y)
				local spot = (from.Position + R.speed(k, tour) * fall * 0.6) * Vector3.new(1, 0, 1)
				t.ok((R.falling(k, 0, fall, spot, tour).Position - from.Position).Magnitude < 0.01)
				t.ok((R.falling(k, fall, fall, spot, tour).Position - spot).Magnitude < 0.01)
			end
		end,
	}
end
