--!strict
-- Friendly plasma combines a short physical impact with a separate energy discharge. Enemy voices stay distinct.
-- All from Pro Sound Effects in the Roblox Creator Store, several takes of each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))
local RobotSounds = require(ReplicatedStorage.Shared:WaitForChild("RobotSounds"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))

-- volume: as loud as the old shot was to the one who fires it; OTHERS of it, as the old bolt was, for everybody else.
type Voice = { set: Takes.Set, volume: number }
local OTHERS = 0.4
local EVERY = 0.05 -- seconds between two shots of a kind from others

local VOICES: { [string]: Voice } = {
	Rifle = { volume = 1, set = Takes.new({ -- Gun Single Shots: AK-47
		{ id = 9114726695, loud = 0.351 }, { id = 9114726684, loud = 0.344 }, { id = 9114726893, loud = 0.349 }, { id = 9114727096, loud = 0.336 },
		{ id = 9114727268, loud = 0.35 }, { id = 9114727327, loud = 0.343 }, { id = 9114727430, loud = 0.34 }, { id = 9114727561, loud = 0.311 },
		{ id = 9114727563, loud = 0.311 }, { id = 9114727608, loud = 0.309 }, { id = 9114727660, loud = 0.315 }, { id = 9114727718, loud = 0.302 },
	}) },
	Heavy = { volume = 2, set = Takes.new({ -- Rifle Single Shots: Barrett M82, .50
		{ id = 9118173739, loud = 0.167 }, { id = 9118173988, loud = 0.141 }, { id = 9118173992, loud = 0.148 },
		{ id = 9118173999, loud = 0.169 }, { id = 9118174272, loud = 0.149 }, { id = 9118174539, loud = 0.194 },
	}) },
	Pistol = { volume = 1.1, set = Takes.new({ -- Gun Single Shots: Mini Uzi
		{ id = 9114728959, loud = 0.293, from = 0.02 }, { id = 9114729026, loud = 0.292, from = 0.05 }, { id = 9114729252, loud = 0.295, from = 0.03 },
		{ id = 9114729298, loud = 0.301, from = 0.02 }, { id = 9114729397, loud = 0.316, from = 0.02 },
	}) },
	Launcher = { volume = 1, set = Takes.new({ -- Whoosh Explosion 1, Mortar Explosion 3 and 4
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

-- Offsets skip silence. Durations below are wall seconds and include the release.
type Plasma = { body: string, level: number, gain: number, impact: number, pitch: number, tail: number, energy: Takes.Set }
local PLASMA: { [string]: Plasma } = {
	Pistol = { body = "Pistol", level = 0.087, gain = 0.55, impact = 0.13, pitch = 1.32, tail = 0.30, energy = Takes.new({
		{ id = 9118792593, from = 0.215, loud = 0.110 }, { id = 9118792735, from = 0.214, loud = 0.110 },
	}) },
	Rifle = { body = "Rifle", level = 0.098, gain = 0.56, impact = 0.13, pitch = 1.14, tail = 0.25, energy = Takes.new({
		{ id = 9118796819, from = 0.375, loud = 0.099 }, { id = 9118797349, from = 0.214, loud = 0.128 },
	}) },
	Drum = { body = "Rifle", level = 0.102, gain = 0.62, impact = 0.14, pitch = 0.81, tail = 0.21, energy = Takes.new({
		{ id = 9118800295, from = 0.23, loud = 0.096 }, { id = 9118799386, from = 0.25, loud = 0.088 },
	}) },
	Heavy = { body = "Heavy", level = 0.119, gain = 0.72, impact = 0.32, pitch = 0.76, tail = 0.61, energy = Takes.new({
		{ id = 9118791326, from = 0.30, loud = 0.126 }, { id = 9118790946, from = 0.35, loud = 0.116 },
	}) },
	Launcher = { body = "Launcher", level = 0.14, gain = 0.79, impact = 0.57, pitch = 0.78, tail = 1.09, energy = Takes.new({
		{ id = 9118794381, from = 0.23, loud = 0.156 }, { id = 9118789193, from = 0.85, loud = 0.129 },
	}) },
}
for _, profile in PLASMA do
	Takes.hold(profile.energy.clips)
end

local function release(player: AudioPlayer?, duration: number)
	if not player then return end
	local fade = duration * 0.57
	task.delay(duration - fade, function()
		if player.Parent then
			TweenService:Create(player, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
			task.delay(fade + 0.01, player.Destroy, player)
		end
	end)
end

local lastRemote: { [string]: number } = {}
local function discharge(gun: Arsenal.Gun, at: Instance?, gain: number)
	local profile = PLASMA[gun.shot]
	local body = VOICES[profile.body]
	local drift = Takes.around(1, 0.023)
	release(Takes.play(body.set, { at = at, volume = gain * body.volume * profile.gain, pitch = gun.voice * drift, spread = 0 }), profile.impact)
	-- Match the first 100 ms across takes. Give the slower shots more low-end headroom.
	local energy = profile.energy
	release(Takes.play(energy, { at = at, volume = gain * profile.level / energy.takes[1].loud, pitch = profile.pitch * drift, spread = 0 }), profile.tail)
end

local GunSound = {}

-- Your own shot: flat, in your hands.
function GunSound.mine(gun: Arsenal.Gun)
	discharge(gun, nil, 1)
end

-- heavy: the guns of a ship.
-- Somebody else's, at their gun. gun = nil: a turret or a Guardian, a rifle pitched down to a heavy one.
function GunSound.theirs(gun: Arsenal.Gun?, enemy: boolean, at: Instance?, heavy: boolean?)
	if gun and not enemy then
		local now = os.clock()
		if now - (lastRemote[gun.shot] or -math.huge) < EVERY then return end
		lastRemote[gun.shot] = now
		discharge(gun, at, OTHERS)
		return
	end
	local voice = if enemy then VOICES.Enemy else VOICES.Rifle
	Takes.play(voice.set, { at = at, volume = if enemy then voice.volume * (if heavy then 3 else 1) else voice.volume * OTHERS, pitch = if gun then gun.voice elseif heavy then 0.62 elseif enemy then 0.9 else 0.78, every = EVERY })
end

return GunSound
