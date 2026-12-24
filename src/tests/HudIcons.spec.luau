--!strict
return function(Shared: any)
	local NAMES = (require(Shared.Config.HudIcons) :: any).NAMES
	return {
		["every gun and turret has its drawing on the sheet"] = function(t)
			for _, list in { (require(Shared.Config.Arsenal) :: any).GUNS, (require(Shared.Rules.TurretRules) :: any).KINDS } do
				for id in list do
					t.ok(NAMES[id] ~= nil, id)
				end
			end
			for name, r in NAMES do
				t.ok(r[1] >= 0 and r[2] >= 0 and r[1] + r[3] <= 1024 and r[2] + r[4] <= 1024, name)
			end
		end,
	}
end
