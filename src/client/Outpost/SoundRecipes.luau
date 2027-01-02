--!strict
-- Layered one-shot sounds, played through ReplicatedStorage.GameAudio (its mixer and buses).
-- A recipe is a list of layers; each layer is a Sound template built here, so the ids live in
-- code (Rojo), not in a Studio folder. GameAudio.play accepts a Sound instance as the template.
-- Source: Pro Sound Effects in the Roblox Creator Store.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio", 10)) :: any
local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))

-- id: a clip, or the name of a set in TAKES.
type Layer = { id: number | string, volume: number, pitch: number, delay: number?, loop: boolean?, offset: number?, length: number?, most: number? } -- loop: until the handle is faded, over its offset and length if it has them. most: at once, instead of MAX_LIVE

local RECIPES: { [string]: { Layer } } = {
	-- Isolated contacts from Pro Sound Effects. Offsets and lengths are source seconds.
	CloudRush = {
		{ id = 9118748093, volume = 1.12, pitch = 0.74, offset = 1.3 },
		{ id = 9113080102, volume = 0.71, pitch = 1.06, offset = 0.38 },
	},
	CloudBreak = {
		{ id = 9113080188, volume = 0.78, pitch = 1.32, offset = 0.48 },
		{ id = 9116888694, volume = 0.16, pitch = 0.79, offset = 0.11, length = 0.28, delay = 0.12 },
	},
	-- A boot, by what it comes down on (Boots): Step is the heel with the soldier's weight on it, Toe what rolls off after it. Boot is the
	-- weight, the rest is the ground.
	StepDeck = { { id = "Boot", volume = 2, pitch = 0.74, most = 8 }, { id = "Plate", volume = 0.17, pitch = 1.05, most = 8 }, { id = "Deck", volume = 0.1, pitch = 1.05, most = 8 } },
	ToeDeck = { { id = "Boot", volume = 0.7, pitch = 1.05, most = 8 }, { id = "Deck", volume = 0.05, pitch = 1.5, most = 8 } },
	StepSand = { { id = "Boot", volume = 1.7, pitch = 0.6, most = 8 }, { id = "Sand", volume = 0.3, pitch = 0.85, most = 8 }, { id = "Grit", volume = 0.5, pitch = 0.9, delay = 0.015, most = 8 } },
	ToeSand = { { id = "Sand", volume = 0.17, pitch = 1.05, most = 8 }, { id = "Grit", volume = 0.45, pitch = 1.1, most = 8 } },
	StepDirt = { { id = "Boot", volume = 1.9, pitch = 0.64, most = 8 }, { id = "Soil", volume = 1, pitch = 0.72, most = 8 }, { id = "Grit", volume = 0.75, pitch = 0.92, delay = 0.02, most = 8 } },
	ToeDirt = { { id = "Grit", volume = 0.9, pitch = 1.05, most = 8 }, { id = "Soil", volume = 0.4, pitch = 1.05, most = 8 } },
	StepGrass = { { id = "Boot", volume = 1.6, pitch = 0.6, most = 8 }, { id = "Soil", volume = 0.6, pitch = 0.7, most = 8 }, { id = "Leaf", volume = 0.13, pitch = 0.95, most = 8 } },
	ToeGrass = { { id = "Leaf", volume = 0.1, pitch = 1.1, most = 8 }, { id = "Soil", volume = 0.3, pitch = 1.05, most = 8 } },
	StepRock = { { id = "Boot", volume = 2.2, pitch = 0.8, most = 8 }, { id = "Soil", volume = 0.8, pitch = 1, most = 8 }, { id = "Grit", volume = 0.5, pitch = 1.15, delay = 0.02, most = 8 } },
	ToeRock = { { id = "Grit", volume = 0.7, pitch = 1.25, most = 8 }, { id = "Soil", volume = 0.35, pitch = 1.25, most = 8 }, { id = "Boot", volume = 0.4, pitch = 1.1, most = 8 } },
	StepWet = { { id = "Splash", volume = 0.45, pitch = 0.9, most = 8 }, { id = "Boot", volume = 1.5, pitch = 0.6, most = 8 } },
	ToeWet = { { id = "Splash", volume = 0.17, pitch = 1.2, most = 8 } },
	Webbing = { { id = "Webbing", volume = 0.34, pitch = 1.08 } },
	Pack = { { id = "Pack", volume = 0.3, pitch = 0.95 } },
	Brace = { { id = "Cloth", volume = 0.64, pitch = 0.84 } },
	Sling = { { id = "Sling", volume = 0.34, pitch = 1.22 } },
	Shoulder = { { id = "Cloth", volume = 0.52, pitch = 1.16 } },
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
	CapsuleBurn = { { id = 9114431677, volume = 1.41, pitch = 0.9 } }, -- Fire Burst 2: rumbling air release
	CapsuleImpact = {
		{ id = 9113437538, volume = 1.1, pitch = 0.73, offset = 0.08 }, -- direct contact
		{ id = 9120730275, volume = 1.17, pitch = 0.58, offset = 0.63, delay = 0.024 },
		{ id = 9116673678, volume = 0.38, pitch = 0.72, length = 0.48, delay = 0.075 },
		{ id = 9114034583, volume = 1.15, pitch = 0.87, offset = 0.18, delay = 0.39 },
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
		{ id = 9118768545, volume = 0.78, pitch = 0.86, offset = 0.15, length = 0.31 },
		{ id = 9114523345, volume = 1.1, pitch = 0.69, delay = 0.055 },
		{ id = 9113469641, volume = 0.76, pitch = 0.86, offset = 0.85, length = 0.55, delay = 0.086 },
		{ id = 9119380974, volume = 0.48, pitch = 0.97, offset = 0.36, length = 0.54, delay = 0.14 },
	},
	HarnessLock = {
		{ id = 9117889191, volume = 1.3, pitch = 1.35, offset = 0 }, -- the same mechanism, higher: the harness ratchets shut
		{ id = 9114776906, volume = 0.35, pitch = 1.5, delay = 0.08 },
	},
	PickupFlare = { { id = 9118883081, volume = 1.1, pitch = 1.25 } }, -- a pipe letting go, higher: the smoke where your ride lands
	Weld = { { id = 9119992534, volume = 0.35, pitch = 1.05 } }, -- Tesla Coil 2: the arc at the bench
	ShipSteam = { { id = 9118883081, volume = 0.45, pitch = 0.8 } }, -- a pipe letting go
	BoxDown = { { id = 9114776906, volume = 0.3, pitch = 1.15 } }, -- a full box on a crate
	ShipClank = { { id = 9114776906, volume = 0.4, pitch = 0.55 } }, -- work somewhere down the hull
	TrooperAim = { { id = 9117889191, volume = 0.7, pitch = 1.9 } }, -- the gun mechanism, high and quick: a trooper takes aim
	DropshipDrive = { -- its lift engines
		{ id = 9112879951, volume = 3, pitch = 2.3, loop = true }, -- the space bed, high and hard
		{ id = 9125939570, volume = 2, pitch = 0.8, loop = true, offset = 1, length = 7.5 }, -- Shuttle Craft Mid Size: the air through them
		{ id = 9119806923, volume = 4.5, pitch = 0.7, loop = true }, -- Synth Drone Deep Pulsing Sub Rumble: you feel it in the floor
		{ id = 9112795571, volume = 2.4, pitch = 0.6, loop = true }, -- Hollow Rumble: the weight of it
	},
	DropshipPass = { { id = 9114344096, volume = 3, pitch = 0.5 }, { id = "Rumble", volume = 3.4, pitch = 0.55, delay = 0.1, most = 2 } }, -- Energy Presence 6, low: it goes over
	-- Its doors, heard across a field: the fields are some 120 studs off, where a twelfth of it is left. The ramps take 1.6 s down and 1.2 s up (DropshipRules.ramp).
	DropshipBrake = { { id = "Rumble", volume = 3.6, pitch = 0.6, most = 2 }, { id = "Thruster", volume = 4.2, pitch = 0.7 }, { id = "Thruster", volume = 3.2, pitch = 0.8, delay = 0.75 } }, -- it stops over the field
	DropshipAlarm = { { id = 9118805673, volume = 4, pitch = 0.82, offset = 0.08 } }, -- Sci Fi Alarm Buzzy Whining Klaxon 3: the doors are about to open
	DropshipOpen = {
		{ id = "Rumble", volume = 3, pitch = 0.7, delay = 1.55, most = 2 }, -- the ramps meet the ground
		{ id = 9125610247, volume = 2.7, pitch = 0.85, offset = 0.22, length = 0.6 }, -- Hydraulic Hatch Vehicle Rear: the latches
		{ id = 9125975959, volume = 5.6, pitch = 0.9, offset = 0.78 }, -- Spaceship Doors Air Release: the bay's air
		{ id = 9125925349, volume = 2.7, pitch = 1, offset = 0.12 }, -- Giant Machine servo: the ramps on their way down
		{ id = "RampStop", volume = 2.2, pitch = 0.85, delay = 1.55 }, -- and on their stops
	},
	DropshipShut = {
		{ id = 9125925576, volume = 2.4, pitch = 1.15, offset = 0.08 }, -- the same servo, quicker: up
		{ id = "RampStop", volume = 2.4, pitch = 1, delay = 1.13 }, -- home
		{ id = 9125976311, volume = 5.6, pitch = 1, offset = 0.45, delay = 1.2 }, -- the seals
	},
	DropshipLift = { { id = "Rumble", volume = 3.6, pitch = 0.5, most = 2 }, { id = "Thruster", volume = 4.8, pitch = 0.6 }, { id = "Thruster", volume = 3.5, pitch = 0.75, delay = 0.5 } }, -- off it goes
	DropshipHurt = { { id = "Buckle", volume = 4, pitch = 0.8 }, { id = 9114776906, volume = 1.3, pitch = 0.55 } }, -- its hull gives
	DropshipFallingRoll = {
		{ id = 9119663427, volume = 2.6, pitch = 0.85, offset = 0.33, delay = 0.45 }, -- Submarine Alarm Klaxon 5: in the cockpit
		{ id = 9117869522, volume = 2.4, pitch = 0.6, offset = 0.5, delay = 0.25 }, -- Power Down 3, low: the engines die
	},
	-- A trooper is a machine: its feet, its joints, its radio, and what is left of it.
	TrooperStep = { { id = "RobotStep", volume = 1.6, pitch = 1.05, most = 6 } },
	TrooperLands = { { id = "RobotStep", volume = 3, pitch = 0.8, most = 6 }, { id = "Servo", volume = 0.6, pitch = 0.95, delay = 0.12 } }, -- off the ramp
	TrooperMoves = { { id = "Servo", volume = 0.5, pitch = 1.1 } }, -- down on a knee, or up again
	TrooperTalks = { { id = "RobotVoice", volume = 1.4, pitch = 0.88 } },
	TrooperStunned = { { id = 9117870863, volume = 1, pitch = 0.95 }, { id = 9119992534, volume = 0.4, pitch = 1.5 } }, -- Power Down 4, and arcs
	TrooperDies = { { id = "MotorDies", volume = 0.75, pitch = 0.95, delay = 0.08 }, { id = "Pieces", volume = 0.27, pitch = 1.1, delay = 0.7 } }, -- its motors run out, then the pieces come down
	NearMiss = { { id = "Whiz", volume = 1.7, pitch = 0.9 }, { id = "Crack", volume = 0.45, pitch = 1.5, length = 0.16, most = 4 } }, -- a bolt past your head: the air snaps
	BoltHit = { { id = "Crack", volume = 0.8, pitch = 1.3, length = 0.4, most = 4 }, { id = "Rocks", volume = 0.9, pitch = 1.3, delay = 0.08, most = 2 } }, -- a trooper's bolt in the ground. most: leaves room for real explosions
	ShipBoltHit = { -- a gunship's: a small shell
		{ id = "Crack", volume = 1.8, pitch = 0.9, most = 6 },
		{ id = "Boom", volume = 2.2, pitch = 1.1, most = 4 },
		{ id = "Rocks", volume = 1.8, pitch = 1, delay = 0.22, most = 3 },
	},
	ShipGun = { { id = "Crack", volume = 4, pitch = 0.72, most = 6 }, { id = "Boom", volume = 3, pitch = 1.25, most = 4 } }, -- heard from some 100 studs
	ShipRoom = { -- the Long Watch around you
		{ id = 9112879951, volume = 0.45, pitch = 1.2, loop = true }, -- the space bed: her engines through the deck
		{ id = 9125939570, volume = 0.15, pitch = 0.7, loop = true, offset = 1, length = 7.5 }, -- Shuttle Craft Mid Size: air in the ducts
	},
	Fire = { { id = 9113215205, volume = 2.6, pitch = 0.8, loop = true, offset = 2.4, length = 2.4 }, { id = 9113215205, volume = 2, pitch = 1.07, loop = true, offset = 2.6, length = 2.1 } }, -- Auto Metal Burn 2, twice, so its loop doesn't show
	TankDrive = {
		{ id = 9112879951, volume = 1.5, pitch = 1.7, loop = true }, -- the dropship's engines, smaller
		{ id = 9119412790, volume = 1.8, pitch = 0.75, loop = true }, -- Spaceship Hover Hollow Air Rush Drone: its lift pads
	},
	TankTurret = { { id = 9125925375, volume = 0.6, pitch = 0.9, offset = 0.08 } }, -- Giant Machine servo: the turret comes round
	TankPlate = { { id = "RampStop", volume = 0.9, pitch = 1.2 }, { id = 9114776906, volume = 1.3, pitch = 0.7 }, { id = "Pieces", volume = 0.45, pitch = 0.8, delay = 1 } }, -- a side plate torn off, and where it lands
	TankStunned = { { id = 9117869522, volume = 1, pitch = 0.75, offset = 0.5 }, { id = 9119992534, volume = 0.9, pitch = 0.9 } },
	TankCharge = { { id = 9114344096, volume = 2, pitch = 2 } }, -- Energy Presence 6, high: the guns fill up
	TankFire = {
		{ id = "Boom", volume = 2.4, pitch = 0.85, most = 6 },
		{ id = 9120730275, volume = 2.4, pitch = 0.62 }, -- Whoosh Impact 1, low
		{ id = 9126233944, volume = 1.3, pitch = 1.1, delay = 0.02 }, -- Whoosh Slam: the crack of it
	},
	TankNose = { -- its front pads die at full speed
		{ id = 9114776906, volume = 1.6, pitch = 0.55 }, { id = "Buckle", volume = 3.4, pitch = 0.9, delay = 0.05 }, { id = "Rocks", volume = 3.4, pitch = 0.95, delay = 0.12 }, { id = 9117869522, volume = 2, pitch = 0.9, offset = 0.5, delay = 0.1 }, -- it ploughs, and the drive winds down
		{ id = "RampStop", volume = 1.5, pitch = 0.6, delay = 0.75 }, { id = 9114034583, volume = 1.3, pitch = 0.9, delay = 1.3 },
	},
	TankCook = { -- a fire inside, louder and louder, until it has no room left
		{ id = 9114776906, volume = 1.2, pitch = 0.7 }, { id = 9117869522, volume = 1.8, pitch = 1, offset = 0.5, delay = 0.1 },
		{ id = 9118883081, volume = 2.4, pitch = 0.8, delay = 0.35 }, { id = "Thruster", volume = 1.6, pitch = 0.7, delay = 0.7 }, { id = "Thruster", volume = 2.4, pitch = 0.9, delay = 1.1 }, -- jets out of the hatches
		{ id = "Pieces", volume = 0.9, pitch = 0.75, delay = 2.3 },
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
	StrikePass = { { id = 9126230279, volume = 2.4, pitch = 1.1, offset = 2.65 }, { id = 9114344096, volume = 3, pitch = 0.9 }, { id = 9114428742, volume = 2, pitch = 0.8, delay = 0.15 } }, -- right over your head: Whoosh Bys Air Mass, loudest 1.1 s in
	BombFalls = { { id = 9114428742, volume = 1, pitch = 1.9 } }, -- the same whoosh, high: they are on their way down
	DropshipAim = { { id = 9114344096, volume = 1.8, pitch = 2.4 } }, -- Energy Presence 6, very high: a roof gun has found somebody
	HeadHit = { { id = 9114776906, volume = 0.5, pitch = 2.4 } }, -- Hard Metal Clanking Impact 11, high: off a helmet
	Kill = { { id = 9116768008, volume = 0.33, pitch = 1.7 }, { id = 9116768008, volume = 0.33, pitch = 2.3, delay = 0.07 } }, -- Metal Pole Impact With Wrench 3, twice and rising: he is done
	LowHealth = { { id = 9043365842, volume = 0.35, pitch = 1, loop = true } }, -- Heartbeat 02 96 BPM (APM Music, free to use in Roblox experiences like the score)
	DropshipHit = {
		{ id = 9120730275, volume = 2.6, pitch = 0.75 }, -- Whoosh Impact 1: an engine goes
		{ id = 9114428742, volume = 2.6, pitch = 0.6, delay = 0.15 }, -- Fireball Burning Whoosh By 1, slowed: down it comes
	},
	DropshipFallingSpin = { -- round and round: the engine that still runs comes by with every turn
		{ id = 9119663427, volume = 2.2, pitch = 1, offset = 0.33, delay = 0.35 },
		{ id = "Rush", volume = 2.4, pitch = 0.75, delay = 0.3 }, { id = "Rush", volume = 2.8, pitch = 0.85, delay = 1.1 }, { id = "Rush", volume = 3.2, pitch = 0.95, delay = 1.7 },
	},
	DropshipFallingTail = { -- nose to the sky, everything it has left at full power
		{ id = 9114344096, volume = 3, pitch = 1.5, delay = 0.15 }, -- Energy Presence 6, higher: it strains
		{ id = 9119663427, volume = 2, pitch = 0.75, offset = 0.33, delay = 0.7 },
		{ id = 9117869522, volume = 2.6, pitch = 0.5, offset = 0.5, delay = 1.1 },
	},
	DropshipTail = { { id = 9114776906, volume = 2, pitch = 0.42 }, { id = "Buckle", volume = 4, pitch = 0.8, delay = 0.08 }, { id = "Rocks", volume = 2.4, pitch = 0.85, delay = 0.2 } }, -- it folds
	DropshipCrashSpin = { -- on its belly: it slides and tears in two
		{ id = "BigBoom", volume = 2.6, pitch = 0.7, most = 5 }, { id = "RampStop", volume = 1.6, pitch = 0.5 },
		{ id = "Buckle", volume = 5, pitch = 0.65, delay = 0.15 }, { id = 9114776906, volume = 1.6, pitch = 0.45, delay = 0.55 },
		{ id = "Pieces", volume = 1.2, pitch = 0.6, delay = 0.9 }, { id = 9114034583, volume = 1.6, pitch = 0.9, delay = 1.1 },
	},
	DropshipCrashTail = { -- the nose comes down after the rest
		{ id = 9126233944, volume = 3.4, pitch = 0.42 }, { id = "Rumble", volume = 3.6, pitch = 0.55, delay = 0.02, most = 3 },
		{ id = "RampStop", volume = 1.8, pitch = 0.42, delay = 0.12 }, { id = 9114431677, volume = 2.4, pitch = 0.55, delay = 0.2 }, { id = "Pieces", volume = 1.1, pitch = 0.65, delay = 0.8 },
	},
	DropshipCrashRoll = {
		{ id = "Rumble", volume = 5, pitch = 0.45, most = 3 },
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
		{ id = "Crack", volume = 1.1, pitch = 0.75, most = 8 }, -- the charge
		{ id = 9120730275, volume = 1.8, pitch = 0.85 }, -- Whoosh Impact 1: the thump out of the tube
		{ id = 9114776906, volume = 0.6, pitch = 0.6, delay = 0.12 }, -- the tube on its stops
	},
	-- Something bursting (Outpost/Blast), by its size: the crack, the body, the ground coming back down. Many at once thin out from the tail.
	BlastSmall = { -- a plate, a grenade's worth
		{ id = "Crack", volume = 1, pitch = 1.1, most = 8 },
		{ id = "Boom", volume = 1.3, pitch = 1.15, most = 6 },
		{ id = 9114034583, volume = 0.6, pitch = 1.15, delay = 0.35 }, -- Debris Rain 4
	},
	BlastMid = { -- the mortar, the launcher, a grenade, a missile
		{ id = "Crack", volume = 2, pitch = 0.95, most = 8 },
		{ id = "Boom", volume = 3.4, pitch = 0.92, most = 6 },
		{ id = 9114431677, volume = 1.4, pitch = 0.75, delay = 0.05 }, -- Fire Burst 2, low: plasma going up
		{ id = "Rocks", volume = 2, pitch = 1, delay = 0.4 },
	},
	BlastBig = { -- a bomb, a tank's ammunition, a ship
		{ id = "Crack", volume = 2.2, pitch = 0.8, most = 8 },
		{ id = "BigBoom", volume = 2.5, pitch = 0.85, most = 5 },
		{ id = "Rumble", volume = 1.8, pitch = 0.75, delay = 0.03, most = 2 },
		{ id = "Rocks", volume = 3.3, pitch = 0.8, delay = 0.55 },
	},
	-- A shell or a bomb in the ground: a dull thump, then a lot of earth coming down.
	BlastGroundSmall = { { id = "Crack", volume = 0.6, pitch = 0.85, most = 8 }, { id = "Boom", volume = 1.4, pitch = 0.8, most = 6 }, { id = "Rocks", volume = 1.6, pitch = 1.15, delay = 0.25 } },
	BlastGroundMid = {
		{ id = "Crack", volume = 1.2, pitch = 0.75, most = 8 }, { id = "Boom", volume = 3.2, pitch = 0.7, most = 6 }, { id = 9126233944, volume = 1.2, pitch = 0.55 }, -- a slam, low: the ground itself
		{ id = "Rocks", volume = 3, pitch = 1.05, delay = 0.3 }, { id = 9114034583, volume = 1.1, pitch = 0.95, delay = 0.8 },
	},
	BlastGroundBig = {
		{ id = "Crack", volume = 1.4, pitch = 0.65, most = 8 }, { id = "BigBoom", volume = 2.2, pitch = 0.7, most = 5 }, { id = "Rumble", volume = 2.2, pitch = 0.65, delay = 0.03, most = 2 },
		{ id = "Rocks", volume = 4, pitch = 0.75, delay = 0.4 }, { id = 9114034583, volume = 1.6, pitch = 0.8, delay = 1 },
	},
	-- A machine's fuel: two bangs a blink apart (BlastRules.SECOND), then the fire tears upwards.
	BlastFuelSmall = { { id = "Boom", volume = 1.4, pitch = 1.1, most = 6 }, { id = "Launch", volume = 0.6, pitch = 1.2, delay = 0.18 }, { id = 9114431677, volume = 1.1, pitch = 0.95, delay = 0.2 } },
	BlastFuelMid = {
		{ id = "Crack", volume = 1.6, pitch = 0.9, most = 8 }, { id = "Boom", volume = 3, pitch = 0.95, most = 6 }, { id = "Launch", volume = 1.4, pitch = 0.85, delay = 0.18 },
		{ id = 9114431677, volume = 2.2, pitch = 0.65, delay = 0.22 }, { id = "Pieces", volume = 0.6, pitch = 0.8, delay = 0.95 },
	},
	BlastFuelBig = {
		{ id = "Crack", volume = 2, pitch = 0.8, most = 8 }, { id = "BigBoom", volume = 2.4, pitch = 0.9, most = 5 }, { id = "Launch", volume = 1.9, pitch = 0.7, delay = 0.18 }, { id = "Rumble", volume = 1.8, pitch = 0.7, delay = 0.2, most = 2 },
		{ id = 9114431677, volume = 3, pitch = 0.5, delay = 0.25 }, { id = "Pieces", volume = 0.9, pitch = 0.7, delay = 1.1 },
	},
	-- Up in the air: sharp and short, nothing falls on anything; the wave goes by.
	BlastAirSmall = { { id = "Crack", volume = 1.1, pitch = 1.3, most = 8 }, { id = "Boom", volume = 0.9, pitch = 1.35, most = 6 } },
	BlastAirMid = { { id = "Crack", volume = 2.3, pitch = 1.15, most = 8 }, { id = "Boom", volume = 2.6, pitch = 1.15, most = 6 }, { id = "Rush", volume = 0.9, pitch = 1.1, delay = 0.1 } },
	BlastAirBig = { { id = "Crack", volume = 2.4, pitch = 1, most = 8 }, { id = "BigBoom", volume = 2.1, pitch = 1.1, most = 5 }, { id = "Rumble", volume = 1.5, pitch = 0.95, delay = 0.05, most = 2 }, { id = "Rush", volume = 1.2, pitch = 0.9, delay = 0.12 } },
	ShellFalls = { { id = "Rush", volume = 1.6, pitch = 1.35 } }, -- it tears down through the air, for the last half second
	RocketMotor = { { id = 9118594617, volume = 1.5, pitch = 1.4, loop = true, offset = 2.4, length = 2.6 } }, -- Rocket Shell 1: a missile on its way
	-- support
	TurretTurns = { { id = "Servo", volume = 0.45, pitch = 0.85 } }, -- a turret comes round on somebody
	TurretWakes = { { id = 9114583506, volume = 1.1, pitch = 1.25, offset = 0.3 } }, -- Giant Servo Motor Powering Up 1: it unfolds
	ShieldHum = { { id = 9119412790, volume = 1, pitch = 1.5, loop = true } }, -- Spaceship Hover Hollow Air Rush Drone, high: the dome stands
	CoreHum = { { id = 9112879951, volume = 1, pitch = 2.7, loop = true }, { id = 9119412790, volume = 0.9, pitch = 1.9, loop = true } }, -- the plasma core, waiting for somebody
	GadgetEnds = { { id = 9117870863, volume = 0.6, pitch = 1.3 } }, -- Power Down 4, small
	GunWindsDown = { { id = 9117869243, volume = 4, pitch = 1.15 } }, -- Power Down 1: a Guardian's barrels run out
	FerryBrake = { { id = "Thruster", volume = 2, pitch = 0.75 }, { id = "Thruster", volume = 1.6, pitch = 0.85, delay = 0.8 } }, -- your ride comes to a stop
	FerryReady = { { id = 9125975959, volume = 2.2, pitch = 1.1, offset = 0.78 } }, -- Spaceship Doors Air Release: climb aboard
	FerryLift = { { id = "Thruster", volume = 2.2, pitch = 0.65 }, { id = "Thruster", volume = 1.7, pitch = 0.8, delay = 0.45 } },
	Aboard = { { id = "Deck", volume = 0.35, pitch = 0.95 }, { id = "Webbing", volume = 0.5, pitch = 1, delay = 0.35 }, { id = 117963160131194, volume = 0.7, pitch = 1, offset = 0.77, delay = 0.95 } }, -- up on the frame, down on the seat, strapped in
	-- you
	Struck = { { id = "Flesh", volume = 1.3, pitch = 0.75, most = 2 }, { id = "Plate", volume = 0.8, pitch = 0.85, most = 2 }, { id = "Crack", volume = 0.4, pitch = 1.1, length = 0.2, most = 5 } }, -- a bolt in your armour
	GrenadeAway = { { id = "Pack", volume = 0.35, pitch = 1.1 } }, -- back on the belt
	GrenadePin = { { id = 9117889191, volume = 0.6, pitch = 2.1 } }, -- the gun mechanism, small and quick: the pin
	GrenadeThrow = { { id = 9120730275, volume = 0.5, pitch = 2.2 } }, -- Whoosh Impact 1, light: the arm
	EmpBurst = {
		{ id = 9119992534, volume = 1.6, pitch = 0.7 }, -- Tesla Coil 2, low: it arcs over everything
		{ id = 9114344096, volume = 2, pitch = 1.7 }, -- Energy Presence 6: the wave
		{ id = 9126233944, volume = 0.9, pitch = 1.4 }, -- Whoosh Slam: the crack
	},
	-- The takedowns, mixed like a film (KnifeRules.cues, TakedownSound). Every one of them has three to five recordings.
	KnifeDraw = { { id = "Sheath", volume = 3, pitch = 1 }, { id = "Shing", volume = 0.09, pitch = 1.25, delay = 0.09 }, { id = "Cloth", volume = 1.2, pitch = 1 } }, -- out of its sheath
	KnifeOut = { { id = "Shing", volume = 0.16, pitch = 1 }, { id = "Zap", volume = 0.14, pitch = 1.3 }, { id = "Cloth", volume = 1.4, pitch = 0.9 } }, -- and out of him
	KnifeTwirl = { { id = "Flip", volume = 1.3, pitch = 1 }, { id = "Edge", volume = 0.35, pitch = 1.2, delay = 0.05 }, { id = "Flip", volume = 1, pitch = 1.15, delay = 0.17 } }, -- over in his fingers
	KnifeFoot = { { id = "Boot", volume = 0.6, pitch = 0.8 }, { id = "Cloth", volume = 0.8, pitch = 0.9 } },
	KnifeFall = { { id = "Arm", volume = 0.5, pitch = 0.72 }, { id = "Cloth", volume = 1, pitch = 0.7 } }, -- all of him on his way down
	KnifeTime = { { id = "Drop", volume = 0.55, pitch = 0.95 }, { id = 9043365842, volume = 0.75, pitch = 0.85, offset = 0.08, length = 0.42, delay = 0.02 } }, -- time runs out of the picture: Descending Synth Burst, and one heartbeat
	KnifeSuck = { { id = "Suck", volume = 0.7, pitch = 1 } },
	KnifeSub = { { id = "Sub", volume = 0.7, pitch = 0.9 } },
	KnifeBack = { { id = "Back", volume = 0.8, pitch = 1 } },
	KnifeSwing = { { id = "Arm", volume = 0.42, pitch = 1 }, { id = "Edge", volume = 0.75, pitch = 1, delay = 0.09 } }, -- arm or boot on its way, and the edge through the air
	KnifeSlash = { { id = "Edge", volume = 0.7, pitch = 1.1 }, { id = "Clang", volume = 0.2, pitch = 1.35 }, { id = "Smack", volume = 0.14, pitch = 1.2 }, { id = "Zap", volume = 0.3, pitch = 1.1, delay = 0.02 } }, -- across his neck: a hiss of air, and the edge on metal
	KnifeKick = { { id = "Smack", volume = 0.4, pitch = 0.8 }, { id = "Bang", volume = 0.9, pitch = 0.9 }, { id = "Thud", volume = 0.25, pitch = 0.9 }, { id = "Servo", volume = 0.7, pitch = 1.2, delay = 0.06 } }, -- a boot, and the joint gives
	KnifeStab = { { id = "Pierce", volume = 1.5, pitch = 1 }, { id = "Smack", volume = 0.36, pitch = 0.9 }, { id = "Clang", volume = 0.17, pitch = 0.8 }, { id = "Zap", volume = 0.32, pitch = 0.9, delay = 0.05 } }, -- through the plate, into the wiring
	KnifeGrab = { { id = "Smack", volume = 0.16, pitch = 1.1 }, { id = "RobotStep", volume = 1.1, pitch = 1.25 }, { id = "Cloth", volume = 1.6, pitch = 1 } }, -- a glove on armor
	KnifeSlam = { { id = "Thud", volume = 0.55, pitch = 0.85 }, { id = "Bang", volume = 1.1, pitch = 0.75 }, { id = "Pieces", volume = 0.6, pitch = 1, delay = 0.03 } }, -- all of him, on his back
	KnifeLay = { { id = "Thud", volume = 0.14, pitch = 0.9 }, { id = "RobotStep", volume = 0.7, pitch = 0.8, delay = 0.06 }, { id = "Cloth", volume = 1.4, pitch = 0.8 } }, -- let down gently
	TrooperFalls = { { id = 9117870863, volume = 0.8, pitch = 1.15 }, { id = "MotorDies", volume = 0.6, pitch = 0.9, delay = 0.05 } }, -- Power Down 4, and its motors run out; the ground is SliceFx.land's
	TrooperReel = { { id = 9114776906, volume = 0.7, pitch = 1.25 }, { id = 9119992534, volume = 0.35, pitch = 1.7 } }, -- a knock on the plates, and a spark
	ObjectiveNew = { { id = 9117889191, volume = 0.9, pitch = 1.25 }, { id = 9114344096, volume = 0.8, pitch = 2, delay = 0.08 } },
	ObjectiveDone = { { id = 9114344096, volume = 1.1, pitch = 1.6 }, { id = 9114344096, volume = 1, pitch = 2.4, delay = 0.16 } },
	SuitWon = { { id = "Whomp", volume = 2.2, pitch = 0.6 }, { id = "Whomp", volume = 3, pitch = 0.5, delay = 0.78 } }, -- under the notes for a new suit (UiSound.Suit)
	MissionLost = { { id = "Sub", volume = 0.6, pitch = 0.7 }, { id = 9117869522, volume = 1.2, pitch = 0.62, offset = 0.5, delay = 0.05 } }, -- Power Down 3, low: that was it
	CoreFall = { { id = 9114428742, volume = 2, pitch = 0.8 }, { id = 9126233944, volume = 1.6, pitch = 0.75, delay = 1.55 } }, -- the way down (RunRules.CORE_FALL), and the ground
	SamLock = { { id = 9117889191, volume = 0.8, pitch = 1.5 } }, -- the arms' lock, higher: it has something
	SamFire = {
		{ id = "Launch", volume = 0.8, pitch = 1.1 },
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
		{ id = "Crack", volume = 1.2, pitch = 0.9, most = 8 },
		{ id = "Boom", volume = 2.2, pitch = 0.95, most = 6 },
		{ id = "Pieces", volume = 0.5, pitch = 0.85, delay = 0.75 },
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
	Dash = {
		{ id = "Rush", volume = 1.5, pitch = 1.7, length = 0.5 }, -- the air closes behind you
		{ id = 9114344096, volume = 0.8, pitch = 1.9 }, -- Energy Presence 6, high
		{ id = 9120730275, volume = 0.9, pitch = 0.6 }, -- Whoosh Impact 1, low: the push in your back
	},
	SwordOut = { { id = "Shing", volume = 0.24, pitch = 0.9 }, { id = 9118883081, volume = 0.5, pitch = 1.5, delay = 0.12 }, { id = 9114344096, volume = 0.45, pitch = 1.4, delay = 0.12 } }, -- drawn, and it lights up
	Slash = {
		{ id = "Arm", volume = 0.21, pitch = 1.15, length = 0.4, most = 4 }, -- both arms
		{ id = "Swish", volume = 1.4, pitch = 0.82, delay = 0.045, most = 4 }, -- the blade, loudest when it is in front of you (the hit of SwordRules.CUTS)
		{ id = "Swish", volume = 0.56, pitch = 1.3, delay = 0.075, most = 4 }, -- its edge
		{ id = "Flash", volume = 0.49, pitch = 1.8, delay = 0.05, most = 4 }, -- the light on it
	},
	SlashHeavy = { -- the one from above: later, lower and longer
		{ id = "Arm", volume = 0.26, pitch = 0.9, length = 0.5, most = 4 },
		{ id = "Swish", volume = 1.6, pitch = 0.64, delay = 0.085, most = 4 },
		{ id = "Swish", volume = 0.6, pitch = 1.05, delay = 0.135, most = 4 },
		{ id = "Flash", volume = 0.55, pitch = 1.35, delay = 0.11, most = 4 },
	},
	SlashCuts = { -- through the plates: hot metal, and a low hit under it
		{ id = "Sever", volume = 0.71, pitch = 0.9, most = 4 },
		{ id = "Whomp", volume = 3.75, pitch = 0.75, most = 4 },
		{ id = 9118883081, volume = 0.75, pitch = 0.95, delay = 0.02, most = 4 },
		{ id = "Zap", volume = 0.22, pitch = 0.9, delay = 0.06 },
	},
	ScrapCut = { { id = 9118883081, volume = 0.8, pitch = 1.25, most = 3 }, { id = 9114776906, volume = 0.65, pitch = 1.6, most = 3 } }, -- the same, through what is left of one
	ScrapSpits = { { id = 9119992534, volume = 0.28, pitch = 1.9, length = 0.3, most = 3 } }, -- Tesla Coil 2: a loose wire
	ScrapLands = { { id = "RobotStep", volume = 1.5, pitch = 1.35, most = 4 } },
	JetDrive = { { id = 9125939570, volume = 1.1, pitch = 1.5, loop = true, offset = 1, length = 7.5 }, { id = 9112879951, volume = 1, pitch = 2.8, loop = true } }, -- Shuttle Craft Mid Size, quick, over the space bed
	JetWarns = { { id = 9118883081, volume = 1.8, pitch = 0.7 }, { id = 9114344096, volume = 2, pitch = 1.9 } }, -- its blade goes up
	JetDives = { { id = "Thruster", volume = 2.6, pitch = 1.1 }, { id = "Rush", volume = 2.2, pitch = 1.2, delay = 0.05 } },
	-- Under your own shots (GunSound): a push in the chest, and the plasma it is.
	ShotRifle = { { id = "Whomp", volume = 1.43, pitch = 1.15, most = 6 }, { id = "Flash", volume = 0.24, pitch = 2.3, length = 0.4, most = 6 } },
	ShotHeavy = { { id = "Whomp", volume = 2.31, pitch = 0.85, most = 6 }, { id = "Flash", volume = 0.34, pitch = 1.6, length = 0.5, most = 6 } },
	ShotPistol = { { id = "Whomp", volume = 1.16, pitch = 1.4, most = 6 }, { id = "Flash", volume = 0.27, pitch = 2.7, length = 0.4, most = 6 } },
	ShotLauncher = { { id = "Whomp", volume = 3.4, pitch = 0.6, most = 6 }, { id = "Flash", volume = 0.61, pitch = 1.1, most = 6 } },
	HallLamp = { { id = "Latch", volume = 0.7, pitch = 0.7 }, { id = "Flash", volume = 0.07, pitch = 0.8, delay = 0.02 } }, -- a lamp in the passage comes on
	GunReady = { { id = 9117889191, volume = 1.6, pitch = 1.2, offset = 1.03 } }, -- PPSH cocking and loading
}

-- Seconds of build-up before the hit inside a clip (measured with AudioPlayer:GetWaveformAsync, 2026-12-21 and 26).
-- Skipped, or the slam is heard over a second after the pod lands.
local LEAD_IN: { [number]: number } = {
	[9114344096] = 2.35,
	[9116768008] = 0.1,
	[9117889191] = 1.74, -- nearly silent before the click
}

-- Other recordings of the same thing, taken in turn (Shared/Takes). By clip: wherever a recipe plays it whole; a layer with its own offset or
-- loop keeps exactly that clip. By name: the sounds of moving about, several contacts out of longer recordings.
local TAKES: { [number | string]: Takes.Set } = {
	[9114776906] = Takes.new({ -- metal: Hard Metal Clanking Impacts 11, twice, Metal Impacts Hard Clanking Hits 4 and 11
		{ id = 9114776906, from = 2.42, loud = 0.152 }, { id = 9114776906, from = 1.76, loud = 0.239 },
		{ id = 9116710756, from = 0.43, loud = 0.205 }, { id = 9116711279, from = 0.07, loud = 0.184 },
	}),
	[9120730275] = Takes.new({ -- a thump: Whoosh Impact 1, another 1, and 3
		{ id = 9120730275, from = 0.8, loud = 0.092 }, { id = 9120729973, from = 0.25, loud = 0.187 }, { id = 9120729792, from = 0.52, loud = 0.385 },
	}),
	[9126233944] = Takes.new({ -- a slam: Whoosh Slam, Whoosh Impact 4 and 5
		{ id = 9126233944, from = 0.75, loud = 0.286 }, { id = 9120729903, from = 0.48, loud = 0.368 }, { id = 9120729925, from = 0.45, loud = 0.387 },
	}),
	[9118768545] = Takes.new({ -- sand: Sand Impacts 7, 9 and 2
		{ id = 9118768545, from = 0.17, loud = 0.067 }, { id = 9118768537, from = 0.57, loud = 0.098 }, { id = 9118767967, from = 0.64, loud = 0.206 },
	}),
	[9113469641] = Takes.new({ -- a body: Body Fall Concrete 3, Body Fall Thud 2
		{ id = 9113469641, from = 0.88, loud = 0.106 }, { id = 9113480915, from = 0.07, loud = 0.169 },
	}),
	[9114034583] = Takes.new({ -- Debris Rain 4, 2 and 1
		{ id = 9114034583, loud = 0.097 }, { id = 9114034463, from = 0.62, loud = 0.159 }, { id = 9114034406, from = 0.45, loud = 0.07 },
	}),
	Deck = Takes.new({ -- Metal Tank Impact 3
		{ id = 9116888694, from = 0.48, length = 0.27, loud = 0.368 }, { id = 9116888694, from = 0.12, length = 0.29, loud = 0.222 },
		{ id = 9116888694, from = 2.55, length = 0.27, loud = 0.377 }, { id = 9116888694, from = 3.09, length = 0.3, loud = 0.691 },
		{ id = 9116888694, from = 3.77, length = 0.3, loud = 0.489 }, { id = 9116888694, from = 4.32, length = 0.27, loud = 0.28 },
		{ id = 9116888694, from = 4.96, length = 0.27, loud = 0.545 }, { id = 9116888694, from = 5.81, length = 0.3, loud = 0.414 },
	}),
	Sand = Takes.new({ -- Sand Impacts 6, 7, 1, 3, 9 and 2
		{ id = 9118768199, from = 0.3, length = 0.32, loud = 0.249 }, { id = 9118768545, from = 0.15, length = 0.3, loud = 0.193 },
		{ id = 9118767938, from = 0.05, length = 0.3, loud = 0.228 }, { id = 9118767938, from = 0.5, length = 0.3, loud = 0.196 },
		{ id = 9118767938, from = 0.86, length = 0.3, loud = 0.152 }, { id = 9118767938, from = 1.83, length = 0.25, loud = 0.125 },
		{ id = 9118767941, from = 0.52, length = 0.3, loud = 0.248 }, { id = 9118768537, from = 0.57, length = 0.3, loud = 0.098 },
		{ id = 9118767967, from = 0.64, length = 0.3, loud = 0.23 },
	}),
	Boot = Takes.new({ -- Foot Stomp 7, 1, 3, 4, 5 and 6
		{ id = 9114523629, loud = 0.052 }, { id = 9114523161, loud = 0.072 }, { id = 9114523345, loud = 0.041 },
		{ id = 9114523358, loud = 0.05 }, { id = 9114523636, loud = 0.083 }, { id = 9114523612, loud = 0.077 },
	}),
	Splash = Takes.new({ -- Puddle Impact Big Puddle Splash Footsteps 21, 13 twice, 20, 7, 3 and 4
		{ id = 9117942767, from = 0.28, length = 0.38, loud = 0.114 }, { id = 9117941626, length = 0.33, loud = 0.037 }, { id = 9117941626, from = 0.35, length = 0.33, loud = 0.047 }, { id = 9117942473, from = 0.08, length = 0.35, loud = 0.032 },
		{ id = 9117940939, from = 0.1, length = 0.42, loud = 0.04 }, { id = 9117940312, from = 0.28, length = 0.4, loud = 0.043 }, { id = 9117940443, from = 0.12, length = 0.38, loud = 0.061 },
	}),
	Soil = Takes.new({ -- Rocks Dirt Impacts In Ground 7, 26, 34, 44, 33, 1, 13 and 47
		{ id = 9118684997, from = 0.04, length = 0.2, loud = 0.043 }, { id = 9118686408, length = 0.3, loud = 0.056 }, { id = 9118683158, from = 0.01, length = 0.3, loud = 0.086 }, { id = 9118687679, from = 0.02, length = 0.25, loud = 0.046 },
		{ id = 9118683165, from = 0.01, length = 0.3, loud = 0.109 }, { id = 9118684499, from = 0.02, length = 0.24, loud = 0.035 }, { id = 9118685574, from = 0.01, length = 0.3, loud = 0.03 }, { id = 9118688006, from = 0.01, length = 0.28, loud = 0.019 },
	}),
	Grit = Takes.new({ -- the same recordings, the ones that scatter: 22, 33, 30, 45, 23, 40 and 18
		{ id = 9118686212, length = 0.4, loud = 0.018 }, { id = 9118687065, length = 0.4, loud = 0.02 }, { id = 9118686853, from = 0.02, length = 0.38, loud = 0.017 }, { id = 9118688024, length = 0.4, loud = 0.015 },
		{ id = 9118686201, from = 0.03, length = 0.36, loud = 0.019 }, { id = 9118687440, length = 0.4, loud = 0.018 }, { id = 9118685996, length = 0.32, loud = 0.021 },
	}),
	Leaf = Takes.new({ -- Foliage Crunchy Leaf Rustle 2, three
		{ id = 9114514958, from = 1.15, length = 0.22, loud = 0.104 }, { id = 9114514958, from = 0.85, length = 0.24, loud = 0.018 }, { id = 9114514958, from = 1.36, length = 0.25, loud = 0.015 },
	}),
	Plate = Takes.new({ -- under the deck: Metal Tank Impact 1 twice, 4 twice and 4
		{ id = 9116886367, from = 0.05, length = 0.2, loud = 0.199 }, { id = 9116886367, from = 0.69, length = 0.22, loud = 0.133 }, { id = 9116886983, from = 0.18, length = 0.24, loud = 0.168 }, { id = 9116886757, from = 3.85, length = 0.22, loud = 0.189 },
		{ id = 9116886983, from = 1.61, length = 0.24, loud = 0.13 },
	}),
	Webbing = Takes.new({ -- Soldier Gear Rattle 2
		{ id = 9119380970, from = 0.49, length = 0.33, loud = 0.068 }, { id = 9119380970, from = 0.04, length = 0.33, loud = 0.088 },
		{ id = 9119380970, from = 2.59, length = 0.33, loud = 0.079 }, { id = 9119380970, from = 4.34, length = 0.33, loud = 0.076 },
		{ id = 9119380970, from = 5.05, length = 0.33, loud = 0.074 },
	}),
	Pack = Takes.new({ -- Soldier Gear Rattle 1
		{ id = 9119380958, from = 0.01, length = 0.41, loud = 0.116 }, { id = 9119380958, from = 0.52, length = 0.41, loud = 0.081 },
		{ id = 9119380958, from = 1.47, length = 0.41, loud = 0.073 }, { id = 9119380958, from = 2, length = 0.41, loud = 0.126 },
		{ id = 9119380958, from = 2.88, length = 0.41, loud = 0.126 }, { id = 9119380958, from = 4.06, length = 0.41, loud = 0.161 },
	}),
	Sling = Takes.new({ -- Soldier Gear Rattle 3
		{ id = 9119380974, from = 1.24, length = 0.39, loud = 0.133 }, { id = 9119380974, from = 0.47, length = 0.39, loud = 0.162 },
		{ id = 9119380974, from = 2.14, length = 0.39, loud = 0.07 }, { id = 9119380974, from = 2.79, length = 0.39, loud = 0.1 },
	}),
	RobotStep = Takes.new({ -- Robot Footsteps Large Metal Clunks Heavy
		{ id = 9118240078, length = 0.4, loud = 0.078 }, { id = 9118240197, length = 0.4, loud = 0.08 }, { id = 9118240307, length = 0.4, loud = 0.082 },
		{ id = 9118240309, length = 0.4, loud = 0.084 }, { id = 9118240744, from = 0.22, length = 0.35, loud = 0.063 }, { id = 9118240835, from = 0.22, length = 0.35, loud = 0.087 },
		{ id = 9118241123, from = 0.21, length = 0.35, loud = 0.093 }, { id = 9118241445, from = 0.21, length = 0.35, loud = 0.095 }, { id = 9118241906, from = 0.18, length = 0.35, loud = 0.077 },
		{ id = 9118242144, from = 0.18, length = 0.35, loud = 0.072 }, { id = 9118242210, from = 0.18, length = 0.35, loud = 0.051 }, { id = 9118242342, from = 0.17, length = 0.35, loud = 0.076 },
	}),
	Servo = Takes.new({ -- Robot Servo
		{ id = 9118327718, length = 0.65, loud = 0.128 }, { id = 9118327942, length = 0.45, loud = 0.108 }, { id = 9118341307, from = 0.06, length = 0.5, loud = 0.106 },
		{ id = 9118353795, length = 0.5, loud = 0.065 }, { id = 9118358110, from = 0.25, length = 0.65, loud = 0.068 }, { id = 9118370609, length = 0.8, loud = 0.099 },
	}),
	RobotVoice = Takes.new({ -- Robot Voice Nasty Buzzy 4 and 5, Nasty Growly 6, Evil Robot Voice Buzzy Crackling, twice
		{ id = 9118566465, from = 0.38, loud = 0.076 }, { id = 9118570392, from = 0.3, loud = 0.098 }, { id = 9125553808, from = 0.38, loud = 0.211 },
		{ id = 9125551981, from = 0.65, loud = 0.179 }, { id = 9118566514, loud = 0.033 },
	}),
	MotorDies = Takes.new({ -- Servo Pig Motor Burst Robot Death
		{ id = 9118993118, from = 0.05, loud = 0.139 }, { id = 9118994143, from = 0.04, loud = 0.113 }, { id = 9118994605, from = 0.06, loud = 0.136 },
		{ id = 9118997708, from = 0.05, loud = 0.107 }, { id = 9118996718, from = 0.25, loud = 0.157 }, { id = 9118997931, from = 0.28, loud = 0.144 },
	}),
	Pieces = Takes.new({ -- Metal Drops Dirt 2 and 1, Metal Bars Dropped On Dirt, Robot Body Fall 2
		{ id = 9116618956, from = 0.2, length = 0.9, loud = 0.392 }, { id = 9116618968, from = 0.45, length = 1, loud = 0.511 },
		{ id = 9125666600, from = 0.25, length = 0.7, loud = 0.113 }, { id = 9118199318, loud = 0.721 },
	}),
	Whiz = Takes.new({ -- Rico Bullet Whiz 1, 2, 3 and 4, Bullet Whiz 2
		{ id = 9118168320, from = 0.02, loud = 0.234 }, { id = 9118168273, loud = 0.178 }, { id = 9118168291, loud = 0.15 }, { id = 9118168585, from = 0.02, loud = 0.201 }, { id = 9113634444, from = 0.24, loud = 0.264 },
	}),
	Thruster = Takes.new({ -- Thruster Blast 1, 2, 6 and 4
		{ id = 9120006280, from = 0.03, loud = 0.188 }, { id = 9120006282, from = 0.04, loud = 0.181 }, { id = 9120006514, from = 0.05, loud = 0.168 }, { id = 9120006500, loud = 0.207 },
	}),
	Crack = Takes.new({ -- Mortar Explosion 1 to 6
		{ id = 9116973350, loud = 0.266 }, { id = 9116973348, from = 0.02, loud = 0.219 }, { id = 9116973611, loud = 0.226 },
		{ id = 9116973593, loud = 0.199 }, { id = 9116973607, from = 0.02, loud = 0.192 }, { id = 9116973852, from = 0.02, loud = 0.192 },
	}),
	Boom = Takes.new({ -- Explosion Soft Crack 4, 13, 12, 11 and 2
		{ id = 9114363076, loud = 0.199 }, { id = 9114363540, loud = 0.179 }, { id = 9114363528, loud = 0.136 }, { id = 9114363548, loud = 0.13 }, { id = 9114363084, loud = 0.13 },
	}),
	BigBoom = Takes.new({ -- Power Explosions Big Heavy Searing Boom 1, 2 and 2, Pyro Explosion 2
		{ id = 9117876319, from = 0.28, loud = 0.329 }, { id = 9117876706, from = 0.12, loud = 0.358 }, { id = 9117876774, from = 0.31, loud = 0.293 }, { id = 9117982450, loud = 0.344 },
	}),
	Rumble = Takes.new({ -- Deep Hits Big Reverberant Booms, three: Ambience has them far off
		{ id = 9125484367, from = 0.03, loud = 0.323 }, { id = 9125484743, from = 0.02, loud = 0.482 }, { id = 9125484871, from = 0.04, loud = 0.402 },
	}),
	Rocks = Takes.new({ -- Earthquake Debris Rock Bursts Scattering 1, 2 and 3
		{ id = 9114221862, from = 0.1, loud = 0.114 }, { id = 9114221908, from = 0.35, loud = 0.115 }, { id = 9114222038, from = 0.38, loud = 0.101 },
	}),
	Rush = Takes.new({ -- Fast Whoosh Bys Air Mass Pass Bys 1 and 2: 0.75 s before they are loudest
		{ id = 9114377713, from = 0.73, length = 1.1, loud = 0.186 }, { id = 9114377046, from = 1.44, length = 1.1, loud = 0.162 },
	}),
	Launch = Takes.new({ -- Pyro Explosion 3, 4 and 1
		{ id = 9117982781, from = 0.03, loud = 0.336 }, { id = 9117982785, from = 0.03, loud = 0.296 }, { id = 9117982449, from = 0.02, loud = 0.389 },
	}),
	Flesh = Takes.new({ -- Boxing Hits 9, 13, 2 and 8
		{ id = 9113568338, loud = 0.227 }, { id = 9113568548, loud = 0.14 }, { id = 9113573371, loud = 0.162 }, { id = 9113573702, loud = 0.132 },
	}),
	Plate = Takes.new({ -- Shield Impacts 2 and 9
		{ id = 9119072899, loud = 0.223 }, { id = 9119073323, loud = 0.141 },
	}),
	RampStop = Takes.new({ -- Metal Whomps Deep Pounding 14, Metal Impacts 5
		{ id = 9116908445, from = 0.62, loud = 0.444 }, { id = 9116684884, from = 0.22, loud = 0.326 },
	}),
	Buckle = Takes.new({ -- Spacecraft Hull Buckle 23 and 18
		{ id = 9119388384, from = 0.2, loud = 0.074 }, { id = 9119387865, from = 1.85, loud = 0.036 },
	}),
	-- Reloads: single contacts out of recordings of real guns. loud: their loudest 10 ms here, as some last no longer than that.
	Latch = Takes.new({ -- small and bright, a catch or a button: Gun Handling, Revolver Pick Up, MP 40 Handling, Crossbow Latch
		{ id = 9114704373, from = 1.26, length = 0.09, loud = 0.134 }, { id = 9114725075, from = 0.8, length = 0.1, loud = 0.02 },
		{ id = 9116350140, from = 0.48, length = 0.11, loud = 0.023 }, { id = 9114004494, from = 0.31, length = 0.09, loud = 0.015 },
	}),
	MagSlide = Takes.new({ -- metal drawn along metal: MG 42 Latches, twice, MP 40 Handling, PPSH Loading
		{ id = 9116344380, from = 2.22, length = 0.25, loud = 0.094 }, { id = 9116343842, from = 1.49, length = 0.24, loud = 0.016 },
		{ id = 9116350140, from = 0, length = 0.16, loud = 0.025 }, { id = 9117888960, from = 3.35, length = 0.25, loud = 0.021 },
	}),
	MagGuide = Takes.new({ -- its lip finds the well: MG 42 Latches, twice, Crossbow Latch
		{ id = 9116344222, from = 0.61, length = 0.12, loud = 0.036 }, { id = 9114004483, from = 0.23, length = 0.1, loud = 0.019 }, { id = 9116343842, from = 1.76, length = 0.1, loud = 0.016 },
	}),
	MagSeat = Takes.new({ -- home, one firm clack: MG 42 Latches, three, PPSH Loading
		{ id = 9116344222, from = 0.5, length = 0.1, loud = 0.124 }, { id = 9116344222, from = 1.13, length = 0.11, loud = 0.112 },
		{ id = 9116344380, from = 2.93, length = 0.14, loud = 0.09 }, { id = 9117889466, from = 0.71, length = 0.1, loud = 0.051 },
	}),
	DrumSeat = Takes.new({ -- the same with weight behind it: MG 42 Clunks, three
		{ id = 9116344049, from = 2.77, length = 0.33, loud = 0.119 }, { id = 9116344049, from = 3.3, length = 0.25, loud = 0.14 }, { id = 9116344049, from = 1.66, length = 0.12, loud = 0.037 },
	}),
	BoltPull = Takes.new({ -- drawn back: 12 Gauge Cocking, four
		{ id = 9112910218, from = 0.08, length = 0.15, loud = 0.263 }, { id = 9112910245, from = 0.09, length = 0.12, loud = 0.137 },
		{ id = 9112909382, from = 0.02, length = 0.15, loud = 0.079 }, { id = 9112909382, from = 3.19, length = 0.11, loud = 0.121 },
	}),
	BoltSlam = Takes.new({ -- and let go: PPSH Cocking, twice, 12 Gauge Cocking, twice
		{ id = 9117889191, from = 1.81, length = 0.12, loud = 0.195 }, { id = 9117889597, from = 0.52, length = 0.12, loud = 0.14 },
		{ id = 9112910218, from = 0.86, length = 0.13, loud = 0.116 }, { id = 9112910245, from = 0.91, length = 0.13, loud = 0.168 },
	}),
	Ratchet = Takes.new({ -- turned until it catches: MG 42 Latches, twice, Crossbow Slide
		{ id = 9114004483, from = 0.54, length = 0.26, loud = 0.077 }, { id = 9116343842, from = 2.32, length = 0.38, loud = 0.038 }, { id = 9116344049, from = 2.02, length = 0.15, loud = 0.059 },
	}),
	-- The takedowns. loud: their loudest 10 ms, like the reloads.
	Arm = Takes.new({ -- 0.2 s before it is loudest: Whoosh Fast Swish By 1 and 4, Cloth Whooshes Fast, Whoosh Fast Short Dull 2
		{ id = 9120718279, from = 0.33, length = 0.55, loud = 0.376 }, { id = 9120716440, from = 0.28, length = 0.5, loud = 0.499 },
		{ id = 9125442175, from = 0.6, length = 0.5, loud = 0.321 }, { id = 9120709477, from = 0.07, length = 0.35, loud = 0.205 },
	}),
	Edge = Takes.new({ -- 0.1 s before: Swishes Thin Fast Singles Knife 4 and 8, Swish Sharp Swords Fast Punches, three
		{ id = 9119697955, from = 0.46, length = 0.25, loud = 0.216 }, { id = 9126013644, from = 0.04, length = 0.25, loud = 0.225 },
		{ id = 9126013382, from = 0.02, length = 0.25, loud = 0.171 }, { id = 9119696828, from = 0.28, length = 0.25, loud = 0.124 }, { id = 9126013302, from = 0.03, length = 0.25, loud = 0.107 },
	}),
	Smack = Takes.new({ -- Punch Kit Beefy Hit 5, 8, 1, 2 and 4
		{ id = 9117969892, from = 0.07, loud = 0.857 }, { id = 9117970227, from = 0.01, loud = 0.543 }, { id = 9117969584, from = 0.05, loud = 0.697 },
		{ id = 9117969687, from = 0.05, loud = 0.716 }, { id = 9117969878, from = 0.01, loud = 0.856 },
	}),
	Pierce = Takes.new({ -- Crossbow Bolts Impact 38 and 3, Knife Stab 1 and 2
		{ id = 9113999645, from = 0.04, loud = 0.192 }, { id = 9113998001, from = 0.02, loud = 0.139 }, { id = 9116197520, from = 0.01, loud = 0.136 }, { id = 9116197517, from = 0.01, loud = 0.113 },
	}),
	Clang = Takes.new({ -- Sword Hit 1, 4 and 3, Shield Clang 2
		{ id = 9119746598, from = 0.05, loud = 0.487 }, { id = 9119746751, from = 0.01, loud = 0.843 }, { id = 9119746759, loud = 0.812 }, { id = 9119072674, loud = 0.6 },
	}),
	Zap = Takes.new({ -- Powerline Zaps 24 and 25
		{ id = 9117879142, from = 0.32, length = 0.35, loud = 0.398 }, { id = 9117879477, from = 0.24, length = 0.35, loud = 0.338 }, { id = 9117879142, from = 0.05, length = 0.25, loud = 0.2 },
	}),
	Thud = Takes.new({ -- Body Fall Heavy 3, Body Slam 2 and 1, Body Slam Low End Thump 1
		{ id = 9113470178, from = 0.09, loud = 0.702 }, { id = 9113535048, from = 0.01, loud = 0.473 }, { id = 9113535051, from = 0.08, loud = 0.251 }, { id = 9113535176, from = 0.04, loud = 0.277 },
	}),
	Bang = Takes.new({ -- Robot Impact Metal Body Bangs Slams 2, 1 and 4
		{ id = 9118270350, from = 0.04, loud = 0.276 }, { id = 9118270361, from = 0.96, loud = 0.931 }, { id = 9118270662, from = 0.04, loud = 0.128 },
	}),
	Sub = Takes.new({ -- Sub Boom Slapback Element 2 and 1, Wind Whoosh Sonic Boom Low End Impact 1
		{ id = 9119661508, from = 0.13, length = 1.4, loud = 0.504 }, { id = 9119661511, from = 0.13, length = 1.4, loud = 0.5 }, { id = 9120769331, from = 0.28, length = 1.4, loud = 0.927 },
	}),
	Shing = Takes.new({ -- Knife Shing 202, Shing Ringy 2 and 5
		{ id = 9116197252, from = 0.07, loud = 0.631 }, { id = 9119076600, from = 0.13, length = 0.7, loud = 0.529 }, { id = 9119076916, from = 0.1, length = 0.7, loud = 0.352 },
	}),
	Sheath = Takes.new({ -- Knife Fast Scraping Draws Pull Out 17, 8 and 18
		{ id = 9116190959, from = 0.18, loud = 0.04 }, { id = 9116190478, loud = 0.076 }, { id = 9116192240, from = 0.18, loud = 0.054 },
	}),
	Flip = Takes.new({ -- Butterfly Knife 402, 404 and 403
		{ id = 9113648250, from = 0.52, length = 0.2, loud = 0.104 }, { id = 9113647426, from = 0.02, length = 0.25, loud = 0.056 }, { id = 9113648382, from = 0.32, length = 0.25, loud = 0.04 },
	}),
	Suck = Takes.new({ -- 0.6 s before it stops dead: Wind Suck Backwards Swooshing Build Up 3, another 3, and 2
		{ id = 9120768151, from = 2.3, length = 0.66, loud = 0.253 }, { id = 9120769043, from = 2.79, length = 0.66, loud = 0.117 }, { id = 9120767390, from = 2.46, length = 0.66, loud = 0.088 },
	}),
	Drop = Takes.new({ -- White Noise To Rumble Descending Synth Burst, three
		{ id = 9126224646, from = 0.02, length = 1.1, loud = 0.196 }, { id = 9126226320, from = 0.01, length = 1.1, loud = 0.127 }, { id = 9126223866, from = 0.01, length = 1.1, loud = 0.126 },
	}),
	Back = Takes.new({ -- 0.2 s before: Swish Suck Reversed Metallic Swoosh Impact 2, Reversed Whoosh Backwards Hissing Burst 2 and 3
		{ id = 9119707271, from = 0.02, length = 0.32, loud = 0.157 }, { id = 9118158113, from = 0.16, length = 0.32, loud = 0.357 }, { id = 9118158252, from = 0.23, length = 0.32, loud = 0.242 },
	}),
	-- loud from here on: their loudest 50 ms
	Swish = Takes.new({ -- Sword Swish 102 and 9, Swish Sharp Swords Fast Punches, four
		{ id = 9119749145, loud = 0.198 }, { id = 9126014020, from = 0.02, loud = 0.201 }, { id = 9126014013, from = 0.1, loud = 0.213 },
		{ id = 9126013811, from = 0.1, loud = 0.139 }, { id = 9126013644, from = 0.05, loud = 0.149 }, { id = 9119750447, from = 0.02, loud = 0.161 },
	}),
	Sever = Takes.new({ -- Sever Metal Hit 2 and 1, Sword Impact 102, 202 and 302
		{ id = 9119028721, loud = 0.481 }, { id = 9119028728, loud = 0.211 }, { id = 9119747120, loud = 0.267 },
		{ id = 9119747138, from = 0.03, length = 0.4, loud = 0.32 }, { id = 9119747163, from = 0.03, length = 0.4, loud = 0.263 },
	}),
	Whomp = Takes.new({ -- Synth Whomps 33, 31, 28 and 34
		{ id = 9119887142, loud = 0.074 }, { id = 9119886875, loud = 0.049 }, { id = 9119886570, loud = 0.042 }, { id = 9119887147, loud = 0.035 },
	}),
	Flash = Takes.new({ -- Flash Blast 11, 2, 4, 3 and 12
		{ id = 9114464553, from = 0.01, loud = 0.189 }, { id = 9114464230, from = 0.08, loud = 0.183 }, { id = 9114464330, from = 0.07, loud = 0.16 },
		{ id = 9114464249, from = 0.08, loud = 0.137 }, { id = 9114464551, from = 0.04, loud = 0.119 },
	}),
	Cloth = Takes.new({ -- Body Pats Cloth Hits 24, Cloth Movement 1 and 6, Backpack Movement 1 and 11
		{ id = 9113534108, from = 0.43, loud = 0.027 }, { id = 9113822732, from = 0.04, length = 0.3, loud = 0.019 },
		{ id = 9113823112, from = 0.18, length = 0.3, loud = 0.031 }, { id = 9113241463, from = 0.1, length = 0.3, loud = 0.089 },
		{ id = 9113242188, from = 0.29, length = 0.3, loud = 0.06 },
	}),
}

-- Every gun reloads with the same contacts at its own size (ReloadTakes.BEATS): a pistol's are small and high, a launcher's low and heavy.
local BEATS: { [string]: { Layer } } = {
	Catch = { { id = "Latch", volume = 0.6, pitch = 1 } },
	Out = { { id = "MagSlide", volume = 0.9, pitch = 1 } },
	Reach = { { id = "Cloth", volume = 0.5, pitch = 1.1 } },
	Guide = { { id = "MagGuide", volume = 1.6, pitch = 1 } },
	Tap = { { id = "MagGuide", volume = 2.2, pitch = 1.15 } },
	Seat = { { id = "MagSeat", volume = 1.3, pitch = 1 } },
	Lock = { { id = "Latch", volume = 0.9, pitch = 1.1 }, { id = 9114344096, volume = 0.35, pitch = 2.6, length = 0.5, delay = 0.03 } }, -- Energy Presence 6, very high: the cell comes alive
	Pull = { { id = "BoltPull", volume = 0.42, pitch = 1 } },
	Slam = { { id = "BoltSlam", volume = 0.8, pitch = 1 } },
	Turn = { { id = "Ratchet", volume = 1.4, pitch = 1 } },
	Vent = { { id = 9118883081, volume = 0.5, pitch = 1.3, length = 0.5 }, { id = "Latch", volume = 0.8, pitch = 0.9 } }, -- Searing Bursts 15: the spent cell lets off steam
}
for gun, size in { TC16 = 0.88, AR01 = 1, LMG03 = 0.82, P02 = 1.22, RL04 = 0.72 } do
	for beat, layers in BEATS do
		local own = {}
		for i, layer in layers do
			own[i] = table.clone(layer)
			own[i].pitch *= size
			if beat == "Seat" and size < 0.9 then
				own[i].id = "DrumSeat"
			end
		end
		RECIPES[`Reload{gun}{beat}`] = own
	end
end

for _, set in TAKES do
	Takes.hold(set.clips)
end

-- Always the same: signals you learn, and sounds a script tunes further. Everything else moves a little in pitch and volume each time.
local STEADY = { Kill = true, ObjectiveNew = true, ObjectiveDone = true, StrikeGun = true, SpaceBed = true, DownBed = true, CloudRush = true }
local PITCH, VOLUME = 0.045, 0.1 -- how far either way

local MAX_LIVE = 3 -- per layer id; extra copies are skipped
local LIFETIME = 7 -- seconds a one-shot counts as live at most

local templates: { [string]: Sound } = {}
local live: { [number | string]: number } = {}

local function template(id: number, loop: boolean?, offset: number?): Sound
	local key = `{if loop then -id else id}/{offset or -1}`
	local s = templates[key]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s:SetAttribute("StartMs", (offset or LEAD_IN[id] or 0) * 1000) -- GameAudio starts playback here
		s.Looped = loop == true -- from the start: GameAudio ends whatever does not loop when it plays it
		templates[key] = s
	end
	return s
end

local function takesOf(layer: Layer): Takes.Set?
	return if layer.loop or layer.offset then nil else TAKES[layer.id]
end

local function playLayer(layer: Layer, at: (Vector3 | Instance)?, gain: number, steady: boolean?, into: AudioFader?): AudioPlayer?
	local n = live[layer.id] or 0
	if not layer.loop and n >= (layer.most or MAX_LIVE) then
		return nil
	end
	local set = takesOf(layer)
	local clip: Sound, length = nil :: any, layer.length
	if set then
		local take, sound, level = Takes.pick(set)
		clip, length, gain = sound, take.length, gain * level
	else
		clip = template(layer.id :: number, layer.loop, layer.offset)
	end
	local pitch, volume = layer.pitch, layer.volume * gain
	if not steady and not layer.loop then
		pitch, volume = Takes.around(pitch, PITCH), Takes.around(volume, VOLUME)
	end
	local p = GameAudio.play(clip, { at = at, volume = volume, pitch = pitch, cooldown = 0 })
	local wire = p and into and p:FindFirstChildOfClass("Wire")
	if wire then
		wire.TargetInstance = into
	end
	if p and layer.loop and length then
		local from = layer.offset or 0
		p.LoopRegion = NumberRange.new(from, from + length)
	end
	if p and not layer.loop then
		if length then
			-- Leave a short tail on the selected contact without playing the next one.
			task.delay(length / pitch - 0.045, function()
				if p.Parent then
					TweenService:Create(p, TweenInfo.new(0.045), { Volume = 0 }):Play()
					task.delay(0.05, p.Destroy, p)
				end
			end)
		end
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
-- into: a fader of your own instead of the mixer's SFX, for one played flat.
function SoundRecipes.play(name: string, at: (Vector3 | Instance)?, gain: number?, swell: number?, into: AudioFader?): Handle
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
		local p = playLayer(layer, at, gain or 1, STEADY[name], into)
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
	for _, set in TAKES do
		table.move(set.clips, 1, #set.clips, #list + 1, list)
	end
	for _, recipe in RECIPES do
		for _, layer in recipe do
			if not takesOf(layer) then
				table.insert(list, template(layer.id :: number, layer.loop, layer.offset))
			end
		end
	end
	return list
end

-- Sounds that answer a button or a warning, or go with a movement you see.
for _, id in { 9117889191, 9118883081, 9125610247, 9125975959, 9125925349, 9125925576, 9125925375, 9125976311, 9117870863, 9117869522, 9114583506, 9118594617, 9126230279 } do
	Takes.hold({ template(id) })
end

return SoundRecipes
