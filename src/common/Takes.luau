--!strict
-- Several recordings of one sound, so a sound that is heard often is never the same twice running: another take each time, a little higher
-- or lower, a little louder or softer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Takes = {}

-- from, length: the part of the clip to play, in its own seconds. loud: its loudest tenth of a second (RMS, AudioPlayer:GetWaveformAsync),
-- so that every take comes out as loud as the first: a volume always means the first one's.
export type Take = { id: number, from: number?, length: number?, loud: number }
export type Set = { takes: { Take }, clips: { Sound }, last: number, played: number }

-- Which take comes after `last` (0: none yet). roll: 0 up to 1.
function Takes.after(last: number, count: number, roll: number): number
	if last == 0 or count == 1 then
		return 1 + math.floor(roll * count)
	end
	local i = 1 + math.floor(roll * (count - 1))
	return if i >= last then i + 1 else i
end

function Takes.around(x: number, spread: number): number
	return x * (1 + (math.random() * 2 - 1) * spread)
end

function Takes.new(takes: { Take }): Set
	local clips = {}
	for i, take in takes do
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. take.id
		s:SetAttribute("StartMs", (take.from or 0) * 1000) -- GameAudio starts playback here
		clips[i] = s
	end
	return { takes = takes, clips = clips, last = 0, played = 0 }
end

-- Keeps clips in memory on this client: one silent player each. Without it a clip is dropped when nothing plays it, and the next start is
-- up to 0.25 s late (measured 2026-12-26), PreloadAsync or not.
local held: { [string]: AudioPlayer } = {}
function Takes.hold(clips: { Sound })
	for _, clip in clips do
		if not held[clip.SoundId] then
			local p = Instance.new("AudioPlayer")
			p.Name, p.Asset, p.Parent = "Held", clip.SoundId, SoundService
			held[clip.SoundId] = p
		end
	end
end

-- The next take, its clip for GameAudio, and what to multiply the volume by.
function Takes.pick(set: Set): (Take, Sound, number)
	local i = Takes.after(set.last, #set.takes, math.random())
	set.last = i
	return set.takes[i], set.clips[i], set.takes[1].loud / set.takes[i].loud
end

-- every: seconds between two of the set at least. spread: of the pitch.
function Takes.play(set: Set, o: { at: (Instance | Vector3)?, bus: string?, volume: number, pitch: number?, spread: number?, every: number? }): AudioPlayer?
	local now = os.clock()
	if now - set.played < (o.every or 0) then
		return nil
	end
	set.played = now
	local _, clip, gain = Takes.pick(set)
	local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio")) :: any
	return GameAudio.play(clip, { at = o.at, bus = o.bus, volume = Takes.around(o.volume * gain, 0.1), pitch = Takes.around(o.pitch or 1, o.spread or 0.04), cooldown = 0 })
end

return Takes
