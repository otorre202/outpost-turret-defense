--!strict
-- Which music plays when: one album, six moods, so the changes sound like one score. Everything is from "Big Screen: Drones and
-- Soundscapes" (KPM, courtesy of APM Music), free to use in Roblox experiences. OutpostSound plays it.
local MusicRules = {}

MusicRules.TENSE, MusicRules.FIGHT = 2, 4 -- threat levels
MusicRules.FADE = 4 -- seconds from one piece to the next

export type Mood = "ship" | "quiet" | "tense" | "fight" | "pickup" | "home" | "hall"
-- volume: from each piece's measured loudness (2026-12-23), so quiet and tense sit under the guns and fight and pickup come forward.
-- from: seconds skipped at the start
MusicRules.TRACKS = {
	ship = { id = 9040206654, volume = 0.5, from = 0 }, -- Majestic Power (a): dark to light, warm brass, a slow synth pulse
	hall = { id = 9040208538, volume = 0.8, from = 0 }, -- Majestic Power (d): the same piece, slow and bare
	quiet = { id = 9040206659, volume = 0.26, from = 0 }, -- Spatial Abyss (a): deep drone, sparse booms
	tense = { id = 9040210467, volume = 1, from = 0 }, -- Growing Tension (b): the drone starts to tick
	fight = { id = 9040208172, volume = 0.24, from = 0 }, -- Pulsing Pursuit (a): driving, distorted, edgy drums
	pickup = { id = 9040207713, volume = 0.3, from = 90 }, -- Growing Tension (a): strings and drums climb to a finish; the last 50 s, about as long as an extraction
	home = { id = 9040206654, volume = 0.5, from = 0 }, -- the ship's own piece, up front: you are going back to it
} :: { [Mood]: { id: number, volume: number, from: number } }

function MusicRules.mood(aboard: boolean, dropping: boolean, phase: string, threat: number, riding: boolean?, hall: boolean?): Mood?
	if riding then
		return "home"
	elseif dropping then
		return nil -- the drop film brings its own sound
	elseif aboard then
		return if hall then "hall" else "ship"
	elseif phase == "Extracting" then
		return "pickup"
	end
	return if threat >= MusicRules.FIGHT then "fight" elseif threat >= MusicRules.TENSE then "tense" else "quiet"
end

return MusicRules
