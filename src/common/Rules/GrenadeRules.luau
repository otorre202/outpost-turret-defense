--!strict
-- Grenades (owner, 2026-12-24): plasma that bursts where it lands, and an EMP that freezes the enemies near it. Everybody carries both.
-- The line you see before you throw is the way it really goes: your screen and the server walk the same path. Pure.
local GrenadeRules = {}

GrenadeRules.SPEED = 68 -- studs a second out of the hand
GrenadeRules.LIFT = 10 -- degrees above where you look
GrenadeRules.STEEP = 80 -- degrees: never quite straight up
GrenadeRules.GRAVITY = Vector3.new(0, -62, 0)
GrenadeRules.STEP, GrenadeRules.LONGEST = 1 / 30, 4 -- seconds: one piece of the path, and all of it
GrenadeRules.HAND = Vector3.new(-0.7, -0.55, -1.8) -- from your eyes: the left hand
GrenadeRules.SLACK = 7 -- studs between where your screen threw it and your head on the server
GrenadeRules.THROW = 0.55 -- seconds from one throw to the next, and how long the arm takes

GrenadeRules.KEYS = table.freeze({ Plasma = Enum.KeyCode.G, Emp = Enum.KeyCode.F }) -- held; on a controller PadRules.PLASMA and PadRules.EMP

-- word: on the HUD. carry: how many. every: seconds until the next one is back.
-- stats: what the Armory makes better (TurretRules.SHOP sells them). Strength: seconds a trooper stands frozen.
GrenadeRules.KINDS = table.freeze({
	Plasma = table.freeze({
		word = "PLASMA", carry = 2, every = 22, tank = 1.1, -- times its damage, on a tank
		stats = table.freeze({ Damage = table.freeze({ base = 110, step = 18 }), Radius = table.freeze({ base = 14, step = 1.5 }) }),
	}),
	Emp = table.freeze({
		word = "EMP", carry = 2, every = 28, elite = 0.6, tank = 0.7, -- the share of it that works on the big red ones, and on a tank
		stats = table.freeze({ Strength = table.freeze({ base = 3.5, step = 0.5 }), Radius = table.freeze({ base = 15, step = 1.5 }) }),
	}),
}) :: { [string]: any }

function GrenadeRules.attribute(kind: string): string -- the player attribute with how many are left; nil: not now
	return "Grenade" .. kind
end

-- eye: where you look from, and at.
function GrenadeRules.launch(eye: CFrame): (Vector3, Vector3)
	local look = eye.LookVector
	local up = math.min(math.asin(math.clamp(look.Y, -1, 1)) + math.rad(GrenadeRules.LIFT), math.rad(GrenadeRules.STEEP))
	local flat = Vector3.new(look.X, 0, look.Z)
	local way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(eye.UpVector.X, 0, eye.UpVector.Z).Unit
	return eye:PointToWorldSpace(GrenadeRules.HAND), (way * math.cos(up) + Vector3.new(0, math.sin(up), 0)) * GrenadeRules.SPEED
end

function GrenadeRules.at(from: Vector3, speed: Vector3, t: number): Vector3
	return from + speed * t + GrenadeRules.GRAVITY * t * t / 2
end

-- Where it lands, what way that faces, and when. cast(a, way): the first thing in between, as a position and its normal.
function GrenadeRules.path(from: Vector3, speed: Vector3, cast: (Vector3, Vector3) -> (Vector3?, Vector3?)): (Vector3, Vector3, number)
	local at, t = from, 0
	while t < GrenadeRules.LONGEST do
		local on = GrenadeRules.at(from, speed, t + GrenadeRules.STEP)
		local hit, normal = cast(at, on - at)
		if hit then
			return hit, normal or Vector3.yAxis, t + GrenadeRules.STEP * math.clamp((hit - at).Magnitude / math.max(1e-6, (on - at).Magnitude), 0, 1)
		end
		at, t = on, t + GrenadeRules.STEP
	end
	return at, Vector3.yAxis, t
end

-- The whole way as one curve (a Beam's): how long its two ends pull, in studs, along the way it leaves and the way it lands.
function GrenadeRules.bend(speed: Vector3, time: number): (number, Vector3, number)
	local last = speed + GrenadeRules.GRAVITY * time
	return speed.Magnitude * time / 3, last, last.Magnitude * time / 3
end

function GrenadeRules.stat(kind: string, stat: string, level: number): number
	local info = GrenadeRules.KINDS[kind].stats[stat]
	return info.base + info.step * level
end

return table.freeze(GrenadeRules)
