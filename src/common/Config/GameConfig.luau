--!strict
-- Every tunable game number from the design spec, as pure functions.
-- Values marked (placeholder) are first guesses to tune in playtests.
local GameConfig = {}

GameConfig.MAX_PLAYERS = 2
GameConfig.TUTORIAL_CORE_FLOOR = 50

local WAVE_BASE_SECONDS = 150
local WAVE_STEP_SECONDS = 10
local WAVE_MAX_SECONDS = 300
local SPAWN_CUTOFF_SHARE = 0.75

function GameConfig.waveDuration(wave: number): number
	return math.min(WAVE_BASE_SECONDS + WAVE_STEP_SECONDS * (wave - 1), WAVE_MAX_SECONDS)
end

function GameConfig.spawnCutoff(wave: number): number
	return GameConfig.waveDuration(wave) * SPAWN_CUTOFF_SHARE
end

function GameConfig.enemyLevel(wave: number, careerPower: number): number
	return wave + math.floor(careerPower / 10)
end

function GameConfig.coopScale(playerCount: number): { budget: number, health: number }
	if playerCount >= 2 then
		return { budget = 1.6, health = 1.25 }
	end
	return { budget = 1, health = 1 }
end

function GameConfig.waveSurviveReward(wave: number): number
	return 50 + 15 * wave
end

GameConfig.KILL_REWARD = table.freeze({ Trooper = 10, Heavy = 25, Tank = 60, Dropship = 120 })

export type Milestone = { bonusPoints: number, ammoRefill: boolean, strafeChance: number, bombingRun: boolean }

function GameConfig.milestone(wave: number): Milestone
	local every5 = wave > 0 and wave % 5 == 0
	return {
		bonusPoints = if every5 then 100 + 20 * wave else 0, -- (placeholder)
		ammoRefill = every5,
		strafeChance = if wave > 0 and wave % 10 == 0 then 0.25 else 0,
		bombingRun = wave > 0 and wave % 25 == 0,
	}
end

function GameConfig.armorMax(level: number): number
	return math.min(50 + 20 * level, 150)
end

return GameConfig
