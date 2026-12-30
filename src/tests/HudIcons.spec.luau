--!strict
return function(Shared: any)
	local HudIcons = require(Shared.Config.HudIcons) :: any
	local NAMES, LIGHT, SIGNS = HudIcons.NAMES, HudIcons.LIGHT, HudIcons.SIGNS
	return {
		["every gun and turret has its drawing on the sheet"] = function(t)
			for _, list in { (require(Shared.Config.Arsenal) :: any).GUNS, (require(Shared.Rules.TurretRules) :: any).KINDS } do
				for id in list do
					t.ok(NAMES[id] or SIGNS[id], id)
					t.ok(LIGHT["glow" .. id] or SIGNS["glow" .. id], "the light round " .. id)
				end
			end
			for _, sheet in { NAMES, LIGHT } do
				for name, r in sheet do
					t.ok(r[1] >= 0 and r[2] >= 0 and r[1] + r[3] <= 1024 and r[2] + r[4] <= 1024, name)
				end
			end
		end,
	}
end
