--!strict
return function(Shared: any)
	local R = require(Shared.Config.RadioLines) :: any
	return {
		["every line can be spoken, once, by somebody we know"] = function(t)
			local seen = {}
			for _, line in R.LINES do
				t.eq(seen[line.name], nil)
				seen[line.name] = true
				t.ok(#line.text > 0 and #line.text <= 300, line.name) -- Roblox's limit
				t.ok(R.WHO[line.who] ~= nil, line.name)
				t.eq(R.get(line.name), line)
			end
			t.eq(R.get(nil), nil)
			t.eq(R.get("nothing"), nil)
		end,
		["every lane a ship can come down has its name on the radio"] = function(t)
			local fields = game:GetService("CollectionService"):GetTagged("LandingField")
			t.ok(#fields > 0, "the map has landing fields")
			for _, field in fields do
				local lane = field:GetAttribute("Lane")
				t.ok(R.get(lane) ~= nil, tostring(lane))
			end
		end,
	}
end
