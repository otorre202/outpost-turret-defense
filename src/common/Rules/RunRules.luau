--!strict
-- Mission run rules (spec: docs/superpowers/specs/2026-12-19-ship-extraction-loop-design.md).
-- Pure: no services. The server owns each run table and settles it once into the save.
local GameConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("GameConfig"))
local Progression = require(script.Parent.Parent.Config:WaitForChild("Progression"))

local RunRules = {}

RunRules.SUIT_ARMOR = 25
function RunRules.absorb(armor: number, incoming: number): (number, number)
	local available = math.clamp(armor, 0, RunRules.SUIT_ARMOR)
	local hit = math.max(0, incoming)
	local blocked = math.min(available, hit)
	return available - blocked, hit - blocked
end

-- Your menu stops the world only while you are alone in it (owner, 2026-12-24: a partner's pause must not stop you).
function RunRules.mayPause(players: number): boolean
	return players <= 1
end

RunRules.THREAT_STEP = 120 -- seconds per threat level
RunRules.THREAT_MAX = 10
RunRules.PICKUP_UNLOCK = 180 -- anybody may call the ride home from minute 3
RunRules.PICKUP_MIN_DIST = 60 -- studs from the beachhead
RunRules.PICKUP_MAX_DIST = 150
RunRules.PICKUP_RADIUS = 12 -- studs: everyone this close when it finishes goes home
RunRules.PICKUP_RECALL = 60 -- one left behind can call again this long after the last one left (owner, 2026-12-21)
RunRules.REVIVE_HOLD = 3 -- seconds a partner holds to get you up
RunRules.REVIVE_WINDOW = 20 -- seconds on the ground before you are out
RunRules.REVIVE_RANGE = 6 -- studs
RunRules.REVIVE_HEALTH = 0.4 -- of your full health
RunRules.MAX_ALIVE = 28 -- the robots' frame budget
RunRules.ELITE_FROM = 3 -- elites carry the Xenite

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

-- Seconds until the ride home can be called. lastPickup: run time the previous one left, or nil.
function RunRules.pickupWait(elapsed: number, lastPickup: number?): number
	local opens = if lastPickup then lastPickup + RunRules.PICKUP_RECALL else 0
	return math.max(0, math.max(opens, RunRules.PICKUP_UNLOCK) - elapsed)
end

function RunRules.canCallPickup(elapsed: number, lastPickup: number?): boolean
	return RunRules.pickupWait(elapsed, lastPickup) <= 0
end

export type Director = { every: number, cap: number, health: number, damage: number, speed: number, shooters: number, eliteChance: number }

-- What the planet throws at you: seconds between robots, how many at once, how tough each one is. All first guesses.
-- surge: the craft is on its way, or waiting.
function RunRules.director(threat: number, players: number, surge: boolean): Director
	local coop = GameConfig.coopScale(players)
	local n = math.clamp(threat, 1, RunRules.THREAT_MAX)
	local first = n == 1 -- the first two minutes are for settling in (owner, 2026-12-24)
	return {
		every = (if first then 6 else math.max(1.2, 5 - 0.38 * n)) / coop.budget / (if surge then 2 else 1),
		cap = math.min(RunRules.MAX_ALIVE, math.floor((if first then 5 else 5 + 2 * n) * coop.budget) + (if surge then 6 else 0)),
		health = 0.85 * (if first then 58 else 70 + 14 * (n - 1)) * coop.health, -- 15% off (owner, 2026-12-24)
		damage = if first then 3 else 3 + n, -- one bolt
		speed = if first then 9.5 else 10 + 0.7 * n,
		shooters = if first then 1 else 2 + n // 4, -- aiming at the same player or turret at once
		eliteChance = if n >= RunRules.ELITE_FROM then 0.08 + 0.02 * (n - RunRules.ELITE_FROM) else 0,
	}
end

-- One kill, into the run: 10% more per threat level, elites count triple and drop Xenite. Returns the points it added.
function RunRules.addKill(run: Run, base: number, threat: number, elite: boolean): number
	local worth = (if elite then 3 else 1) * base * (9 + threat) // 10
	run.haul += worth
	run.xp += worth
	if elite then
		run.xenite += if threat >= 6 then 2 else 1
	end
	return worth
end

-- On the ground: `left` before you are out, `held` how long a partner has been at it.
export type Down = { left: number, held: number }
function RunRules.newDown(): Down
	return { left = RunRules.REVIVE_WINDOW, held = 0 }
end

-- The countdown waits while a partner is holding. Letting go loses the hold.
function RunRules.tickDown(d: Down, dt: number, helped: boolean): "down" | "up" | "out"
	if helped then
		d.held += dt
		return if d.held >= RunRules.REVIVE_HOLD - 1e-6 then "up" else "down"
	end
	d.held = 0
	d.left = math.max(0, d.left - dt)
	return if d.left <= 1e-6 then "out" else "down"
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

-- Adds a payout to a save.
function RunRules.bank(data: any, payout: Payout, seconds: number)
	data.Points += payout.points
	data.Score += payout.points
	data.Xenite += payout.xenite
	data.Level, data.XP = Progression.addXP(data.Level, data.XP, payout.xp)
	data.Streak = payout.streak
	data.BestTime = math.max(data.BestTime, math.floor(seconds))
end

return RunRules
