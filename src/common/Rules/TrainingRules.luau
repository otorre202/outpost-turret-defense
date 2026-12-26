--!strict
-- The training deploy (ship loop spec, "Tutorial"): what comes after what. Pure; TrainingService keeps each player's state and
-- PhaseService runs the easy mission. The weapons locker step waits until there is a second weapon to choose.
local TrainingRules = {}

TrainingRules.POINTS, TrainingRules.XP = 300, 500 -- points at the start, to buy a first upgrade with; XP at the end
TrainingRules.FLOOR = 20 -- health nobody can take from you in training
TrainingRules.EVERY = 2.5 -- seconds between troopers

-- on: what finishes a step, and how often. cap: troopers at once.
type Step = { name: string, on: string, count: number, cap: number }
TrainingRules.STEPS = {
	{ name = "gun", on = "upgraded", count = 1, cap = 0 },
	{ name = "turret", on = "workshop", count = 1, cap = 0 },
	{ name = "deploy", on = "landed", count = 1, cap = 0 },
	{ name = "shoot", on = "kill", count = 3, cap = 2 },
	{ name = "place", on = "placed", count = 1, cap = 0 }, -- quiet, to look round for a spot
	{ name = "hold", on = "kill", count = 6, cap = 5 },
	{ name = "portal", on = "portal", count = 1, cap = 2 },
	{ name = "extract", on = "home", count = 1, cap = 3 },
} :: { Step }
local DEPLOY, SHOOT, PLACE = 3, 4, 5

-- step: into STEPS; 0 before they have chosen, #STEPS + 1 when done. placed: a turret is standing or on its way.
export type State = { step: number, left: number, placed: boolean }

function TrainingRules.new(): State
	return { step = 0, left = 0, placed = false }
end

function TrainingRules.done(s: State): boolean
	return s.step > #TrainingRules.STEPS
end

function TrainingRules.name(s: State): string
	local step = TrainingRules.STEPS[s.step]
	return if step then step.name else "offer"
end

-- Equipment follows the individual even when the server is running a normal encounter.
function TrainingRules.loan(step: string?): string?
	return if step and step ~= "offer" then "MG" else nil
end

-- Down on the planet, or on the way.
function TrainingRules.below(s: State): boolean
	return s.step >= SHOOT and not TrainingRules.done(s)
end

local function to(s: State, step: number)
	if step == PLACE and s.placed then
		step += 1 -- they were quicker than the lesson
	end
	s.step = step
	local info = TrainingRules.STEPS[step]
	s.left = if info then info.count else 0
end

-- Something happened. Returns whether the state changed.
function TrainingRules.event(s: State, what: string): boolean
	if TrainingRules.done(s) then
		return false
	elseif s.step == 0 then
		if what == "start" then
			to(s, 1)
		end
		return what == "start"
	elseif what == "back" or (what == "home" and s.step < #TrainingRules.STEPS) then -- home without the craft: that part again
		local was = TrainingRules.below(s)
		if was then
			s.placed = false
			to(s, DEPLOY)
		end
		return was
	elseif what == "landed" and s.step < DEPLOY then -- they went straight for the pods
		to(s, SHOOT)
		return true
	end
	if what == "placed" then
		s.placed = true
	end
	local info = TrainingRules.STEPS[s.step]
	if info.on ~= what then
		return false
	end
	s.left -= 1
	if s.left <= 0 then
		to(s, s.step + 1)
	end
	return true
end

-- Troopers at once for the players in training together: as many as the furthest along needs.
function TrainingRules.cap(states: { State }): number
	local cap = 0
	for _, s in states do
		local info = TrainingRules.STEPS[s.step]
		cap = math.max(cap, if info then info.cap else 0)
	end
	return cap
end

-- The ride home can be called once one of them has got that far.
function TrainingRules.pickupOpen(states: { State }): boolean
	for _, s in states do
		local name = TrainingRules.name(s)
		if name == "portal" or name == "extract" then
			return true
		end
	end
	return false
end

return table.freeze(TrainingRules)
