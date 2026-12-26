--!strict
-- Layered one-shot sounds, played through ReplicatedStorage.GameAudio (its mixer and buses).
-- A recipe is a list of layers; each layer is a Sound template built here, so the ids live in
-- code (Rojo), not in a Studio folder. GameAudio.play accepts a Sound instance as the template.
-- Licences: every id below is from Pro Sound Effects' Roblox library ("Courtesy of Pro Sound
-- Effects", free for Roblox experiences), checked 2026-12-19.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio", 10)) :: any

type Layer = { id: number, volume: number, pitch: number, delay: number?, loop: boolean? } -- loop: until the handle is faded

local RECIPES: { [string]: { Layer } } = {
	HatchSeal = {
		{ id = 9114776906, volume = 0.6, pitch = 0.95 }, -- the same clank, lighter: the door slams
		{ id = 9118883081, volume = 0.6, pitch = 1.2, delay = 0.12 }, -- the seal takes pressure
	},
	ChuteRide = {
		{ id = 9114344096, volume = 2.4, pitch = 0.6 }, -- Energy Presence 6, slowed: the tunnel's roar
		{ id = 9114428742, volume = 0.9, pitch = 1.15 }, -- a rush of air over it
	},
	ChuteExit = { { id = 9126233944, volume = 1.6, pitch = 1.1 } }, -- Whoosh Slam: out of the keel
	CapsuleRelease = { { id = 9114776906, volume = 0.9, pitch = 0.6 } }, -- Hard Metal Clanking Impact 11: the clamps let go
	SpaceBed = {
		{ id = 9112879951, volume = 1.4, pitch = 1 }, -- Subwoofer Ointment 1: constant deep rumble (18 s; the caller fades it)
	},
	PassBy = { { id = 9114344096, volume = 2.2, pitch = 0.8 } }, -- Energy Presence 6: rumble pass-by
	CapsuleReentry = { { id = 9114428742, volume = 1.6, pitch = 0.75 } }, -- Fireball Burning Whoosh By 1
	CapsuleBurn = { { id = 9114431677, volume = 1.8, pitch = 0.9 } }, -- Fire Burst 2: rumbling air release
	CapsuleImpact = {
		{ id = 9126233944, volume = 2.2, pitch = 0.7 }, -- Whoosh Slam (doppler)
		{ id = 9120730275, volume = 3, pitch = 0.5, delay = 0.04 }, -- Whoosh Impact 1, pitched down for weight
		{ id = 9114034583, volume = 1.4, pitch = 0.8, delay = 0.7 }, -- Debris Rain 4: the dirt coming back down
	},
	SteamHiss = {
		{ id = 9118883081, volume = 1, pitch = 0.75 }, -- Searing Bursts 15: hissing, airy
		{ id = 9120561607, volume = 0.35, pitch = 1.3, delay = 0.25 }, -- Water Hose Gun 3: high-pressure hiss
	},
	DoorBlast = {
		{ id = 9120730275, volume = 2.4, pitch = 1.35 }, -- Whoosh Impact 1, pitched up: the bolts firing
		{ id = 9118883081, volume = 1.2, pitch = 1.1, delay = 0.05 }, -- gas venting from the frame
	},
	BootsLand = {
		{ id = 9118768545, volume = 1.6, pitch = 0.7 }, -- Sand Impacts 7
		{ id = 9113469641, volume = 0.7, pitch = 0.8 }, -- Body Fall 3: the weight of the gear
	},
	HarnessLock = {
		{ id = 9117889191, volume = 1.3, pitch = 1.35 }, -- the same mechanism, higher: the harness ratchets shut
		{ id = 9114776906, volume = 0.35, pitch = 1.5, delay = 0.08 },
	},
	PickupFlare = { { id = 9118883081, volume = 1.1, pitch = 1.25 } }, -- a pipe letting go, higher: the smoke where your ride lands
	Weld = { { id = 9119992534, volume = 0.35, pitch = 1.05 } }, -- Tesla Coil 2: the arc at the bench
	ShipSteam = { { id = 9118883081, volume = 0.3, pitch = 0.8 } }, -- a pipe letting go
	BoxDown = { { id = 9114776906, volume = 0.3, pitch = 1.15 } }, -- a full box on a crate
	ShipClank = { { id = 9114776906, volume = 0.22, pitch = 0.55 } }, -- work somewhere down the hull
	TrooperAim = { { id = 9117889191, volume = 0.7, pitch = 1.9 } }, -- the gun mechanism, high and quick: a trooper takes aim
	DropshipDrive = { { id = 9112879951, volume = 3, pitch = 2.3, loop = true } }, -- the space bed, high and hard: its lift engines
	DropshipPass = { { id = 9114344096, volume = 3, pitch = 0.62 } }, -- Energy Presence 6, low: it goes over
	DropshipRamp = { { id = 9118883081, volume = 0.7, pitch = 0.9 }, { id = 9114776906, volume = 0.7, pitch = 0.62, delay = 0.9 } }, -- air, then the ramps on their stops
	TankDrive = { { id = 9112879951, volume = 1.5, pitch = 1.7, loop = true } }, -- the dropship's engines, smaller
	TankCharge = { { id = 9114344096, volume = 2, pitch = 2 } }, -- Energy Presence 6, high: the guns fill up
	TankFire = {
		{ id = 9120730275, volume = 2.4, pitch = 0.62 }, -- Whoosh Impact 1, low
		{ id = 9126233944, volume = 1.3, pitch = 1.1, delay = 0.02 }, -- Whoosh Slam: the crack of it
	},
	TankLost = {
		{ id = 9126233944, volume = 2.8, pitch = 0.6 }, -- Whoosh Slam, low
		{ id = 9114431677, volume = 2.4, pitch = 0.6, delay = 0.35 }, -- Fire Burst 2: the ammunition
		{ id = 9114776906, volume = 1.4, pitch = 0.5, delay = 2.1 }, -- Hard Metal Clanking Impact 11: the turret comes down
		{ id = 9114034583, volume = 1.4, pitch = 0.85, delay = 0.8 }, -- Debris Rain 4
	},
	GuardianDrive = { { id = 9112879951, volume = 1.8, pitch = 3.1, loop = true } }, -- the space bed, higher than theirs: our engines
	GuardianPass = { { id = 9114344096, volume = 2.6, pitch = 1.05 }, { id = 9114428742, volume = 0.9, pitch = 1.4, delay = 0.2 } }, -- it comes over
	StrikeGun = { { id = 9116361236, volume = 2, pitch = 0.8 } }, -- one shot of Machine Gun Bursts 12; Strike.client loops a sliver of it, 65 times a second
	StrikeRoar = { { id = 9114431677, volume = 2.4, pitch = 0.6 } }, -- Fire Burst 2, low: the air tearing under it
	StrikeHits = { { id = 9114034583, volume = 1.8, pitch = 1.1 }, { id = 9118768545, volume = 1.6, pitch = 0.8, delay = 0.1 } }, -- Debris Rain 4 and Sand Impacts 7: the ground coming back down
	StrikePass = { { id = 9114344096, volume = 3, pitch = 0.9 }, { id = 9114428742, volume = 2, pitch = 0.8, delay = 0.15 } }, -- right over your head
	BombFalls = { { id = 9114428742, volume = 1, pitch = 1.9 } }, -- the same whoosh, high: they are on their way down
	DropshipAim = { { id = 9114344096, volume = 1.8, pitch = 2.4 } }, -- Energy Presence 6, very high: a roof gun has found somebody
	HeadHit = { { id = 9114776906, volume = 0.5, pitch = 2.4 } }, -- Hard Metal Clanking Impact 11, high: off a helmet
	Kill = { { id = 9116768008, volume = 0.33, pitch = 1.7 }, { id = 9116768008, volume = 0.33, pitch = 2.3, delay = 0.07 } }, -- Metal Pole Impact With Wrench 3, twice and rising: he is done
	LowHealth = { { id = 9043365842, volume = 0.35, pitch = 1, loop = true } }, -- Heartbeat 02 96 BPM (APM Music, free to use in Roblox experiences like the score)
	DropshipHit = {
		{ id = 9120730275, volume = 2.6, pitch = 0.75 }, -- Whoosh Impact 1: an engine goes
		{ id = 9114428742, volume = 2.6, pitch = 0.6, delay = 0.15 }, -- Fireball Burning Whoosh By 1, slowed: down it comes
	},
	DropshipCrash = {
		{ id = 9126233944, volume = 3, pitch = 0.5 }, -- Whoosh Slam, very low
		{ id = 9114431677, volume = 2.6, pitch = 0.5, delay = 0.08 }, -- Fire Burst 2: the tanks go up
		{ id = 9114776906, volume = 1.6, pitch = 0.4, delay = 0.3 }, -- Hard Metal Clanking Impact 11: the hull folds
		{ id = 9114034583, volume = 1.8, pitch = 0.75, delay = 0.7 }, -- Debris Rain 4
	},
	TurretIncoming = { { id = 9114428742, volume = 1.3, pitch = 1.1 } }, -- Fireball Burning Whoosh By 1: a small pod on its way
	TurretLand = {
		{ id = 9126233944, volume = 1.7, pitch = 0.95 }, -- the capsule's slam, lighter
		{ id = 9114034583, volume = 1, pitch = 1, delay = 0.4 }, -- Debris Rain 4
	},
	TurretRise = {
		{ id = 9118883081, volume = 0.8, pitch = 1.2 }, -- seals letting go
		{ id = 9117889191, volume = 1.4, pitch = 0.8, delay = 0.65 }, -- the guns lock in
	},
	TurretWarn = { { id = 9117889191, volume = 1.6, pitch = 2.3 } }, -- the gun mechanism, very high: its cell is nearly empty
	TurretBreak = { { id = 9114776906, volume = 1.1, pitch = 0.72 } }, -- Hard Metal Clanking Impact 11, low: armour torn off
	MortarFire = {
		{ id = 9120730275, volume = 1.8, pitch = 0.85 }, -- Whoosh Impact 1: the thump out of the tube
		{ id = 9114776906, volume = 0.6, pitch = 0.6, delay = 0.12 }, -- the tube on its stops
	},
	MortarHit = {
		{ id = 9126233944, volume = 1.6, pitch = 0.8 }, -- the capsule's slam
		{ id = 9114431677, volume = 1.5, pitch = 0.7, delay = 0.05 }, -- Fire Burst 2, low: plasma going up
		{ id = 9114034583, volume = 1, pitch = 1, delay = 0.45 }, -- Debris Rain 4
	},
	GrenadePin = { { id = 9117889191, volume = 0.6, pitch = 2.1 } }, -- the gun mechanism, small and quick: the pin
	GrenadeThrow = { { id = 9120730275, volume = 0.5, pitch = 2.2 } }, -- Whoosh Impact 1, light: the arm
	EmpBurst = {
		{ id = 9119992534, volume = 1.6, pitch = 0.7 }, -- Tesla Coil 2, low: it arcs over everything
		{ id = 9114344096, volume = 2, pitch = 1.7 }, -- Energy Presence 6: the wave
		{ id = 9126233944, volume = 0.9, pitch = 1.4 }, -- Whoosh Slam: the crack
	},
	KnifeOut = { { id = 9117889191, volume = 0.8, pitch = 1.7 }, { id = 9120730275, volume = 0.6, pitch = 1.9, delay = 0.08 } }, -- out of its sheath, and in on him
	KnifeStab = { { id = 9114776906, volume = 0.9, pitch = 1.5 }, { id = 9113469641, volume = 1.1, pitch = 1.1 }, { id = 9119992534, volume = 0.5, pitch = 1.4, delay = 0.03 } }, -- through the plate, into the wiring
	TrooperReel = { { id = 9114776906, volume = 0.7, pitch = 1.25 }, { id = 9119992534, volume = 0.35, pitch = 1.7 } }, -- a knock on the plates, and a spark
	ObjectiveNew = { { id = 9117889191, volume = 0.9, pitch = 1.25 }, { id = 9114344096, volume = 0.8, pitch = 2, delay = 0.08 } },
	ObjectiveDone = { { id = 9114344096, volume = 1.1, pitch = 1.6 }, { id = 9114344096, volume = 1, pitch = 2.4, delay = 0.16 } },
	CoreFall = { { id = 9114428742, volume = 2, pitch = 0.8 }, { id = 9126233944, volume = 1.6, pitch = 0.75, delay = 1.55 } }, -- the way down (RunRules.CORE_FALL), and the ground
	SamLock = { { id = 9117889191, volume = 0.8, pitch = 1.5 } }, -- the arms' lock, higher: it has something
	SamFire = {
		{ id = 9120730275, volume = 1.7, pitch = 1.15 }, -- Whoosh Impact 1: out of the tube
		{ id = 9114428742, volume = 1.9, pitch = 1.3, delay = 0.05 }, -- Fireball Burning Whoosh By 1: and away
	},
	ShieldUp = {
		{ id = 9114344096, volume = 1.6, pitch = 1.35 }, -- Energy Presence 6, quicker: the dome opens
		{ id = 9117889191, volume = 1, pitch = 0.7 }, -- the arms lock
	},
	ShieldHit = { { id = 9118883081, volume = 0.45, pitch = 1.9 } }, -- Searing Bursts 15, high: a bolt fizzles out
	ShieldDown = { { id = 9114344096, volume = 2.2, pitch = 0.5 } }, -- Energy Presence 6, dying
	TurretLost = {
		{ id = 9120730275, volume = 2.2, pitch = 0.6 }, -- Whoosh Impact 1, low: it goes up
		{ id = 9114431677, volume = 1.3, pitch = 0.8, delay = 0.1 }, -- Fire Burst 2
	},
	Knocked = {
		{ id = 9113469641, volume = 1.6, pitch = 0.75 }, -- Body Fall 3: onto your knees
		{ id = 9120730275, volume = 1.1, pitch = 0.45 }, -- Whoosh Impact 1, very low: the blow itself
	},
	DownBed = { { id = 9112879951, volume = 1.5, pitch = 0.8 } }, -- the space bed, lower: ears ringing shut
	Revived = {
		{ id = 9118883081, volume = 0.6, pitch = 1.3 }, -- the suit takes pressure again
		{ id = 9117889191, volume = 1.3, pitch = 1.2, delay = 0.2 }, -- and the gun comes up
	},
	Slide = {
		{ id = 9118768545, volume = 1.1, pitch = 0.95 }, -- Sand Impacts 7: the boots go out
		{ id = 9118883081, volume = 0.35, pitch = 0.6 }, -- Searing Bursts 15, low: cloth and grit dragging
	},
	GunReady = { { id = 9117889191, volume = 2.5, pitch = 0.9 } }, -- PPSH cocking and loading
}

