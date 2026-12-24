--!strict
-- Where the thumb buttons go on a phone: Roblox's jump button decides the usual places, and a player can move each one.
-- A moved button is saved as shares of the screen (its middle, 0 to 1), so it lands in the same place on another phone. Pure.
local TouchRules = {}

export type Spot = { center: Vector2, size: number } -- pixels
export type Saved = { [string]: { number } } -- name -> { x, y }, only the moved ones

TouchRules.NAMES = { "Fire", "Aim", "Reload", "Low", "Swap", "Jump" }
local SMALL, GAP = 56, 12

-- jump: the middle and size of Roblox's own jump button. Fire sits beside it with Aim and Reload above; over jump, crouch and the next gun.
function TouchRules.usual(jump: Vector2, size: number): { [string]: Spot }
	local fire = math.clamp(math.floor(size * 1.15), 72, 110)
	local bottom = jump.Y + size / 2
	local fireAt = Vector2.new(jump.X - size / 2 - GAP - fire / 2, bottom - fire / 2)
	return {
		Jump = { center = jump, size = size },
		Fire = { center = fireAt, size = fire },
		Aim = { center = Vector2.new(fireAt.X, bottom - fire - 10 - SMALL / 2), size = SMALL },
		Reload = { center = Vector2.new(fireAt.X, bottom - fire - 10 - SMALL * 1.5 - GAP), size = SMALL },
		Low = { center = Vector2.new(jump.X, jump.Y - size / 2 - GAP - SMALL / 2), size = SMALL },
		Swap = { center = Vector2.new(jump.X, jump.Y - size / 2 - GAP * 2 - SMALL * 1.5), size = SMALL },
	}
end

-- Keeps the whole button on the screen.
function TouchRules.inside(center: Vector2, size: number, screen: Vector2): Vector2
	local half = size / 2
	return Vector2.new(math.clamp(center.X, half, math.max(half, screen.X - half)), math.clamp(center.Y, half, math.max(half, screen.Y - half)))
end

-- What a client asks to save. Only known buttons with real numbers get through; nil: refuse all of it.
function TouchRules.clean(asked: any): Saved?
	if type(asked) ~= "table" then
		return nil
	end
	local saved: Saved = {}
	for _, name in TouchRules.NAMES do
		local at = asked[name]
		if at ~= nil then
			if type(at) ~= "table" then
				return nil
			end
			local x, y = at[1], at[2]
			if type(x) ~= "number" or type(y) ~= "number" or not (x >= 0 and x <= 1 and y >= 0 and y <= 1) then -- this way round also rejects NaN
				return nil
			end
			saved[name] = { x, y }
		end
	end
	return saved
end

return table.freeze(TouchRules)
