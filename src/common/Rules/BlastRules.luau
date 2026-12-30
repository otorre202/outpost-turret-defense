--!strict
-- How a blast behaves in time (spec: VFX overhaul). Seconds since it went off; R is its radius in studs.
local BlastRules = {}

BlastRules.START = 0.35 -- share of its full size on the very first frame
BlastRules.RUSH = 0.083 -- seconds: nearly all its growth is over after two of these
BlastRules.SMOKE = 20 / 60 -- the soot comes out of the fire
BlastRules.SCORCHES = 8 -- marks on the ground at once; the oldest goes first

BlastRules.CLOSE = 4 -- radii: nearer than this its smoke gets thinner, or you can't see who is shooting at you
BlastRules.VEIL = 0.92 -- how much thinner, right on top of you

-- 1 up to a radius and a half away, 0 from CLOSE radii on.
function BlastRules.veil(away: number, radius: number): number
	return math.clamp((BlastRules.CLOSE - away / radius) / (BlastRules.CLOSE - 1.5), 0, 1)
end

-- Share of its full size.
function BlastRules.size(t: number): number
	return BlastRules.START + (1 - BlastRules.START) * (1 - math.exp(-math.max(t, 0) / BlastRules.RUSH))
end

-- Its light: held while the fire burns, then gone.
local LIGHT = { -- frame at 60 a second, share of the peak, colour of the heat
	{ 0, 1, Color3.fromRGB(255, 254, 250) },
	{ 4, 1, Color3.fromRGB(255, 214, 170) },
	{ 10, 0.55, Color3.fromRGB(255, 180, 107) },
	{ 27, 0.4, Color3.fromRGB(255, 157, 63) },
	{ 55, 0, Color3.fromRGB(255, 136, 13) },
}
function BlastRules.light(t: number): (number, Color3)
	local f = math.max(t, 0) * 60
	for i = 2, #LIGHT do
		local a, b = LIGHT[i - 1], LIGHT[i]
		if f < b[1] then
			local u = (f - a[1]) / (b[1] - a[1])
			local flicker = if f > 10 then 1 + 0.15 * math.sin(t * 14 * 2 * math.pi) * (1 - u * (if i == #LIGHT then 1 else 0)) else 1
			return (a[2] + (b[2] - a[2]) * u) * flicker, a[3]:Lerp(b[3], u)
		end
	end
	return 0, LIGHT[#LIGHT][3]
end

-- Speed upwards that keeps a fireball's foot on the ground while it grows: a Roblox particle with DRAG slows down at the rate it stops growing.
BlastRules.DRAG = 1 / (BlastRules.RUSH * math.log(2))
function BlastRules.lift(width: number): number
	return (1 - BlastRules.START) * width / 2 / BlastRules.RUSH
end

-- Four shapes of blast (owner, 2026-12-29), and how much of each layer they have. fire: its width; dirt, dust: out of the ground and along it.
export type Kind = { fire: number, soot: number, dirt: number, dust: number, streaks: number, sparks: number }
BlastRules.KINDS = {
	Fire = { fire = 1, soot = 1, dirt = 1, dust = 1, streaks = 1, sparks = 1 }, -- a rocket, a grenade: a ball of fire
	Ground = { fire = 0.4, soot = 0.3, dirt = 2.2, dust = 1.5, streaks = 0.4, sparks = 0.6 }, -- a shell, a bomb: a fan of earth, little fire
	Fuel = { fire = 0.85, soot = 1.7, dirt = 0.5, dust = 0.8, streaks = 1, sparks = 1.3 }, -- a machine goes up: two fireballs, burning drops
	Air = { fire = 0.55, soot = 0.6, dirt = 0, dust = 0, streaks = 2.2, sparks = 1.7 }, -- off the ground: fingers of smoke to all sides
} :: { [string]: Kind }
BlastRules.SECOND = 0.18 -- seconds until the fuel's other fireball

function BlastRules.kind(asked: any, onGround: boolean): string
	return if not onGround then "Air" elseif type(asked) == "string" and BlastRules.KINDS[asked] then asked else "Fire"
end

return BlastRules