-- Seconds of build-up before the hit inside a clip (measured with AudioPlayer:GetWaveformAsync, 2026-12-21).
-- Skipped, or the slam is heard over a second after the pod lands.
local LEAD_IN: { [number]: number } = {
	[9114776906] = 2.42,
	[9126233944] = 0.75,
	[9114344096] = 2.35,
	[9120730275] = 0.8,
	[9118768545] = 0.17,
	[9113469641] = 0.88,
	[9116768008] = 0.1,
}

local MAX_LIVE = 3 -- per layer id; extra copies are skipped
local LIFETIME = 7 -- seconds a one-shot counts as live at most

local templates: { [number]: Sound } = {}
local live: { [number]: number } = {}

local function template(id: number, loop: boolean?): Sound
	local key = if loop then -id else id
	local s = templates[key]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s:SetAttribute("StartMs", (LEAD_IN[id] or 0) * 1000) -- GameAudio starts playback here
		s.Looped = loop == true -- from the start: GameAudio ends whatever does not loop when it plays it
		templates[key] = s
	end
	return s
end

local function playLayer(layer: Layer, at: (Vector3 | Instance)?, gain: number): AudioPlayer?
	local n = live[layer.id] or 0
	if not layer.loop and n >= MAX_LIVE then
		return nil
	end
	local p = GameAudio.play(template(layer.id, layer.loop), { at = at, volume = layer.volume * gain, pitch = layer.pitch, cooldown = 0 })
	if p and not layer.loop then
		live[layer.id] = n + 1
		local counted = true
		local function over()
			if counted then
				counted = false
				live[layer.id] -= 1
			end
		end
		p.Destroying:Once(over) -- when it has played: some are over in half a second
		task.delay(LIFETIME, over)
	end
	return p
