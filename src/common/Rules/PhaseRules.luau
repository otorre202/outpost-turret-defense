--!strict
-- Pure rules for the match flow; PhaseService does the side effects.
local GameConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("GameConfig"))

local PhaseRules = {}

function PhaseRules.canStart(phase: string, paused: boolean): boolean
	return not paused and (phase == "Intermission" or phase == "Tutorial")
end

-- True when at least one player is present and every present player is ready.
-- Ready flags of players who left are ignored.
function PhaseRules.allReady(ready: { [number]: boolean }, userIds: { number }): boolean
	if #userIds == 0 then
		return false
	end
	for _, id in userIds do
		if not ready[id] then
			return false
		end
	end
	return true
end

function PhaseRules.applyCoreDamage(phase: string, health: number, dmg: number): number
	local floor = if phase == "Tutorial" then GameConfig.TUTORIAL_CORE_FLOOR else 0
	return math.max(floor, health - dmg)
end

function PhaseRules.retreatDue(elapsed: number, wave: number): boolean
	return elapsed >= GameConfig.waveDuration(wave)
end

function PhaseRules.spawnDue(elapsed: number, wave: number): boolean
	return elapsed < GameConfig.spawnCutoff(wave)
end

-- Robots in wave n: min(5 + 2n, 28), scaled by the co-op budget (rounded down).
function PhaseRules.robotCount(wave: number, playerCount: number): number
	return math.floor(math.min(5 + 2 * wave, 28) * GameConfig.coopScale(playerCount).budget)
end

-- Deploy from the Long Watch: when every present player is aboard, they ready up and drop
-- together ("gather"); a player joining a partner who is already on the planet drops at once ("now").
function PhaseRules.deployMode(aboard: { [number]: boolean }, userIds: { number }): "gather" | "now"
	for _, id in userIds do
		if not aboard[id] then
			return "now"
		end
	end
	return "gather"
end

return PhaseRules
