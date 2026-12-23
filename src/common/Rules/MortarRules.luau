--!strict
-- The MT-03 plasma mortar (owner, 2026-12-23: the player picks where each round lands, from above; this replaces spec v1's bubble).
-- Pure. Range, reload and damage are first guesses.
local MortarRules = {}

MortarRules.RANGE = 130 -- studs
MortarRules.CLOSE = 18 -- nearer than this the tube can't reach
MortarRules.RELOAD = 5 -- seconds between rounds
MortarRules.AIM = 0.4 -- the tube settles on the spot before it fires
MortarRules.SPLASH = 13 -- studs
MortarRules.DAMAGE = 110 -- in the middle of it
MortarRules.USE = 12 -- how near you have to stand
MortarRules.BARREL = 3.4 -- studs from the pivot to the muzzle
MortarRules.GRAVITY = Vector3.new(0, -70, 0)

-- What a round does this far from where it lands: 40% of it at the edge, nothing past it.
function MortarRules.damage(away: number): number
	return if away > MortarRules.SPLASH then 0 else MortarRules.DAMAGE * (1 - 0.6 * away / MortarRules.SPLASH)
end

-- The nearest spot it can hit. from: the mortar.
function MortarRules.reach(from: Vector3, spot: Vector3): Vector3
	local flat = (spot - from) * Vector3.new(1, 0, 1)
	local away = flat.Magnitude
	if away < 0.1 then
		flat, away = Vector3.new(0, 0, -1), 1
	end
	return from + flat / away * math.clamp(away, MortarRules.CLOSE, MortarRules.RANGE)
end

-- The shot: where it leaves the muzzle, how fast, and seconds until it lands.
function MortarRules.solve(pivot: Vector3, spot: Vector3): (Vector3, Vector3, number)
	local time = 1.5 + (spot - pivot).Magnitude / 90
	local from, speed = pivot, Vector3.zero
	for _ = 1, 4 do -- the muzzle moves with the angle, and the angle with the muzzle
		speed = (spot - from) / time - MortarRules.GRAVITY * time / 2
		from = pivot + speed.Unit * MortarRules.BARREL
	end
	speed = (spot - from) / time - MortarRules.GRAVITY * time / 2
	return from, speed, time
end

function MortarRules.at(from: Vector3, speed: Vector3, t: number): Vector3
	return from + speed * t + MortarRules.GRAVITY * t * t / 2
end

return table.freeze(MortarRules)
