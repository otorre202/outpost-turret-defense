--!strict
-- Mission run rules (spec: docs/superpowers/specs/2026-12-19-ship-extraction-loop-design.md).
-- Pure: no services. The server owns each run table and settles it once into the save.
local GameConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("GameConfig"))
local Progression = require(script.Parent.Parent.Config:WaitForChild("Progression"))

local ChainRules = require(script.Parent:WaitForChild("ChainRules"))
local LootRules = require(script.Parent:WaitForChild("LootRules"))

local RunRules = {}

RunRules.SUIT_ARMOR = 25
function RunRules.absorb(armor: number, incoming: number, most: number?): (number, number) -- most: what the suit holds (ArmorRules)
	local available = math.clamp(armor, 0, most or RunRules.SUIT_ARMOR)
	local hit = math.max(0, incoming)
	local blocked = math.min(available, hit)
	return available - blocked, hit - blocked
end

-- How near you are to going down, 0 to 1: your heart in your ears and the red at the edges (Hurt.client). share: of your full health.
RunRules.LOW = 0.35
function RunRules.danger(share: number): number
	return if share <= 0 then 0 else math.max(0, 1 - share / RunRules.LOW)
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
RunRules.REMIND = 75 -- seconds after the order to go home until the commander says it once more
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

export type Run = { haul: number, xenite: number, xp: number, settled: boolean, infantry: number, intercept: boolean, armor: boolean, claimed: { [string]: boolean }, bounty: number, crystals: number, tasks: number, count: number, chain: number, best: number, last: number, kills: number } -- tasks: small jobs done; count: how far into the next; chain, best, last: ChainRules, and when the last kill was
export type Outcome = "extracted" | "lost" -- "lost" covers going down for good and leaving mid-run
export type Payout = { points: number, xenite: number, xp: number, streak: number }

function RunRules.newRun(): Run
	return { haul = 0, xenite = 0, xp = 0, settled = false, infantry = 0, intercept = false, armor = false, claimed = {}, bounty = 0, crystals = 0, tasks = 0, count = 0, chain = 0, best = 0, last = -math.huge, kills = 0 }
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

-- The kill is a link in a chain. now: mission seconds. Returns how long the chain is, and the points it added.
function RunRules.link(run: Run, now: number, window: number): (number, number)
	run.chain, run.last, run.kills = ChainRules.add(run.chain, now - run.last, window), now, run.kills + 1
	run.best = math.max(run.best, run.chain)
	local more = ChainRules.bonus(run.chain)
	run.haul += more
	run.xp += more
	return run.chain, more
end

function RunRules.loot(run: Run, loot: LootRules.Loot)
	run.haul += loot.pieces * loot.points
	run.xp += loot.pieces * loot.points
	run.xenite += loot.xenite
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

-- Each participant counts squad actions from their own landing until boarding.
-- A ship destroyed before unloading also repels the landing.
RunRules.LANDING, RunRules.SHIP, RunRules.TANK = 30, 60, 60
-- When the first orders are done there is always a next small job, in turn, for as long as you stay.
export type Task = { kind: string, need: number, points: number }
RunRules.TASKS = { { kind = "Trooper", need = 10, points = 25 }, { kind = "Dropship", need = 1, points = 40 } } :: { Task }
function RunRules.task(run: Run): Task?
	return if run.infantry == 3 and run.intercept then RunRules.TASKS[run.tasks % #RunRules.TASKS + 1] else nil
end

-- Returns the points of the small job this finished, if it did.
function RunRules.credit(run: Run, kind: string): number?
	if run.settled then return nil end
	local task = RunRules.task(run)
	if task and task.kind == kind then
		run.count += 1
		if run.count >= task.need then
			run.tasks += 1
			run.count = 0
			run.bounty += task.points
			return task.points
		end
		return nil
	end
	if kind == "Trooper" then
		run.infantry = math.min(3, run.infantry + 1)
	elseif kind == "Dropship" then
		run.infantry, run.intercept = 3, true
	elseif kind == "Tank" then
		run.armor = true
	end
	return nil
end

-- The big ones: against the clock, one at a time, each paid once a run and only if you get home. They stack with the orders above.
-- Core: the stolen plasma core lies somewhere out there. Gunship, Armor: the marked one goes down in time. Assault: still standing at the end.
-- Boss: the crawler (CrawlerRules); when its time is up it stays, only the bounty is gone.
RunRules.EVENTS = {
	Core = { seconds = 60, points = 60, xenite = 1 },
	Gunship = { seconds = 45, points = 80, xenite = 1 },
	Armor = { seconds = 50, points = 120, xenite = 2 },
	Boss = { seconds = 150, points = 300, xenite = 3 },
	Assault = { seconds = 45, points = 200, xenite = 3 },
} :: { [string]: { seconds: number, points: number, xenite: number } }
RunRules.BOSS_AT = 360 -- mission seconds, or as soon as nothing else is going on after that
RunRules.CORE_FALL, RunRules.CORE_HOLD = 1.6, 2.5 -- seconds: down from the sky, and holding E at it

-- When the two that nobody sends come, in mission seconds. No two runs alike: half of them open with the core, before the first gunship;
-- in the others it comes when the first tank is through. a, b: random, 0 to 1.
function RunRules.plan(a: number, b: number): { Core: number, Assault: number }
	return { Core = if a < 0.5 then 40 + 30 * a else 270 + 60 * a, Assault = 420 + 60 * b }
end

function RunRules.claim(run: Run, kind: string, marked: number, killed: number?, now: number, deadline: number): boolean
	local reward = RunRules.EVENTS[kind]
	if not reward or run.settled or run.claimed[kind] or marked ~= killed or now >= deadline then
		return false
	end
	run.claimed[kind] = true
	run.bounty += reward.points
	run.crystals += reward.xenite
	return true
end

function RunRules.orders(run: Run): number
	return (if run.infantry == 3 then RunRules.LANDING else 0)
		+ (if run.intercept then RunRules.SHIP else 0)
		+ (if run.armor then RunRules.TANK else 0)
end

function RunRules.preview(run: Run, threat: number, streak: number): number
	local level = math.clamp(math.floor(threat), 1, RunRules.THREAT_MAX)
	local tenths = math.clamp(math.round(streak * 10), STREAK_MIN, STREAK_MAX)
	return whole(run.haul) * (100 + BONUS_PER_THREAT * level) * tenths // 1000 + RunRules.orders(run) + run.bounty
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
	return {
		points = RunRules.preview(run, threat, streak),
		xenite = whole(run.xenite) + run.crystals + (if run.armor then 1 else 0),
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
