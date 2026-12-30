--!strict
return function(Shared: any)
	local R = require(Shared.Rules.SwordRules) :: any
	local V, AHEAD = Vector3.new, Vector3.new(0, 0, -1)
	return {
		["reaches what is in front, not behind, above or far off"] = function(t)
			t.ok(R.reaches(Vector3.zero, AHEAD, V(3, 0, -8)))
			t.ok(R.reaches(Vector3.zero, AHEAD, V(1, 0, 1)), "standing in you")
			t.ok(not R.reaches(Vector3.zero, AHEAD, V(0, 0, 8)))
			t.ok(not R.reaches(Vector3.zero, AHEAD, V(0, 9, -4)))
			t.ok(not R.reaches(Vector3.zero, AHEAD, V(0, 0, -R.REACH - 1)))
			t.ok(not R.reaches(Vector3.zero, AHEAD, V(0 / 0, 0, -4)), "NaN")
		end,
		["three in a row, then from the start"] = function(t)
			t.eq(R.next(0, 0), 1)
			t.eq(R.next(1, 0.3), 2)
			t.eq(R.next(3, 0.5), 1)
			t.eq(R.next(2, 5), 1, "too late: a new row")
		end,
		["the blade lies in the plane it cuts, edge first"] = function(t)
			for cut = 1, 3 do
				local normal = R.normal(cut)
				for i, s in { 0.05, 0.1, 0.15, 0.3, 0.05, 0.1, 0.15, 0.3 } do
					local mine = i > 4 -- your own, from your eyes
					local now, soon = R.hand(cut, s, mine), R.hand(cut, s + 0.004, mine)
					t.near(now.LookVector:Dot(normal), 0, 1e-4)
					t.near(now.LookVector.Magnitude, 1, 1e-4)
					t.ok((soon.LookVector - now.LookVector):Dot(-now.UpVector) >= -1e-6, "the edge leads")
				end
			end
		end,
		["body, hands, blade: one after the other, and nothing jumps"] = function(t)
			for cut = 1, 2 do
				local way = math.sign(R.CUTS[cut].to - R.CUTS[cut].from)
				local s = R.HIT - 0.03 -- on its way in: the hands are ahead of the blade
				local now = R.hand(cut, s)
				t.ok((now.Position.X - 0.2) / math.max(0.1, -now.Position.Z) * way > now.LookVector.X / math.max(0.1, -now.LookVector.Z) * way, `hands {cut}`)
				t.ok(R.body(cut, s) * way > R.body(cut, 0) * way, `chest {cut}`)
			end
			for cut = 1, 3 do
				for s = 0, 0.6, 0.002 do
					t.ok(math.abs(R.swept(s + 0.002) - R.swept(s)) < 0.035)
					t.ok((R.hand(cut, s + 0.002).Position - R.hand(cut, s).Position).Magnitude < 0.12)
					t.ok(R.bitten(s + 0.002) > R.bitten(s))
				end
			end
		end,
		["the blade is in front of you when it counts"] = function(t)
			for cut = 1, 3 do
				local best = -1
				for s = 0, R.HIT + 0.03, 0.005 do
					best = math.max(best, math.min(R.hand(cut, s).LookVector:Dot(AHEAD), R.hand(cut, s, true).LookVector:Dot(AHEAD)))
				end
				t.ok(best > 0.95, `{cut} {best}`)
			end
		end,
	}
end
