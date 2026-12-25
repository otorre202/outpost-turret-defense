--!strict
return function(Shared: any)
	local R = require(Shared.Rules.StrikeRules) :: any
	local Run, Arsenal = require(Shared.Rules.RunRules) :: any, require(Shared.Config.Arsenal) :: any
	local function hurt(kind: any, aside: number): number -- a trooper this far from the middle of the line
		local sum = 0
		for k = 1, kind.count do
			sum += Arsenal.burst(kind.damage, (R.where(kind, k) - Vector3.new(aside, 0, 0)).Magnitude, kind.radius)
		end
		return sum
	end
	return {
		["it comes from far out, passes low but clear of everything, and is gone"] = function(t)
			for name, kind in R.KINDS do
				local last = kind.path(0)
				t.ok(last.Magnitude > 800, name)
				t.ok(kind.path(kind.total).Magnitude > 800, name)
				local low = math.huge
				for s = 0.05, kind.total, 0.05 do
					local at = kind.path(s)
					t.ok((at - last).Magnitude < kind.speed * 0.05 * 1.7, `{name} jumps at {s}`)
					low = math.min(low, at.Y)
					last = at
				end
				t.ok(low > 50 and low < 75, `{name} lowest {low}`)
			end
		end,
		["the strafing run fires with its nose on what it hits, and pulls up before it gets there"] = function(t)
			local kind = R.KINDS.Strafe
			for k = 1, kind.count do
				local s = R.when(kind, k) - kind.fly
				local pose, at = R.pose("Strafe", s), R.where(kind, k)
				t.ok(R.firing(kind, s + 1e-3) or k == kind.count, `{k}`)
				local to = at - pose.Position
				t.ok(to.Magnitude > 180 and to.Magnitude < 600, `{k}: from {to.Magnitude}`)
				t.ok(pose.LookVector:Dot(to.Unit) > math.cos(math.rad(4)), `{k}: off its nose`)
			end
		end,
		["a bomb lands under the craft that let it go"] = function(t)
			local kind = R.KINDS.Bomb
			for k = 1, kind.count do
				t.ok(math.abs(kind.path(R.when(kind, k)).Z - R.where(kind, k).Z) < 4, `{k}`)
				t.near(kind.path(R.when(kind, k) - kind.fly).Y, 66, 2, `{k}: level`)
			end
		end,
		["either one clears troopers off its line, and elites need more than a strafing run"] = function(t)
			t.ok(hurt(R.KINDS.Strafe, 3) >= Run.director(8, 1, false).health, `strafe {hurt(R.KINDS.Strafe, 3)}`)
			t.ok(hurt(R.KINDS.Strafe, 3) < 3 * Run.director(5, 1, false).health)
			t.ok(hurt(R.KINDS.Bomb, 6) >= Run.director(10, 1, false).health, `bombs {hurt(R.KINDS.Bomb, 6)}`)
			t.ok(hurt(R.KINDS.Bomb, 6) > hurt(R.KINDS.Strafe, 3), "the dearer one hits harder")
			t.ok(R.KINDS.Bomb.every > R.KINDS.Strafe.every, "and takes longer to come back")
		end,
		["neither one is free, and the bombs cost more"] = function(t)
			for name, kind in R.KINDS do
				t.ok(kind.unlock and kind.unlock.points > 0, name)
			end
			local strafe, bomb = R.KINDS.Strafe.unlock, R.KINDS.Bomb.unlock
			t.ok(strafe and bomb.points > strafe.points and bomb.xenite > strafe.xenite)
		end,
		["it takes the line with the most on it, and leaves the far ones alone"] = function(t)
			local kind, marks = R.KINDS.Strafe, { { at = Vector3.new(-90, 0, -40), worth = 1 }, { at = Vector3.new(0, 0, -400), worth = 50 } }
			for i = -3, 3 do -- a row going away from the sea, a little to the right
				table.insert(marks, { at = Vector3.new(60 + i * 5, 0, -60 - i * 9), worth = 1 })
			end
			local spot, way = R.best(kind, marks, {})
			t.ok(spot and (spot - Vector3.new(60, 0, -60)).Magnitude < 15, `{spot}`)
			local n, frame = 0, R.frame(spot, way)
			for i = 3, #marks do
				n += if math.abs(frame:PointToObjectSpace(marks[i].at).X) < kind.radius then 1 else 0
			end
			t.eq(n, 7)
			t.eq((R.best(kind, { marks[2] }, {})), nil, "nobody near")
		end,
		["it would rather not fly its line over one of us"] = function(t)
			local marks = { { at = Vector3.new(0, 0, 0), worth = 2 }, { at = Vector3.new(80, 0, -80), worth = 1 } }
			local spot = R.best(R.KINDS.Bomb, marks, { Vector3.new(2, 0, 2) })
			t.eq(spot, marks[2].at)
		end,
	}
end
