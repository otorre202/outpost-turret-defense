--!strict
return function(Shared: any)
	local P, Icons = require(Shared.Rules.PerkRules) :: any, require(Shared.Config.HudIcons) :: any
	return {
		["three different ones, none you have"] = function(t)
			for _ = 1, 50 do
				local got = P.offer({ "Head", "Arc" }, math.random)
				t.eq(#got, 3)
				t.ok(got[1] ~= got[2] and got[2] ~= got[3] and got[1] ~= got[3])
				t.ok(not table.find(got, "Head") and not table.find(got, "Arc"))
			end
		end,
		["when few are left it offers those, and then nothing"] = function(t)
			local all = {}
			for _, perk in P.LIST do
				table.insert(all, perk.id)
			end
			t.eq(#P.offer(all, math.random), 0)
			table.remove(all)
			t.eq(#P.offer(all, math.random), 1)
		end,
		["each has a picture that exists and a name of its own"] = function(t)
			for _, perk in P.LIST do
				t.ok(Icons.SIGNS[perk.icon], perk.icon)
				t.eq(P.get(perk.id), perk)
			end
			t.eq(#P.split(""), 0)
			t.eq(#P.split("A,B"), 2)
		end,
	}
end
