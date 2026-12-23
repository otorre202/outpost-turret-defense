--!strict
-- Curves for cutscenes. The rule the pod film follows: whatever is on screen is a function of story time. Nothing is
-- switched on or off, it rises and falls along a curve, so a cut, a hitch, slow motion or a skip can never leave a hard
-- edge. Pure maths: the same second always gives the same picture.
local Cine = {}

-- 0 before a, 1 after b, eased between.
function Cine.smooth(a: number, b: number, s: number): number
	local u = math.clamp((s - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- An envelope: { story second, level } pairs, eased between and held outside.
export type Keys = { { number } }
function Cine.ramp(keys: Keys, s: number): number
	if s <= keys[1][1] then
		return keys[1][2]
	end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if s < b[1] then
			return a[2] + (b[2] - a[2]) * Cine.smooth(a[1], b[1], s)
		end
	end
	return keys[#keys][2]
end

local function slope(v0: number, v1: number, v2: number, h0: number, h1: number): number
	local d0, d1 = (v1 - v0) / h0, (v2 - v1) / h1
	if d0 * d1 <= 0 then
		return 0 -- a turning point: rest here, never overshoot it
	end
	local w0, w1 = 2 * h1 + h0, h1 + 2 * h0
	return (w0 + w1) / (w0 / d0 + w1 / d1)
end

-- A path through { second, Vector3 } keys that keeps its speed through each key instead of stopping at every one.
-- (Easing each segment on its own is what makes keyed motion read as a row of poses.)
export type Track = (s: number) -> Vector3
function Cine.track(keys: { { any } }): Track
	local n = #keys
	local m = table.create(n, Vector3.zero)
	for i = 2, n - 1 do
		local a, b, c = keys[i - 1], keys[i], keys[i + 1]
		local h0, h1 = b[1] - a[1], c[1] - b[1]
		m[i] = Vector3.new(slope(a[2].X, b[2].X, c[2].X, h0, h1), slope(a[2].Y, b[2].Y, c[2].Y, h0, h1), slope(a[2].Z, b[2].Z, c[2].Z, h0, h1))
	end
	return function(s)
		if s <= keys[1][1] then
			return keys[1][2]
		end
		for i = 1, n - 1 do
			local a, b = keys[i], keys[i + 1]
			if s < b[1] then
				local h = b[1] - a[1]
				local u = (s - a[1]) / h
				local v = 1 - u
				return a[2] * ((1 + 2 * u) * v * v) + m[i] * (h * u * v * v) + b[2] * (u * u * (3 - 2 * u)) - m[i + 1] * (h * u * u * v)
			end
		end
		return keys[n][2]
	end
end

-- What a hit leaves behind: starts at 0, swings past, dies out. `age` is seconds since the hit.
function Cine.ring(age: number, hz: number, damping: number): number
	return if age <= 0 then 0 else math.sin(2 * math.pi * hz * age) * math.exp(-damping * age)
end

return table.freeze(Cine)
