--!strict
return function(Shared: any)
	local T = require(Shared.Data.ProfileTemplate) :: any
	return {
		["migrateLegacy maps old Salvage to Points and old Points to Score"] = function(t)
			local r = T.migrateLegacy({ Salvage = 340, Points = 900 })
			t.eq(r.Points, 340)
			t.eq(r.Score, 900)
		end,
		["migrateLegacy of an empty record gives zeros"] = function(t)
			local r = T.migrateLegacy({})
			t.eq(r.Points, 0)
			t.eq(r.Score, 0)
		end,
		["migrateLegacy ignores non-numbers, NaN and negatives"] = function(t)
			local r = T.migrateLegacy({ Salvage = "9999" :: any, Points = 0 / 0 })
			t.eq(r.Points, 0)
			t.eq(r.Score, 0)
			t.eq(T.migrateLegacy({ Salvage = -50 }).Points, 0)
		end,
		["TEMPLATE starts with the capsule intro not seen"] = function(t)
			t.eq(T.TEMPLATE.SeenIntro, false)
		end,
		["the old upgrades for all guns pay back what they cost, once"] = function(t)
			local data = { Points = 440, Weapons = { PlasmaMG = { Damage = 2, FireRate = 1, Ammo = 0, Reload = 3 } } } :: any
			t.eq(T.refund(data), 100 + 160 + 100 + 80 + 128 + 204)
			t.eq(data.Points, 440 + 772)
			t.eq(data.Weapons.PlasmaMG, nil)
			t.eq(T.refund(data), 0)
			t.eq(data.Points, 440 + 772)
		end,
		["TEMPLATE starts with no gun upgraded and nothing to pay back"] = function(t)
			t.eq(next(T.TEMPLATE.Weapons), nil)
			t.eq(next(T.TEMPLATE.Purchases), nil)
		end,
		["TEMPLATE starts every turret upgrade at 0"] = function(t)
			for kind, shop in require(Shared.Rules.TurretRules).SHOP :: any do
				for name in shop.stats do
					t.eq(T.TEMPLATE.Turrets[kind][name], 0, kind .. name)
				end
			end
		end,
		["TEMPLATE starts a new player at level 1, tutorial not done, not imported"] = function(t)
			t.eq(T.TEMPLATE.Level, 1)
			t.eq(T.TEMPLATE.TutorialDone, false)
			t.eq(T.TEMPLATE.TrainingPaid, false)
			t.eq(T.TEMPLATE.LegacyImported, false)
			t.eq(T.TEMPLATE.Points, 0)
			t.eq(T.TEMPLATE.Xenite, 0)
			t.eq(T.TEMPLATE.Streak, 1)
		end,
		["importLegacy adds the old values once and marks the profile"] = function(t)
			local data = { Points = 10, Score = 5, LegacyImported = false }
			t.eq(T.importLegacy(data, { Salvage = 340, Points = 900 }), true)
			t.eq(data.Points, 350)
			t.eq(data.Score, 905)
			t.eq(data.LegacyImported, true)
			t.eq(T.importLegacy(data, { Salvage = 340, Points = 900 }), false)
			t.eq(data.Points, 350, "second import must not add again")
		end,
		["importLegacy with no old record still marks the profile"] = function(t)
			local data = { Points = 0, Score = 0, LegacyImported = false }
			T.importLegacy(data, nil)
			t.eq(data.LegacyImported, true)
			t.eq(data.Points, 0)
		end,
	}
end
