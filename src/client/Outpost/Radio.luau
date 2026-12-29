--!strict
-- The voices on the radio: speaks a line from RadioLines through a small, dirty speaker. The words are on screen anyway (OutpostUI, Comms):
-- a line that isn't made yet, or that Roblox won't make, is just not heard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local RadioLines = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("RadioLines"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local ON = false -- the voices are off for now (owner, 2026-12-26): the words still come up on screen
local EVERY = 10 -- seconds between two we ask for: Roblox makes 1 + 6 per player a minute
local STALE = 5 -- seconds a line may wait for its turn: after that it is old news
local KEYUP = 0.16 -- seconds from the click of the key to the first word

local Radio = {}

local rig = Instance.new("Folder")
rig.Name, rig.Parent = "Radio", SoundService
local function node(class: string, props: { [string]: any }): Instance
	local n = Instance.new(class)
	for k, v in props do
		(n :: any)[k] = v
	end
	n.Parent = rig
	return n
end
local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance, w.Parent = from, to, from
end
-- a speaker the size of a coin: nothing low, nothing high, driven too hard
local low = node("AudioFilter", { FilterType = Enum.AudioFilterType.Highpass24dB, Frequency = 420 })
local high = node("AudioFilter", { FilterType = Enum.AudioFilterType.Lowpass24dB, Frequency = 3300 })
local drive = node("AudioDistortion", { Level = 0.42 })
local out = node("AudioFader", { Volume = 0.9 })
wire(low, high)
wire(high, drive)
wire(drive, out)
task.spawn(function()
	wire(out, SoundService:WaitForChild("GameAudioMixer"):WaitForChild("UI")) -- with the menus' sounds: the music ducks under it
end)

local ready: { [string]: AudioTextToSpeech } = {}
local function make(line: RadioLines.Line): boolean
	local who = RadioLines.WHO[line.who]
	local voice = Instance.new("AudioTextToSpeech")
	voice.Name, voice.Text, voice.VoiceId, voice.Speed, voice.Pitch, voice.Volume = line.name, line.text, who.voice, who.speed, who.pitch, 1.6
	voice.Parent = rig
	local ok, status = pcall(voice.LoadAsync, voice)
	if not ok or status ~= Enum.AssetFetchStatus.Success then
		voice:Destroy()
		return false
	end
	wire(voice, low)
	ready[line.name] = voice
	return true
end
task.spawn(function()
	for round = 1, if ON then 3 else 0 do -- what fails is asked for again after the rest
		for _, line in RadioLines.LINES do
			if not ready[line.name] then
				make(line)
				task.wait(EVERY * round)
			end
		end
	end
end)

type Call = { names: { string }, at: number, urgent: boolean }
local waiting: Call? = nil
local now: Call? = nil
local talking: AudioTextToSpeech? = nil
local turn = 0

local function speak(call: Call)
	turn += 1
	local mine = turn
	now = call
	if talking then
		talking:Pause()
	end
	local said = false
	for _, name in call.names do
		local voice = ready[name]
		if not voice then
			continue
		end
		talking = voice
		if not said then
			said = true
			task.wait(KEYUP)
			if turn ~= mine then
				return
			end
		end
		voice.TimePosition = 0
		voice:Play()
		local ends = os.clock() + voice.TimeLength + 0.1 -- not Ended: a Pause never fires it
		while os.clock() < ends do
			task.wait()
			if turn ~= mine then
				return
			end
		end
	end
	talking, now = nil, nil
	if said then
		UiSound.play("RadioOut")
	end
	local after = waiting
	waiting = nil
	if after and os.clock() - after.at < STALE then
		speak(after)
	end
end

-- line, then (say) the lane's name. Only the newest waits its turn.
function Radio.say(...: string?)
	local names, urgent = {}, false
	for _, name in { ... } :: { any } do
		local line = RadioLines.get(name)
		if line then
			table.insert(names, line.name)
			urgent = urgent or line.urgent == true
		end
	end
	if not ON or not names[1] then
		return
	end
	local call: Call = { names = names, at = os.clock(), urgent = urgent }
	if now and (now.urgent or not urgent) then
		if urgent or not (waiting and waiting.urgent) then
			waiting = call
		end
	else
		waiting = nil
		task.spawn(speak, call)
	end
end

function Radio.talking(): boolean
	return now ~= nil
end

return Radio
