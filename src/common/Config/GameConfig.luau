--!strict
-- Every tunable game number from the design spec, as pure functions.
-- Values marked (placeholder) are first guesses to tune in playtests.
local GameConfig = {}

GameConfig.MAX_PLAYERS = 4 -- owner, 2026-12-24. The place itself must be set to 4 as well (Creator Dashboard).

-- How much more, and how much tougher, for one to four.
local COOP = table.freeze({ { budget = 1, health = 1 }, { budget = 1.6, health = 1.25 }, { budget = 2.1, health = 1.45 }, { budget = 2.5, health = 1.6 } })

function GameConfig.coopScale(playerCount: number): { budget: number, health: number }
	return COOP[math.clamp(playerCount, 1, #COOP)]
end

GameConfig.KILL_REWARD = table.freeze({ Trooper = 10, Heavy = 25, Tank = 60, Dropship = 60, Crawler = 150 })

function GameConfig.armorMax(level: number): number
	return math.min(50 + 20 * level, 150)
end

return GameConfig
