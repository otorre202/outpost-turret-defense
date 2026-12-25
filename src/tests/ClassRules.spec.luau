--!strict
return function(Shared: any)
	local C, G, A, Shop = require(Shared.Rules.ClassRules) :: any, require(Shared.Rules.GunRules) :: any, require(Shared.Config.Arsenal) :: any, require(Shared.Rules.ShopRules) :: any
	local function soldier(class: string?): Instance
		local f = Instance.new("Folder")
		f:SetAttribute("Class", class)
		return f
	end
	return {
		["four classes, each with a gun that exists and a gadget nobody else has"] = function(t)
			local seen, n = {}, 0
			for name, class in C.CLASSES do
				n += 1
				t.ok(A.GUNS[class.gun], name)
				t.ok(C.GADGETS[class.gadget] and not seen[class.gadget], name)
				seen[class.gadget] = true
				for stat in class.perk do
					t.ok(stat == "Aim" or table.find({ "Damage", "FireRate", "Ammo", "Reload" }, stat), stat)
				end
			end
			t.eq(n, 4)
			t.ok(C.CLASSES[C.START])
		end,
		["a class makes its own gun better and leaves the others alone"] = function(t)
			local none, engineer, raider, corpsman = soldier(nil), soldier("Engineer"), soldier("Raider"), soldier("Corpsman")
			t.eq(G.of(engineer, "TC16", "Ammo"), 42)
			t.eq(G.of(raider, "TC16", "Ammo"), 30)
			t.near(G.of(raider, "AR01", "Reload"), 1.7 * 0.75, 1e-6)
			t.eq(G.of(engineer, "AR01", "Reload"), 1.7)
			t.ok(G.spread(corpsman, "LMG03").hip < G.spread(raider, "LMG03").hip)
			t.near(G.of(none, "AR01", "Reload"), G.of(raider, "AR01", "Reload"), 1e-6) -- whoever has none yet is a Raider
			t.eq(C.of(soldier("Nonsense")).gun, "AR01")
		end,
		["every gun magazine is a whole number of rounds for every class and level"] = function(t)
			for class in C.CLASSES do
				for id, gun in A.GUNS do
					for level = 0, G.MAX do
						local s = soldier(class)
						s:SetAttribute(id .. "Ammo", level)
						t.eq(G.of(s, id, "Ammo") % 1, 0, class .. id)
					end
				end
			end
		end,
		["a gadget is ready again only after it has stopped working"] = function(t)
			for name, g in C.GADGETS do
				t.ok(g.every > g.lasts, name)
			end
		end,
		["the menu shows every class with three short rows"] = function(t)
			t.eq(#Shop.CLASSES, 4)
			for _, item in Shop.CLASSES do
				local class = C.CLASSES[item.id]
				t.ok(class, item.id)
				t.eq(Shop.item(item.id).id, item.id)
				t.eq(#item.rows, 3, item.id)
				t.eq(item.rows[1].word, Shop.item(class.gun).title)
				t.eq(item.rows[3].word, Shop.GADGETS[class.gadget].word)
				for _, row in item.rows do
					t.ok(#row.line <= 42, row.line)
				end
			end
		end,
	}
end
