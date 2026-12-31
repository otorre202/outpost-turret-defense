--!strict
-- The sound of your own takedown, mixed like a film: KnifeRules.cues says what comes when. It has a way of its own through the mixer
-- (GameAudio's, in SoundService), past the rest of the game: that goes dull while the film runs, and all but silent when time slows down.
-- Then what still rings gets deeper with the picture, in a bigger room. Nothing here for the takedowns of others: Takedown.client plays those where they are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("KnifeRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local RECIPE: { [string]: string } = {
	arm = "KnifeSwing", fall = "KnifeFall", parry = "KnifeGrab", grab = "KnifeGrab", land = "KnifeGrab", slash = "KnifeSlash", stab = "KnifeStab", pull = "KnifeOut", kick = "KnifeKick",
	step = "KnifeKick", slam = "KnifeSlam", lay = "KnifeLay", foot = "KnifeFoot", twirl = "KnifeTwirl", time = "KnifeTime", suck = "KnifeSuck", sub = "KnifeSub", back = "KnifeBack",
}
local STAYS = { time = true, suck = true, back = true } -- time does not bend these: they are what bends it
local WORLD = { "SFX", "Character", "Environmental", "Music" }
local OPEN, FILM, SLOW = 20000, 1500, 240 -- Hz: how much of the rest you hear
local DEEPER = 0.45 -- how much lower a sound gets in slow motion

export type Film = { cues: { Rules.Cue }, done: number, take: typeof(Rules.TAKES.Ghost), handles: { { it: SoundRecipes.Handle, bends: boolean } }, base: { [AudioPlayer]: number } }

local function wire(from: Instance, to: Instance): Wire
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance, w.Parent = from, to, from
	return w
end

-- One filter in the way of everything else, wide open but for the film. Put in once, at the start: to change a filter while it plays is a loud pop (measured).
local dull: { AudioFilter } = {}
task.spawn(function()
	local mixer = SoundService:WaitForChild("GameAudioMixer")
	for _, bus in WORLD do
		local from, to = mixer:WaitForChild(bus), mixer:WaitForChild(bus .. "Highpass")
		for _, w in from:GetChildren() do
			if w:IsA("Wire") and w.TargetInstance == to then
				local filter = Instance.new("AudioFilter")
				filter.Name, filter.FilterType, filter.Frequency, filter.Parent = bus .. "Dull", Enum.AudioFilterType.Lowpass12dB, OPEN, mixer
				wire(filter, to)
				w.TargetInstance = filter
				table.insert(dull, filter)
			end
		end
	end
end)

local fader: AudioFader?, room: AudioReverb? = nil, nil
local function out(): AudioFader?
	local mixer = SoundService:FindFirstChild("GameAudioMixer")
	local master = mixer and mixer:FindFirstChild("Master")
	if not mixer or not master then
		return nil
	end
	if not fader then
		local f, r = Instance.new("AudioFader"), Instance.new("AudioReverb")
		f.Name, f.Volume, f.Parent, r.Name, r.DryLevel, r.WetLevel, r.DecayTime, r.Parent = "KnifeFilm", 0.8, mixer, "KnifeRoom", -80, -26, 1.6, mixer
		for _, way in { { f, master }, { f, r }, { r, master } } do
			wire(way[1], way[2])
		end
		fader, room = f, r
	end
	return fader
end

local TakedownSound = {}

function TakedownSound.start(kind: string): Film
	SoundRecipes.play("KnifeDraw", nil, nil, nil, out())
	return { cues = Rules.cues(Rules.TAKES[kind]), done = 0, take = Rules.TAKES[kind], handles = {}, base = {} }
end

-- t: seconds into the take.
function TakedownSound.step(film: Film, t: number)
	local slow = Rules.slow(film.take, t)
	local on = math.clamp(t / 0.3, 0, 1) * math.clamp((film.take.ends - t) / 0.4, 0, 1)
	for _, filter in dull do
		filter.Frequency = OPEN * (FILM / OPEN) ^ on * (SLOW / FILM) ^ (slow * on)
	end
	if room then
		room.WetLevel = -26 + 16 * slow
	end
	local cue = film.cues[film.done + 1]
	while cue and t >= cue.t do
		film.done += 1
		if t - cue.t < 0.25 then -- not all at once after a hitch
			table.insert(film.handles, { it = SoundRecipes.play(RECIPE[cue.kind], nil, nil, nil, out()), bends = not STAYS[cue.kind] })
		end
		cue = film.cues[film.done + 1]
	end
	for _, h in film.handles do
		for _, p in if h.bends then h.it.players else {} do
			local own = film.base[p] or p.PlaybackSpeed
			film.base[p] = own
			p.PlaybackSpeed = own * (1 - DEEPER * slow)
		end
	end
end

-- Over, or cut short.
function TakedownSound.stop(film: Film)
	for _, filter in dull do
		filter.Frequency = OPEN
	end
	for _, h in film.handles do
		SoundRecipes.fade(h.it, 0.5)
	end
end

return TakedownSound
