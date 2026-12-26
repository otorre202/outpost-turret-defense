--!strict
-- The view over your soldier's shoulder (spec 2026-12-16-third-person-camera; optional, first person stays the default). Pure.
-- GunClient moves the camera there after Roblox's own first-person camera has turned it, so mouse, stick and thumb work the same in both.
local CameraRules = {}

-- from your eyes, in the camera's space: beside, up and behind; from the hip and aimed (the gun's own zoom comes on top)
local HIP, AIMED = Vector3.new(1.9, 0.45, 7), Vector3.new(2.2, 0.3, 6)
CameraRules.GAP = 0.25 -- studs it keeps from a wall, on top of WIDE
CameraRules.WIDE = 0.35 -- the camera is this thick
CameraRules.OVER = 1.3 -- studs it goes up when there is no room beside you
CameraRules.MOST = 80 -- degrees up or down

function CameraRules.offset(aim: number, left: boolean): Vector3
	local at = HIP:Lerp(AIMED, aim)
	return if left then at * Vector3.new(-1, 1, 1) else at
end

-- How far it may go when there is something at `hit`.
function CameraRules.reach(want: number, hit: number?): number
	return if hit then math.clamp(hit - CameraRules.GAP, 0, want) else want
end

-- How much of your soldier shows with the camera this far from its eyes, 0 to 1.
function CameraRules.seen(away: number): number
	return math.clamp((away - 2.3) / 1.7, 0, 1)
end

-- The crosshair is on something this far from the gun. Does a shot meet something else first?
function CameraRules.blocked(target: number, hit: number?): boolean
	return hit ~= nil and hit < target - 1
end

-- What the others get to see of where you look, in whole degrees.
function CameraRules.pitch(degrees: number): number
	return math.round(math.clamp(degrees, -CameraRules.MOST, CameraRules.MOST))
end

return table.freeze(CameraRules)
