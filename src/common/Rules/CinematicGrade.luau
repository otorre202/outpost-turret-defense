--!strict
-- Cinematic grade for the capsule drop: per-shot light and colour, and the white-flash cut
-- from the space/entry shots to the live landing. Pure data and maths; Drop.client applies it.
-- Tuned for Lighting.LightingStyle = Realistic (2026-12-21), whose shadows are deeper than Soft's.
-- Spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md, "Lighting and colour".

export type Grade = {
	clock: "night" | "map", -- "night": ClockTime 0 (black sky, stars); "map": the map's twilight
	exposure: number, -- added to the map's ExposureCompensation
	brightness: number, -- ColorCorrection
	contrast: number,
	saturation: number,
	tint: Color3,
	atmosphere: number, -- 0..1 of the map's Atmosphere density and haze
	sun: Sun?, -- space shots: their own sun (used with the space sky); nil keeps the map's
	space: { [string]: any }?, -- space shots: Lighting properties for one hard white sun on black; nil keeps the map's
}
export type Sun = { clock: number, latitude: number }

local CinematicGrade = {}

-- White flash, in story seconds around the cut: ease-in rise (heat building), a short hold
-- of full white so the cut happens unseen, then a fast ease-out decay into the live shot.
CinematicGrade.FLASH = { rise = 0.22, hold = 0.06, decay = 0.30 }

-- Any sun above the world's horizon works: DropFilm turns the whole stage so this one sits on the planet's edge.
local SPACE_SUN: Sun = { clock = 16, latitude = 60 }

-- Almost no fill: the contrast is what makes the pod look big and the planet look like a mass. No colour shift
-- (the map's orange one painted the pod pink).
local SPACE = { Ambient = Color3.fromRGB(13, 16, 26), OutdoorAmbient = Color3.fromRGB(13, 16, 26), Brightness = 4.5, ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new() }

-- Inside the Long Watch the room's own lamps do the work: no sun, a dim fill. ShipLight uses it while you walk around.
CinematicGrade.INDOORS = table.freeze({
	Ambient = Color3.fromRGB(70, 75, 88), OutdoorAmbient = Color3.fromRGB(70, 75, 88), Brightness = 0, ColorShift_Top = Color3.new(), ColorShift_Bottom = Color3.new(),
	EnvironmentSpecularScale = 0.45, EnvironmentDiffuseScale = 0.3,
}) :: { [string]: any }
CinematicGrade.INDOOR_EXPOSURE = -0.55 -- added to the map's

local COLD = Color3.fromRGB(232, 238, 255)
local NEUTRAL = Color3.fromRGB(252, 250, 248)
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
	if id == "board" or id == "seal" or id == "lock" or id == "release" or id == "chase" or id == "mouth" then
		return { clock = "map", exposure = CinematicGrade.INDOOR_EXPOSURE, brightness = 0, contrast = 0.08, saturation = 0.08, tint = NEUTRAL, atmosphere = 0, space = CinematicGrade.INDOORS }
	elseif id == "exit" or id == "pass" then
		return { clock = "night", exposure = 0, brightness = 0, contrast = 0.035, saturation = 0.05, tint = COLD, atmosphere = 0, sun = SPACE_SUN, space = SPACE }
	elseif id == "entry" then
		-- user reference (2026-12-20): still in space, the planet's blue edge below; the heat lives in the
		-- glow and the trail, so no orange cast and no map haze before the white-flash cut
		local k = clamp01(u)
		local heat = k * k * k -- builds late, peaks at the cut
		return {
			clock = "night",
			exposure = lerp(-0.2, 0.4, heat),
			brightness = 0, -- exposure does the push: lifted brightness turns the black of space grey
			contrast = 0.135,
			saturation = lerp(0.1, 0.25, k),
			tint = COLD:Lerp(NEUTRAL, k),
			atmosphere = 0,
			sun = SPACE_SUN,
			space = SPACE,
		}
	elseif id == "hero" then
		-- a close-up beside the rim light: hold it back, or a light avatar clips to white
		return { clock = "map", exposure = -0.2, brightness = 0, contrast = 0.08, saturation = 0.1, tint = WARM, atmosphere = 1 }
	end
	-- live shots (hero wide, slam, hatch, boots, hero): the map's twilight, warm grade
	return { clock = "map", exposure = 0, brightness = 0.02, contrast = 0.1, saturation = 0.12, tint = WARM, atmosphere = 1 }
end

return CinematicGrade
