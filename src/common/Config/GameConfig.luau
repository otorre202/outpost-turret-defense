--!strict
-- Every tunable game number from the design spec, as pure functions.
-- Values marked (placeholder) are first guesses to tune in playtests.
local GameConfig = {}

GameConfig.MAX_PLAYERS = 2

function GameConfig.coopScale(playerCount: number): { budget: number, health: number }
	if playerCount >= 2 then
		return { budget = 1.6, health = 1.25 }
	end
	return { budget = 1, health = 1 }
end

GameConfig.KILL_REWARD = table.freeze({ Trooper = 10, Heavy = 25, Tank = 60, Dropship = 120 })

function GameConfig.armorMax(level: number): number
	return math.min(50 + 20 * level, 150)
end

return GameConfig
