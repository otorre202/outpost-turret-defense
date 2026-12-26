--!strict
return function(Shared: any)
	local Shop, Turrets, Strikes = require(Shared.Rules.ShopRules) :: any, require(Shared.Rules.TurretRules) :: any, require(Shared.Rules.StrikeRules) :: any
	return {
		["everything there is to buy is on the shelf, once"] = function(t)
			local seen = {}
			for _, item in Shop.ITEMS do
				t.eq(seen[item.id], nil, item.id)
				seen[item.id] = true
				t.ok(item.shop == nil or Turrets.SHOP[item.shop], item.id)
			end
			for id in Turrets.KINDS do
				t.ok(seen[id], id)
			end
			for id in Strikes.KINDS do
				t.ok(seen[id], id)
			end
		end,
		["the shelf asks what the server takes"] = function(t)
			t.eq(Shop.price("MG").points, Turrets.KINDS.MG.price)
			t.eq(Shop.price("Bomb").xenite, Strikes.KINDS.Bomb.unlock.xenite)
			t.eq(Shop.price("Air"), nil, "the Guardian is everybody's")
			t.eq(Shop.attribute("Sam"), "OwnsSam")
			t.eq(Shop.attribute("Strafe"), "StrafeRun")
			t.eq(Shop.attribute("Air"), nil)
		end,
		["every gun is in the armory with its price, and an upgrade always shows a better number"] = function(t)
			local Arsenal, Rules = require(Shared.Config.Arsenal) :: any, require(Shared.Rules.GunRules) :: any
			for id, gun in Arsenal.GUNS do
				t.eq(Shop.item(id).id, id)
				t.eq((Shop.price(id) or {}).points, gun.price, id)
				for _, stat in gun.lines do
					t.ok(Shop.GUN_STATS[stat], stat)
					for level = 0, Rules.MAX - 1 do
						t.ok(Shop.gunStat(id, stat, level) ~= Shop.gunStat(id, stat, level + 1), id .. stat .. level)
					end
				end
			end
			t.eq(#Shop.GUNS, 5)
			t.eq(Shop.gunStat("RL04", "Carry", 0), "4")
			t.eq(Shop.gunStat("AR01", "Aim", 2), "+20%")
			t.eq(Shop.gunStat("LMG03", "Damage", 1), "13.5")
		end,
		["it says how much is missing, never less than nothing"] = function(t)
			local points, xenite = Shop.short(440.7, 1, { points = 1500, xenite = 3 })
			t.eq(points, 1060)
			t.eq(xenite, 2)
			points, xenite = Shop.short(5000, 9, { points = 1500, xenite = 3 })
			t.eq(points + xenite, 0)
		end,
		["every sign the shops ask for is on the sheet"] = function(t)
			local signs = (require(Shared.Config.HudIcons) :: any).SIGNS
			local function look(it: any)
				for k, v in it do
					if k == "icon" then
						t.ok(signs[v], v)
					elseif type(v) == "table" then
						look(v)
					end
				end
			end
			look(Shop)
		end,
		["the words stay short enough to read at a glance"] = function(t)
			for _, item in Shop.ITEMS do
				t.ok(#item.line <= 54, item.id)
				t.ok(#item.title <= 13, item.id)
			end
			for _, item in Shop.GEAR do
				t.ok(#item.line <= 54 and #item.title <= 17, item.id)
				t.ok(#item.pro <= 24 and #item.con <= 24, item.id)
				for _, info in item.stats do
					t.ok(Turrets.SHOP[item.id].stats[info.stat], item.id .. info.stat)
				end
			end
			for _, item in Shop.GUNS do
				t.ok(#item.line <= 54, item.id)
				t.ok(#item.title <= 17, item.id)
				t.ok(#item.pro <= 24 and #item.con <= 24, item.id)
			end
			t.eq(Shop.number(1200), "1,200")
			t.eq(Shop.number(440), "440")
		end,
	}
end
