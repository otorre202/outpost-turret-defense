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
				for _, mine in { false, true } do -- your own, from your eyes, is tipped up
					local normal = R.pose(cut, 0.5, mine).RightVector
					if not mine then
						t.near(math.abs(normal:Dot(R.normal(cut))), 1, 1e-4)
					end
					for swept = -0.1, 1, 0.05 do
						local now, soon = R.pose(cut, swept, mine), R.pose(cut, swept + 0.01, mine)
						t.near(now.LookVector:Dot(normal), 0, 1e-4)
						t.ok((soon.LookVector - now.LookVector):Dot(-now.UpVector) >= -1e-6, "the edge leads")
						t.ok(((soon * V(0, 0, -3.5)) - (now * V(0, 0, -3.5))):Dot(-now.UpVector) > 0, `its tip goes edge first {cut} {swept}`)
					end
				end
			end
		end,
		["body, hands, blade: one after the other, and nothing jumps"] = function(t)
			for cut = 1, 2 do
				local way = math.sign(R.CUTS[cut].to - R.CUTS[cut].from)
				local s = R.CUTS[cut].hit - 0.03 -- on its way in: the hands are ahead of the blade
				local now = R.pose(cut, R.swept(cut, s))
				t.ok((now.Position.X - 0.2) / math.max(0.1, -now.Position.Z) * way > now.LookVector.X / math.max(0.1, -now.LookVector.Z) * way, `hands {cut}`)
				t.ok(R.body(cut, s) * way > R.body(cut, 0) * way, `chest {cut}`)
			end
			for cut = 1, 3 do
				for s = 0, R.CUTS[cut].long + 0.1, 0.002 do
					t.ok(math.abs(R.swept(cut, s + 0.002) - R.swept(cut, s)) < 0.035)
					t.ok((R.pose(cut, R.swept(cut, s + 0.002)).Position - R.pose(cut, R.swept(cut, s)).Position).Magnitude < 0.12)
					t.ok(R.bitten(cut, s + 0.002) > R.bitten(cut, s))
				end
			end
		end,
		["the blade is in front of you when it counts"] = function(t)
			for cut = 1, 3 do
				local at = R.swept(cut, R.CUTS[cut].hit)
				t.near(at, 0.5, 1e-6)
				t.ok(R.pose(cut, at).LookVector:Dot(AHEAD) > 0.8, `{cut}`)
			end
		end,
		["your own: the whole arm swings, and each cut starts where the last one ended"] = function(t)
			for cut = 1, 3 do
				t.ok((R.pose(cut, 0, true).Position - R.pose(cut, 1, true).Position).Magnitude > 2.5, `the fists go across {cut}`)
				local after = R.pose(cut % 3 + 1, 0, true)
				local ended = R.pose(cut, 1, true)
				if cut < 3 then
					t.ok(ended.LookVector:Dot(after.LookVector) > (if cut == 1 then 0.7 else 0.5), `{cut} leads into the next`) -- the heavy one is lifted first
				end
				for swept = 0, 1, 0.1 do
					t.ok(R.pose(cut, swept, true).Position.Z < -1.5, "in front of your eyes")
				end
			end
		end,
		["the cuts follow each other, the last one is the heavy one"] = function(t)
			for cut, c in R.CUTS do
				t.ok(c.wind < c.hit and c.hit + c.bite < c.rest and c.rest <= c.long and c.rest < R.CHAIN, `{cut}`)
			end
			t.ok(R.CUTS[3].hit > R.CUTS[1].hit and R.CUTS[3].bite > R.CUTS[1].bite)
		end,
	}
end
