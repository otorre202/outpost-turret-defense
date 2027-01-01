--!strict
-- What a shot sounds like. Ours are recordings of real guns; the enemy's are energy weapons, so you can hear who is shooting.
-- All from Pro Sound Effects in the Roblox Creator Store, several takes of each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))
local RobotSounds = require(ReplicatedStorage.Shared:WaitForChild("RobotSounds"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

-- volume: to the one who fires it; OTHERS of it for everybody else. Set so a burst peaks at about half of what the mixer lets through
-- (measured 2026-12-30): louder, and the limiter pushes explosions, hits and warnings down to the level of your own rifle.
type Voice = { set: Takes.Set, volume: number }
local OTHERS = 0.68
local EVERY = 0.05 -- seconds between two shots of a kind from others

local VOICES: { [string]: Voice } = {
	Rifle = { volume = 0.58, set = Takes.new({ -- Gun Single Shots: AK-47
		{ id = 9114726695, loud = 0.351 }, { id = 9114726684, loud = 0.344 }, { id = 9114726893, loud = 0.349 }, { id = 9114727096, loud = 0.336 },
		{ id = 9114727268, loud = 0.35 }, { id = 9114727327, loud = 0.343 }, { id = 9114727430, loud = 0.34 }, { id = 9114727561, loud = 0.311 },
		{ id = 9114727563, loud = 0.311 }, { id = 9114727608, loud = 0.309 }, { id = 9114727660, loud = 0.315 }, { id = 9114727718, loud = 0.302 },
	}) },
	Heavy = { volume = 1.25, set = Takes.new({ -- Rifle Single Shots: Barrett M82, .50
		{ id = 9118173739, loud = 0.167 }, { id = 9118173988, loud = 0.141 }, { id = 9118173992, loud = 0.148 },
		{ id = 9118173999, loud = 0.169 }, { id = 9118174272, loud = 0.149 }, { id = 9118174539, loud = 0.194 },
	}) },
	Pistol = { volume = 0.66, set = Takes.new({ -- Gun Single Shots: Mini Uzi
		{ id = 9114728959, loud = 0.293, from = 0.02 }, { id = 9114729026, loud = 0.292, from = 0.05 }, { id = 9114729252, loud = 0.295, from = 0.03 },
		{ id = 9114729298, loud = 0.301, from = 0.02 }, { id = 9114729397, loud = 0.316, from = 0.02 },
	}) },
	Launcher = { volume = 0.75, set = Takes.new({ -- Whoosh Explosion 1, Mortar Explosion 3 and 4
		{ id = 9120705982, loud = 0.349, from = 0.03 }, { id = 9116973611, loud = 0.226, from = 0.03 }, { id = 9116973593, loud = 0.199 },
	}) },
	Enemy = { volume = 2.5, set = Takes.new({ -- Sci-Fi Weapon 7, 2, 16, 22 and 10: short laser blasts with a crack
		{ id = 9118782788, loud = 0.069, from = 0.19 }, { id = 9118782493, loud = 0.037, from = 0.18 }, { id = 9118783527, loud = 0.067, from = 0.2 },
		{ id = 9118784238, loud = 0.046, from = 0.13 }, { id = 9118801637, loud = 0.058, from = 0.18 },
	}) },
}
for _, voice in VOICES do
	Takes.hold(voice.set.clips)
end
for _, set in RobotSounds do
	Takes.hold(set.clips)
end

local GunSound = {}

-- Your own shot: flat, in your hands.
function GunSound.mine(gun: Arsenal.Gun)
	local voice = VOICES[gun.shot]
	Takes.play(voice.set, { volume = voice.volume, pitch = gun.voice, spread = 0.025 })
	SoundRecipes.play("Shot" .. gun.shot)
end

-- heavy: the guns of a ship.
-- Somebody else's, at their gun. gun = nil: a turret or a Guardian, a rifle pitched down to a heavy one.
function GunSound.theirs(gun: Arsenal.Gun?, enemy: boolean, at: Instance?, heavy: boolean?)
	local voice = if enemy then VOICES.Enemy else VOICES[if gun then gun.shot else "Rifle"]
	Takes.play(voice.set, { at = at, volume = if enemy then voice.volume * (if heavy then 3 else 1) else voice.volume * OTHERS, pitch = if gun then gun.voice elseif heavy then 0.62 elseif enemy then 0.9 else 0.78, every = EVERY })
end

return GunSound
