--!strict
-- Player level / XP math. xpToNext is a (placeholder) curve.
local Progression = {}

function Progression.xpToNext(level: number): number
	return 100 + 50 * (level - 1)
end

function Progression.addXP(level: number, xp: number, gain: number): (number, number)
	local newLevel, total = level, xp + math.max(0, gain)
	while total >= Progression.xpToNext(newLevel) do
		total -= Progression.xpToNext(newLevel)
		newLevel += 1
	end
	return newLevel, total
end

return Progression
