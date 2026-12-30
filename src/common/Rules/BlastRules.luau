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

-- Visual diameter only. The authoritative splash radius is unchanged.
function BlastRules.coreScale(hot: boolean, veil: number): number
	return (if hot then 1.92 else 1.22) * (1 - 0.22 * veil)
end

-- A plasma discharge loses its light before the vapour clears.
function BlastRules.pulse(t: number): number
	return math.clamp(1 - t / 0.36, 0, 1) ^ 3
end

return BlastRules