end

local SoundRecipes = {}

-- What play() started. Layers that come in late join it, and none do once it has been faded.
export type Handle = { players: { AudioPlayer }, over: boolean }

-- at = nil plays it flat, the same at any distance: for a cutscene filmed from far away.
-- swell: seconds to come up from silence, so a long sound can start under the shot before the one it belongs to.
function SoundRecipes.play(name: string, at: (Vector3 | Instance)?, gain: number?, swell: number?): Handle
	local handle: Handle = { players = {}, over = false }
	local recipe = RECIPES[name]
	if not recipe then
		warn(`SoundRecipes: no recipe "{name}"`)
		return handle
	end
	local function start(layer: Layer)
		if handle.over then
			return
		end
		local p = playLayer(layer, at, gain or 1)
		if p then
			table.insert(handle.players, p)
			if swell then
				local full = p.Volume
				p.Volume = 0
				TweenService:Create(p, TweenInfo.new(swell, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Volume = full }):Play()
			end
		end
	end
	for _, layer in recipe do
		if layer.delay then
			task.delay(layer.delay, start, layer)
		else
			start(layer)
		end
	end
	return handle
end

-- Fade out and end a handle from play(). Falls quickly at first and slowly at the end, the way a room does.
function SoundRecipes.fade(handle: Handle?, seconds: number)
	if not handle or handle.over then
		return
	end
	handle.over = true
	for _, p in handle.players do
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
			task.delay(seconds, p.Destroy, p)
		end
	end
end

-- Sound templates to preload (ContentProvider).
function SoundRecipes.templates(): { Instance }
	local list = {}
	for _, recipe in RECIPES do
		for _, layer in recipe do
			table.insert(list, template(layer.id, layer.loop))
		end
	end
	return list
end

return SoundRecipes
