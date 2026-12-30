--!strict
return function(Shared: any)
	local U, T = require(Shared.Rules.UnlockRules) :: any, require(Shared.Data.ProfileTemplate) :: any
	return {
		["in order, one a level, no name twice, every kind in the save"] = function(t)
			local last, seen = 1, {}
			for _, look in U.LIST do
				t.ok(look.level > last, look.word)
				last = look.level
				t.ok(not seen[look.kind .. look.id], look.word)
				seen[look.kind .. look.id] = true
				t.eq(T.TEMPLATE.Worn[look.kind], "")
			end
		end,
		["you wear only what your level opened"] = function(t)
			t.eq(U.may("Gun", "Acid", 5), false)
			t.eq(U.may("Gun", "Acid", 6), true)
			t.eq(U.may("Gun", "", 1), true)
			t.eq(U.may("Suit", "Gold", 99), false, "armor keeps its own colors, whatever an old save says")
			t.eq(U.may("Gun", "Rust", 99), false)
			t.eq(U.may("Hat", "", 99), false)
		end,
		["the next one, and what a jump of levels brought"] = function(t)
			t.eq(U.next(1).level, 2)
			t.eq(U.next(10).id, "Ice")
			t.eq(U.next(20), nil)
			t.eq(#U.between(1, 4), 2)
			t.eq(#U.between(4, 4), 0)
		end,
	}
end
