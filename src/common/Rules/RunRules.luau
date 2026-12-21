--!strict
-- Mission run rules (spec: docs/superpowers/specs/2026-12-19-ship-extraction-loop-design.md).
-- Pure: no services. The server owns each run table and settles it once into DataService.
local RunRules = {}

RunRules.THREAT_STEP = 120 -- seconds per threat level
RunRules.THREAT_MAX = 10
RunRules.PORTAL_UNLOCK = 180 -- either player may call the portal from minute 3
RunRules.PORTAL_HOLD = 20 -- seconds to hold the portal area while it charges
RunRules.PORTAL_MIN_DIST = 60 -- studs from the beachhead
RunRules.PORTAL_MAX_DIST = 100
RunRules.PORTAL_RECALL = 60 -- a player left outside can call again this long after the last portal closed (owner, 2026-12-21)
RunRules.REVIVE_HOLD = 3
RunRules.REVIVE_WINDOW = 20

-- Whole percent and tenths, so payouts are exact integers.
local BONUS_PER_THREAT = 5 -- +5% of the haul per threat level reached
local LOSS_KEEP_POINTS = 25 -- %
local LOSS_KEEP_XP = 75 -- %
local STREAK_MIN, STREAK_MAX = 10, 15 -- x1.0 .. x1.5 in tenths

export type Run = { haul: number, xenite: number, xp: number, settled: boolean }
export type Outcome = "extracted" | "lost" -- "lost" covers going down for good and leaving mid-run
export type Payout = { points: number, xenite: number, xp: number, streak: number }

function RunRules.newRun(): Run
	return { haul = 0, xenite = 0, xp = 0, settled = false }
end

function RunRules.threatAt(elapsed: number): number
	return math.clamp(1 + math.floor(elapsed / RunRules.THREAT_STEP), 1, RunRules.THREAT_MAX)
end

-- lastPortalClosed: run time the previous portal closed, or nil if none was called yet.
function RunRules.canCallPortal(elapsed: number, lastPortalClosed: number?): boolean
	if elapsed < RunRules.PORTAL_UNLOCK then
		return false
	end
	return lastPortalClosed == nil or elapsed - lastPortalClosed >= RunRules.PORTAL_RECALL
end

function RunRules.canRevive(downedAt: number, now: number): boolean
	return now - downedAt <= RunRules.REVIVE_WINDOW
end

local function whole(n: number): number
	return math.max(0, math.floor(n))
end

-- Settles a run once. Returns nil for a run already settled or an unknown outcome,
-- so a second outcome (death after extraction, leave after defeat) can never pay twice.
function RunRules.settle(run: Run, outcome: string, threat: number, streak: number): Payout?
	if run.settled or (outcome ~= "extracted" and outcome ~= "lost") then
		return nil
	end
	run.settled = true
	local haul, xp = whole(run.haul), whole(run.xp)
	local tenths = math.clamp(math.round(streak * 10), STREAK_MIN, STREAK_MAX)
	if outcome == "lost" then
		return {
			points = haul * LOSS_KEEP_POINTS // 100,
			xenite = 0,
			xp = xp * LOSS_KEEP_XP // 100,
			streak = STREAK_MIN / 10,
		}
	end
	local level = math.clamp(math.floor(threat), 1, RunRules.THREAT_MAX)
	return {
		points = haul * (100 + BONUS_PER_THREAT * level) * tenths // 1000,
		xenite = whole(run.xenite),
		xp = xp,
		streak = math.min(tenths + 1, STREAK_MAX) / 10,
	}
end

return RunRules
