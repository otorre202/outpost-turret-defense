--!strict
return function(Shared: any)
	local Takes = require(Shared.Takes)
	return {
		["the same take never comes twice running, and every other one can"] = function(t)
			for count = 2, 8 do
				for last = 0, count do
					local seen = {}
					for roll = 0, 0.999, 0.01 do
						local i = Takes.after(last, count, roll)
						t.ok(i >= 1 and i <= count and i ~= last, `{i} after {last} of {count}`)
						seen[i] = true
					end
					for i = 1, count do
						t.eq(seen[i] or false, i ~= last)
					end
				end
			end
			t.eq(Takes.after(1, 1, 0.99), 1)
		end,
		["every take is brought to the loudness of the first"] = function(t)
			local set = Takes.new({ { id = 1, loud = 0.2 }, { id = 2, loud = 0.4, from = 0.5 } })
			for _ = 1, 6 do
				local take, clip, gain = Takes.pick(set)
				t.near(take.loud * gain, 0.2)
				t.eq(clip:GetAttribute("StartMs"), if take.id == 2 then 500 else 0)
			end
		end,
	}
end
