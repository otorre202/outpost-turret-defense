--!strict
-- Cinematic grade for the capsule drop: per-shot light and colour, and the white-flash cut
-- from the space/entry shots to the live landing. Pure data and maths; Drop.client applies it.
-- Spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md, "Lighting and colour".

export type Grade = {
	clock: "night" | "map", -- "night": ClockTime 0 (black sky, stars); "map": the map's twilight
	exposure: number, -- added to the map's ExposureCompensation
	brightness: number, -- ColorCorrection
	contrast: number,
	saturation: number,
	tint: Color3,
	atmosphere: number, -- 0..1 of the map's Atmosphere density and haze
}

local CinematicGrade = {}

-- White flash, in story seconds around the cut: ease-in rise (heat building), a short hold
-- of full white so the cut happens unseen, then a fast ease-out decay into the live shot.
CinematicGrade.FLASH = { rise = 0.35, hold = 0.06, decay = 0.30 }

local COLD = Color3.fromRGB(232, 238, 255)
local HOT = Color3.fromRGB(255, 214, 170)
local WARM = Color3.fromRGB(255, 236, 218)

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

-- Overlay opacity (0 = clear, 1 = white) at story time `s` for a cut at `cut`.
function CinematicGrade.flash(s: number, cut: number): number
	local F = CinematicGrade.FLASH
	if s < cut then
		local u = clamp01((s - (cut - F.rise)) / F.rise)
		return u * u * u
	elseif s < cut + F.hold then
		return 1
	end
	local u = clamp01((s - cut - F.hold) / F.decay)
	return (1 - u) * (1 - u)
end

-- Grade for shot `id`; `u` (0..1) is progress through the shot, used by the entry's heat ramp.
function CinematicGrade.shot(id: string, u: number): Grade
	if id == "establish" or id == "space" then
		return { clock = "night", exposure = 0, brightness = 0, contrast = 0.35, saturation = 0.05, tint = COLD, atmosphere = 0 }
	elseif id == "entry" then
		local k = clamp01(u)
		local heat = k * k * k -- builds late, peaks at the cut
		return {
			clock = "map",
			exposure = lerp(-0.3, 1.0, heat),
			brightness = lerp(0, 0.35, heat),
			contrast = 0.35,
			saturation = lerp(0.05, 0.2, k),
			tint = COLD:Lerp(HOT, k),
			atmosphere = k,
		}
	end
	-- live shots (hero wide, slam, hatch, boots, hero): the map's twilight, warm grade
	return { clock = "map", exposure = 0, brightness = 0.02, contrast = 0.2, saturation = 0.12, tint = WARM, atmosphere = 1 }
end

return CinematicGrade
