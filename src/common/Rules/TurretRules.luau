--!strict
-- The MG-02's numbers and aim: the Laser Gun Turret in the specs, LaserGun in the saves (spec v1 section 8, ship loop spec "Turret placement"). Pure: angles in degrees,
-- 0 is the way it was placed facing, positive to its left. Damage, health and times are first guesses.
local ShieldRules = require(script.Parent:WaitForChild("ShieldRules"))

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
TurretRules.RISE = 2 -- the pod unfolds into the turret
TurretRules.COOLDOWN = 90 -- before a destroyed one can be called again

-- Turret Workshop upgrades: what a level adds. They cost points, and Xenite from the third level (ship loop spec, "Stakes").
TurretRules.MAX_LEVEL = 5
TurretRules.UPGRADES = table.freeze({
	Damage = table.freeze({ base = TurretRules.DAMAGE, step = 2 }), -- a bolt
	Health = table.freeze({ base = TurretRules.HEALTH, step = 50 }),
	Recall = table.freeze({ base = TurretRules.COOLDOWN, step = -9 }), -- seconds before a lost one can be called again
})

-- Every turret you can call: one of each at a time. wait: the player attribute that says when. once: no second one in a run.
TurretRules.KINDS = table.freeze({
	MG = table.freeze({ name = "turret", wait = "TurretWait" }),
	Mortar = table.freeze({ name = "mortar", wait = "MortarWait", health = 220, recall = 120 }), -- no upgrades yet
	Shield = table.freeze({ name = "shield generator", wait = "ShieldWait", health = ShieldRules.HEALTH, once = true }),
	Sam = table.freeze({ name = "SAM site", wait = "SamWait", health = 220, recall = 120 }),
}) :: { [string]: { name: string, wait: string, health: number?, recall: number?, once: boolean? } }

-- A damaged turret loses these many pieces by now (owner: they break before they fall apart). share: the health it has left.
TurretRules.BREAKS = table.freeze({ 0.8, 0.6, 0.4, 0.2 })
function TurretRules.broken(share: number): number
	local n = 0
	for _, at in TurretRules.BREAKS do
		n += if share <= at then 1 else 0
	end
	return n
end

TurretRules.HOME = 45 -- studs from your landing zone
TurretRules.SLOPE = 20
TurretRules.REACH = 26 -- how far from yourself you can place it
TurretRules.APART = 9 -- studs between two turrets

function TurretRules.stat(name: string, level: number): number
	local info = TurretRules.UPGRADES[name]
	return info.base + info.step * level
end

-- Points and Xenite for the next level up from this one.
function TurretRules.price(level: number): (number, number)
	return math.floor(150 * 1.6 ^ level), math.max(0, level - 1) * 2
end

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
