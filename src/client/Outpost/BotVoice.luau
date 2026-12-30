--!strict
-- What the enemy says (owner, 2026-12-28: a deep robotic voice). The words are Roblox's own text to speech, so nothing is uploaded: pitched
-- down, made hollow and driven too hard, over the growl they always had. Roblox makes 1 + 6 per player of them a minute, so each
-- line is made once, a few seconds apart, and kept; until it is there you hear the growl alone. One speaks at a time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio")) :: any

local BotVoice = {}
local EVERY = 10 -- seconds between two we ask for
local FAR = 130 -- studs: further off nobody speaks
type Kind = { lines: { string }, rest: number, chance: number } -- rest: seconds until this kind is heard again
local KINDS: { [string]: Kind } = {
	Aim = { lines = { "Target acquired.", "Terminate." }, rest = 6, chance = 0.5 },
	Dive = { lines = { "You are obsolete." }, rest = 4, chance = 1 },
	Hurt = { lines = { "Damage detected." }, rest = 9, chance = 0.6 },
	Lands = { lines = { "Deploying." }, rest = 8, chance = 1 },
	Talk = { lines = { "Advance.", "Hostile in range.", "Scanning." }, rest = 0, chance = 1 },
}

local rig = Instance.new("Folder")
rig.Name, rig.Parent = "BotVoice", SoundService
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
local down = node("AudioPitchShifter", { Pitch = 0.68 })
local hollow = node("AudioChorus", { Depth = 0.35, Mix = 0.5, Rate = 7 })
local drive = node("AudioDistortion", { Level = 0.38 })
local body = node("AudioEqualizer", { LowGain = 9, MidGain = 0, HighGain = -5, MidRange = NumberRange.new(280, 3200) })
local out = node("AudioFader", { Volume = 1.5 })
for i, n in { down, hollow, drive, body } do
	wire(n, ({ hollow, drive, body, out })[i])
end
local mouth = Instance.new("Attachment")
mouth.Name, mouth.Parent = "BotMouth", Workspace.Terrain
local emitter = Instance.new("AudioEmitter")
emitter.AudioInteractionGroup, emitter.Parent = "GameAudio:SFX", mouth -- heard by GameAudio's listener
emitter:SetDistanceAttenuation({ [0] = 1, [18] = 0.85, [60] = 0.35, [FAR] = 0 })
wire(out, emitter)

local ready: { [string]: AudioTextToSpeech } = {}
task.spawn(function()
	local order = {}
	for i = 1, 3 do
		for _, name in { "Aim", "Dive", "Talk", "Lands", "Hurt" } do
			table.insert(order, KINDS[name].lines[i])
		end
	end
	for round = 1, 3 do -- what fails is asked for again after the rest
		for _, line in order do
			if line and not ready[line] then
				local voice = Instance.new("AudioTextToSpeech")
				voice.Text, voice.VoiceId, voice.Speed, voice.Pitch, voice.Volume, voice.Parent = line, "3", 0.92, -8, 1.6, rig
				local ok, status = pcall(voice.LoadAsync, voice)
				if ok and status == Enum.AssetFetchStatus.Success then
					wire(voice, down)
					ready[line] = voice
				else
					voice:Destroy()
				end
				task.wait(EVERY * round)
			end
		end
	end
end)

local free, talking = 0, 0
local heard: { [string]: number } = {}
function BotVoice.say(who: BasePart, kind: string)
	local k, camera, now = KINDS[kind], Workspace.CurrentCamera, os.clock()
	if now < free or now < (heard[kind] or 0) or not camera or (who.Position - camera.CFrame.Position).Magnitude > FAR or math.random() > k.chance then
		return
	end
	heard[kind] = now + k.rest
	SoundRecipes.play("TrooperTalks", who)
	local made = {}
	for _, line in k.lines do
		if ready[line] then
			table.insert(made, ready[line])
		end
	end
	local voice = made[1] and made[math.random(#made)]
	free = now + (if voice then voice.TimeLength / voice.PlaybackSpeed + 0.6 else 1.2)
	if not voice then
		return
	end
	talking += 1
	local mine = talking
	voice.TimePosition = 0
	voice:Play()
	task.spawn(function()
		while os.clock() < free and mine == talking and who:IsDescendantOf(Workspace) do
			mouth.WorldPosition = who.Position + Vector3.new(0, 2, 0)
			task.wait()
		end
	end)
end

return BotVoice
