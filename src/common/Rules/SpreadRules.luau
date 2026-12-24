--!strict
-- How far a shot may stray: a little from the hip, less when you aim, more with every shot and while you move. Pure.
-- The server rolls the shot; the client opens its crosshair by the same rule.
local Arsenal = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("Arsenal"))

local SpreadRules = {}

local REST = 0.12 -- seconds after a shot before the bloom starts to close
local CLOSE = 7 -- degrees a second
local MOVING, LOW = 1.45, 0.75 -- on your feet and going; crouched

export type Bloom = { extra: number, at: number } -- degrees the shots have added, and when it was last a fact

function SpreadRules.new(): Bloom
	return { extra = 0, at = -math.huge }
end

function SpreadRules.settle(b: Bloom, now: number): number
	return math.max(0, b.extra - math.max(0, now - b.at - REST) * CLOSE)
end

-- One more shot. aimed: it grows half as fast.
function SpreadRules.shot(b: Bloom, now: number, spread: Arsenal.Spread, aimed: boolean)
	b.extra = math.min(spread.most, SpreadRules.settle(b, now) + spread.grow * (if aimed then 0.5 else 1))
	b.at = now
end

-- The widest a shot may go, in degrees. aim: 0 from the hip to 1 on the sights. speed: studs a second.
function SpreadRules.cone(b: Bloom, now: number, spread: Arsenal.Spread, aim: number, speed: number, low: boolean): number
	local open = spread.hip + (spread.aim - spread.hip) * math.clamp(aim, 0, 1)
	local gait = 1 + (MOVING - 1) * math.clamp(speed / 16, 0, 1)
	return (open + SpreadRules.settle(b, now)) * gait * (if low then LOW else 1)
end

-- A direction inside the cone. a, b: 0 to 1, rolled by the caller. More shots land near the middle than at the edge.
function SpreadRules.stray(direction: Vector3, cone: number, a: number, b: number): Vector3
	local off = math.rad(cone) * b
	return (CFrame.lookAlong(Vector3.zero, direction) * CFrame.Angles(0, 0, 2 * math.pi * a) * CFrame.Angles(off, 0, 0)).LookVector
end

return SpreadRules
