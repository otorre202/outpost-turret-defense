--!strict
-- Where the thumb buttons go on a phone and how big they are: Roblox's jump button decides the usual places, and a player can move and
-- resize each one, and the turret icons (Calls) as one block. Saved as shares of the screen (its middle, 0 to 1) and times the usual
-- size, so it lands in the same place on another phone. Pure.
local TouchRules = {}

export type Spot = { center: Vector2, size: number } -- pixels
export type Saved = { [string]: { number } } -- name -> { x, y, times the usual size }, only the changed ones; Fade -> { 0 to FADE }

TouchRules.NAMES = { "Fire", "Aim", "Reload", "Low", "Swap", "Jump", "Calls", "Plasma", "Emp", "Knife" }
TouchRules.LEAST, TouchRules.MOST, TouchRules.STEP = 0.7, 2, 0.1 -- times the usual size, and one press of + or -
TouchRules.FADE, TouchRules.FADE_STEP = 0.8, 0.1 -- how see-through the buttons can get
local SMALL, OFTEN, GAP = 48, 54, 11 -- OFTEN: aim and dash, which you press all the time

-- jump: the middle and size of Roblox's own jump button. The trigger sits beside it, and round the trigger, where a thumb swings: reload, the
-- plasma grenade and aim. Over jump: dash, then the next gun. Above the grenade the other one; above aim the knife, which only comes up
-- next to an enemy.
function TouchRules.usual(jump: Vector2, size: number): { [string]: Spot }
	local fire = math.clamp(math.floor(size * 1.15), 72, 110)
	local fireAt = Vector2.new(jump.X - size / 2 - GAP - fire / 2, jump.Y + size / 2 - fire / 2)
	local function round(degrees: number, across: number): Vector2
		local a = math.rad(degrees)
		return fireAt + Vector2.new(-math.cos(a), -math.sin(a)) * (fire / 2 + GAP + across / 2)
	end
	local aim, plasma = round(90, OFTEN), round(45, SMALL)
	local low = Vector2.new(jump.X, math.min(aim.Y, jump.Y - size / 2 - GAP - OFTEN / 2)) -- in line with aim
	local above = low.Y - OFTEN / 2 - GAP - SMALL / 2
	return {
		Jump = { center = jump, size = size },
		Fire = { center = fireAt, size = fire },
		Reload = { center = round(0, SMALL), size = SMALL },
		Plasma = { center = plasma, size = SMALL },
		Aim = { center = aim, size = OFTEN },
		Low = { center = low, size = OFTEN },
		Swap = { center = Vector2.new(jump.X, above), size = SMALL },
		Emp = { center = Vector2.new(plasma.X, plasma.Y - SMALL - GAP), size = SMALL },
		Knife = { center = Vector2.new(aim.X, above), size = SMALL },
	}
end

-- Keeps the whole button on the screen. size: across, or across and down.
function TouchRules.inside(center: Vector2, size: number | Vector2, screen: Vector2): Vector2
	local half = (if typeof(size) == "Vector2" then size else Vector2.one * (size :: number)) / 2
	return Vector2.new(math.clamp(center.X, half.X, math.max(half.X, screen.X - half.X)), math.clamp(center.Y, half.Y, math.max(half.Y, screen.Y - half.Y)))
end

-- The nearest place to `center` for a round button of this size that covers no other button (round too) and no panel. None: where it was.
-- For the buttons that came later than somebody's own layout.
function TouchRules.free(center: Vector2, size: number, buttons: { Spot }, panels: { Rect }, screen: Vector2): Vector2
	local function clear(at: Vector2): boolean
		if TouchRules.inside(at, size, screen) ~= at then
			return false
		end
		for _, b in buttons do
			if (b.center - at).Magnitude < (b.size + size) / 2 + 3 then
				return false
			end
		end
		for _, p in panels do
			if at.X + size / 2 > p.Min.X and at.X - size / 2 < p.Max.X and at.Y + size / 2 > p.Min.Y and at.Y - size / 2 < p.Max.Y then
				return false
			end
		end
		return true
	end
	if clear(center) then
		return center
	end
	for far = 8, 400, 8 do
		for i = 0, 23 do
			local a = math.pi - (i + 1) // 2 * (if i % 2 == 0 then 1 else -1) * math.pi / 12 -- left first: right is the edge of the screen
			local at = center + Vector2.new(math.cos(a), math.sin(a)) * far
			if clear(at) then
				return at
			end
		end
	end
	return center
end

-- One press bigger (by 1) or smaller (by -1).
function TouchRules.resize(times: number, by: number): number
	return math.clamp(math.round((times + by * TouchRules.STEP) * 10) / 10, TouchRules.LEAST, TouchRules.MOST)
end

-- What a client asks to save. Only known buttons with real numbers get through; nil: refuse all of it.
function TouchRules.clean(asked: any): Saved?
	if type(asked) ~= "table" then
		return nil
	end
	local saved: Saved = {}
	local function between(n: any, least: number, most: number): boolean
		return type(n) == "number" and n >= least and n <= most -- this way round also rejects NaN
	end
	for _, name in TouchRules.NAMES do
		local at = asked[name]
		if at ~= nil then
			if type(at) ~= "table" then
				return nil
			end
			local times = if at[3] == nil then 1 else at[3] -- saves from before there were sizes
			if not (between(at[1], 0, 1) and between(at[2], 0, 1) and between(times, TouchRules.LEAST, TouchRules.MOST)) then
				return nil
			end
			saved[name] = { at[1], at[2], times }
		end
	end
	local fade = asked.Fade
	if fade ~= nil then
		if type(fade) ~= "table" or not between(fade[1], 0, TouchRules.FADE) then
			return nil
		end
		saved.Fade = { fade[1] }
	end
	return saved
end

return table.freeze(TouchRules)
