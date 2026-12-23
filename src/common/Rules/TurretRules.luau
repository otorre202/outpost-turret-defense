--!strict
-- The Laser Gun Turret's numbers and aim (spec v1 section 8, ship loop spec "Turret placement"). Pure: angles in degrees,
-- 0 is the way it was placed facing, positive to its left. Damage, health and times are first guesses.
local TurretRules = {}

TurretRules.RANGE = 30 -- studs
TurretRules.WIDTH = 120 -- the slice it watches
TurretRules.CLOSE = 12 -- studs: this near it defends itself, whichever side they come from
TurretRules.PERIOD = 5 -- seconds for one sweep there and back
TurretRules.BEAM = 9 -- how near the sweep has to pass to notice something
TurretRules.TURN = 240 -- degrees a second, once it has a target
TurretRules.AIMED = 5
TurretRules.DAMAGE = 12
TurretRules.EVERY = 0.2 -- seconds between bolts
TurretRules.HEALTH = 250

TurretRules.FALL = 3 -- the pod is on its way
TurretRules.RISE = 1.4 -- the guns come up out of it
TurretRules.COOLDOWN = 90 -- before a destroyed one can be called again

TurretRules.HOME = 45 -- studs from your landing zone
TurretRules.SLOPE = 20
TurretRules.REACH = 26 -- how far from yourself you can place it
TurretRules.APART = 8 -- studs between two turrets

-- Where the sweep looks, `t` seconds after it came online.
function TurretRules.sweep(t: number): number
	return TurretRules.WIDTH / 2 * math.sin(2 * math.pi * t / TurretRules.PERIOD)
end

-- Where `at` is for a turret at `from`: degrees off its facing, and studs along the ground.
function TurretRules.bearing(from: CFrame, at: Vector3): (number, number)
	local to = from:PointToObjectSpace(at)
	return math.deg(math.atan2(-to.X, -to.Z)), Vector2.new(to.X, to.Z).Magnitude
end

function TurretRules.turn(yaw: number, want: number, dt: number): number
	local step = TurretRules.TURN * dt
	return yaw + math.clamp(want - yaw, -step, step)
end

-- It notices what the sweep passes over and holds on to it anywhere in its slice. Right next to it, it always notices.
function TurretRules.sees(bearing: number, distance: number, yaw: number, held: boolean): boolean
	return distance <= TurretRules.CLOSE or distance <= TurretRules.RANGE and math.abs(bearing) <= TurretRules.WIDTH / 2 + 5 and (held or math.abs(bearing - yaw) <= TurretRules.BEAM)
end

return table.freeze(TurretRules)
