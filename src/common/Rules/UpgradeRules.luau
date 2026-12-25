--!strict
-- Whether the server sells it: an upgrade of a gun, a turret or the Guardian, or a thing you buy once (level 0 of 1).
local UpgradeRules = {}

function UpgradeRules.check(aboard: boolean, level: number, points: number, cost: number, maxLevel: number, xenite: number?, xeniteCost: number?): (boolean, string?)
	if not aboard then
		return false, "Upgrades are only available aboard the Long Watch."
	elseif level >= maxLevel then
		return false, "That upgrade is already maxed out."
	elseif points < cost then
		return false, "Not enough points."
	elseif (xenite or 0) < (xeniteCost or 0) then
		return false, "Not enough Xenite. Elite enemies drop it."
	end
	return true, nil
end

return UpgradeRules
