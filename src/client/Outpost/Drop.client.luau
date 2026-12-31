--!strict
--[[ Capsule drop cinematic (client). Spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md
	The server owns the clock (DropService). Every shot is placed in STORY time, mapped from
	real time t = server time - DropStart by DropRules.storyTime (slow motion lives there), so a
	late client joins mid-shot and a skip just ends it. Control comes back when the server clears "Dropping".

	SHOT LIST (full drop: 22.5 s real, story starts at -6.5; short drop: 3 s, the ground shots compressed).
	The part inside the ship is Shared/Rules/DropRide (shots, the slide) and PodRide (the real room). The space half (EXIT, PASS, ENTRY) is one staged place: path and cameras in Shared/Rules/DropFilm, the set in DropSet.
	Seen from outside, the soldier is hidden from the hatch shutting until the leap (user, 2026-12-20); LOCK is inside with him.
	HOW IT RUNS (2026-12-22): CineTimeline owns the state, the one-off beats and the cleanup; FxTail drives every
	flame, light and glow along an envelope, so nothing is ever switched off; CineCamera owns the camera; DropActor moves the soldier.
	| story s      | shot          | lens / focus                              | idea                                       |
	|--------------|---------------|-------------------------------------------|--------------------------------------------|
	| -6.5 - -4.15 | BOARD         | 24 -> 28 mm, across the platform          | he runs in and climbs into the pod |
	| -4.15 - -3.5 | SEAL          | 26 -> 29 mm, close on the hatch           | cut in while it swings; it slams |
	| -3.5 - -2.72 | LOCK          | 21 -> 24 mm, inside, looking up at him    | the harness drops, amber turns cyan, the clamps let go: he jolts |
	| -2.72 - -1.55| RELEASE       | 22 mm, low at the rim of the pit          | on the jolt: the pod drops out of sight |
	| -1.55 - -0.62| CHASE         | 16 -> 12.5 mm, right behind the engines   | down the chute after it |
	| -0.62 - 0    | MOUTH         | 17 mm, waiting at the bottom              | the shield comes at the lens; cut |
	| 0 - 2.4      | EXIT          | 16 -> 32 mm, under the bow                | the whole ship overhead, the pod drops out, the tilt finds the planet |
	| 2.4 - 4.6    | PASS          | 24 -> 45 mm, fixed beside the path   | it tears past the lens and dwindles toward the light |
	| 4.6 - 7.2    | ENTRY         | 27 -> 31 mm, close alongside, pushing in  | thin air streaks by, the shield lights up; WHITE FLASH |
	| 7.2 - 7.98   | CLOUD         | 22 -> 27 mm tracking                       | second cloud hides the cut to shore |
	| 7.98 - 9.8   | BEACH         | 32 -> 23 mm at a soldier's eye height  | looking up as it burns in, tilting down with it to the surf line |
	| 9.8 - 10.25  | SLAM (0.35x)  | 35 -> 30 mm low, punch-in                       | flash, shockwave, dirt hangs in the air    |
	| 10.25 - 11.4 | HATCH         | 35 mm three-quarters, focus on the hatch  | steam, then the canopy eject (0.5x)        |
	| 11.4 - 12.3  | LEAP          | 30 mm beside the hatch                    | brace, push off, plant and compress        |
	| 12.3 - 14.8  | HERO          | focus rises to the visor, 30 -> 40 mm    | camera cranes up as he aims at the enemy   |
	Look: Shared/Rules/CinematicGrade (per-shot grade, flash curve). Assets: Shared/Config/CinematicAssets
	(sky, planet mesh, flipbooks, optional entry clip, gun-raise animation); empty = the built-in fallback.
	Others' drops and supply capsules: fall, slam and eject at their spot, no camera. ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local DropRules = require(Shared:WaitForChild("Rules"):WaitForChild("DropRules"))
local CinematicGrade = require(Shared.Rules:WaitForChild("CinematicGrade"))
local DropFilm = require(Shared.Rules:WaitForChild("DropFilm"))
local CinematicAssets = require(Shared:WaitForChild("Config"):WaitForChild("CinematicAssets"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local groundHit = require(script.Parent:WaitForChild("Landing"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))
local HeldGun = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeldGun"))
local Looks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Looks"))
local UnlockRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("UnlockRules"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Dressing = require(script.Parent:WaitForChild("BayDressing"))
local PodRide = require(script.Parent:WaitForChild("PodRide"))
local DropRide = require(Shared.Rules:WaitForChild("DropRide"))
local DropSet = require(script.Parent:WaitForChild("DropSet"))
local FxTail = require(script.Parent:WaitForChild("FxTail"))
local CineTimeline = require(script.Parent:WaitForChild("CineTimeline"))
local CineCamera = require(script.Parent:WaitForChild("CineCamera"))
local Cine = require(Shared.Rules:WaitForChild("Cine"))
local DropActor = require(Shared.Rules:WaitForChild("DropActor"))
local ArmorRules = require(Shared.Rules:WaitForChild("ArmorRules"))
local SuitKit = require(Shared:WaitForChild("SuitKit"))
local SkipButton = require(script.Parent:WaitForChild("SkipButton"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("DropCapsule") :: Model
local GROUND_OFFSET = (template:GetAttribute("GroundOffset") :: number?) or 1.6429

local CYAN = Color3.fromRGB(46, 230, 240)
local HEAT = Color3.fromRGB(255, 130, 40)
local DIRT = Color3.fromRGB(96, 78, 60)
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SINK_AFTER = 5 -- seconds a landed capsule stays before it sinks away
local STEP_OUT = 6 -- matches DropService: soldier lands 6 studs in front of the hatch
local ARM_JOINTS = { LeftShoulder = true, RightShoulder = true, LeftElbow = true, RightElbow = true, LeftWrist = true, RightWrist = true }

task.spawn(function()
	local assets = ReplicatedStorage.Assets
	pcall(ContentProvider.PreloadAsync, ContentProvider, { template, assets:WaitForChild("LongWatchExterior"), assets:WaitForChild("PlanetLayers"), table.unpack(SoundRecipes.templates()) })
end)

-- story-time beats per kind
local TIMES = {
	-- fallFrom: when the fall over the beach starts; your own pod is on the space stage until reentry (the flash)
	full = { fallFrom = 2.8, space = DropFilm.T.entry, reentry = DropFilm.T.cut, braking = 8.2, impact = 9.8, slam = 0.45, eject = 11, cut = 11.4, jump = 11.55, land = 11.95, rise = 12.3, stand = 13, draw = 13.1, ready = 14, finish = 14.76 },
	short = { fallFrom = 0, space = 0, reentry = 0, braking = 0, impact = 0.5, slam = 0.2, eject = 0.8, cut = 1.1, jump = 1.15, land = 1.4, rise = 1.55, stand = 1.95, draw = 1.95, ready = 2.5, finish = 3 },
	supply = { fallFrom = 0, space = 0, reentry = 0, braking = 0, impact = 0.5, slam = 0.2, eject = math.huge, cut = math.huge, jump = math.huge, land = math.huge, rise = math.huge, stand = math.huge, draw = math.huge, ready = math.huge, finish = 3 },
}

-- small helpers ----------------------------------------------------------------
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end
-- Two banks at different depths sweep past the tracking camera. Story time
-- keeps their movement in sync with the pod even on a slow frame or a skip.
local function cloudPass(frame: Frame, low: boolean, calm: boolean): (number, number) -> ()
	local wisps: { ImageLabel } = {}
	for i = 1, if low then 5 else 10 do
		local w = Instance.new("ImageLabel")
		w.Name, w.Image, w.BackgroundTransparency = "Condensation", SMOKE_TEX, 1
		w.AnchorPoint, w.Visible = Vector2.new(0.5, 0.5), false
		w.Rotation = (i * 71) % 360
		w.ImageColor3 = if i % 3 == 0 then Color3.fromRGB(255, 225, 193) else Color3.fromRGB(188, 211, 232)
		w.Parent, wisps[i] = frame, w
	end
	local active = false
	return function(t, density)
		if density <= 0 then
			if active then
				for _, w in wisps do w.Visible = false end
				active = false
			end
			return
		end
		active = true
		for i, w in wisps do
			local side = if i % 2 == 0 then 1 else -1
			local z = (t * (if calm then 0.65 else 1.45 + 0.27 * (i % 4)) + i * 0.38197) % 1
			local size = 0.36 + z * z * 1.45
			w.Size = UDim2.fromScale(size, size * 1.18)
			w.Position = UDim2.fromScale(0.5 + side * (0.08 + z * 0.44), 1.15 - 1.6 * z)
			w.ImageTransparency = 1 - density * math.sin(math.pi * z) ^ 2 * 0.84
			w.Visible = true
		end
	end
end

local function emitter(list: { ParticleEmitter }, parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	local glow = (props.LightEmission or 0) > 0
	e.Texture = if glow then FIRE_TEX else SMOKE_TEX -- never the default star
	for k, v in props do
		if k ~= "Flipbook" then
			(e :: any)[k] = v
		end
	end
	-- flipbook from CinematicAssets when its texture is set: Flipbook = "fire" | "smoke" | "explosion" | "none";
	-- default "fire" for glowing emitters, "smoke" for the rest. Empty texture: the stock one above stays.
	local fb = CinematicAssets.flipbooks[props.Flipbook or (if glow then "fire" else "smoke")]
	if fb and fb.texture ~= "" then
		e.Texture, e.FlipbookLayout, e.FlipbookMode = fb.texture, fb.layout, fb.mode
		e.FlipbookFramerate, e.FlipbookStartRandom = NumberRange.new(fb.fps), fb.mode == Enum.ParticleFlipbookMode.Loop
		if fb.additive then
			e.LightEmission = 1 -- additive: the sheet's black background adds nothing, so no square edges
		end
	end
	e.Parent = parent
	table.insert(list, e)
	return e
end
local function sheet(list: { ParticleEmitter }, parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter -- one of our own pictures (Sheets)
	local e = Sheets.emitter(parent, texture, props)
	table.insert(list, e)
	return e
end
local function cs(points: { { number } }): ColorSequence -- { time, r, g, b }
	local k = {}
	for _, pt in points do
		table.insert(k, ColorSequenceKeypoint.new(pt[1], Color3.fromRGB(pt[2], pt[3], pt[4])))
	end
	return ColorSequence.new(k)
end
local function ns(points: { { number } }): NumberSequence -- { time, value }
	local k = {}
	for _, pt in points do
		table.insert(k, NumberSequenceKeypoint.new(pt[1], pt[2]))
	end
	return NumberSequence.new(k)
end
-- Re-entry wake (user reference 2026-12-20, a capsule entering the atmosphere): one smooth, continuous wake,
-- white-yellow core -> orange body -> a wide translucent fringe (glowing air; not red, red is enemies). Many plain
-- strips inside each other, each one faint: the steps between them are too small to see, so the pile reads as one glow.
-- FxTail.wake lays them along the pod's real path, always joined to the shield.
local function wakeLayers(count: number): { FxTail.Layer }
	local layers = {}
	for i = 0, count - 1 do
		local u = i / (count - 1) -- 0 = the core, 1 = the fringe
		local c = if u < 0.35 then Color3.fromRGB(255, 226, 180):Lerp(Color3.fromRGB(255, 130, 45), u / 0.35) else Color3.fromRGB(255, 130, 45):Lerp(Color3.fromRGB(215, 88, 70), (u - 0.35) / 0.65)
		table.insert(layers, { width = 1 + 10.4 * u, spread = 1.3, seconds = 0.4 + 0.7 * u, color = ColorSequence.new(c, c:Lerp(Color3.fromRGB(150, 70, 110), 0.6)), alpha = 0.72 / count })
	end
	return layers
end
-- lower down (after the cut): a long dark smoke trail
local SMOKE_TRAIL = { w = 2.4, life = 2.4, glow = 0, spread = 3, color = cs({ { 0, 60, 56, 52 }, { 1, 60, 56, 52 } }), alpha = ns({ { 0, 0.15 }, { 0.35, 0.3 }, { 1, 1 } }) }
-- one trail on the capsule, its attachments placed while the pod sits at `pivot` (across the shield)
local function addTrail(hull: BasePart, pivot: CFrame, st: any): Trail
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = hull, hull
	local w = st.w
	a0.WorldCFrame, a1.WorldCFrame = pivot * CFrame.new(-w, 0.6, 0), pivot * CFrame.new(w, 0.6, 0)
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1, tr.FaceCamera, tr.Enabled = a0, a1, true, false
	tr.Texture, tr.TextureMode = SMOKE_TEX, Enum.TextureMode.Stretch -- wrapped, the puffs read as a string of beads
	tr.Color, tr.Lifetime, tr.LightEmission, tr.Transparency = st.color, st.life, st.glow, st.alpha
	tr.WidthScale = ns({ { 0, 0.6 }, { 0.12, 1 }, { 1, st.spread } }) -- hugs the shield, then opens
	tr.Parent = hull
	return tr
end

-- the beach camera: a soldier's eyes, off to one side of the landing spot
local function BEACH_CAM(spot: CFrame): Vector3
	local at = spot:PointToWorldSpace(DropFilm.BEACH)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
	local hit = Workspace:Raycast(at + Vector3.yAxis * 30, Vector3.yAxis * -60, params)
	return Vector3.new(at.X, (if hit then hit.Position.Y else spot.Position.Y) + 1.9, at.Z)
end

-- avatar copy posing (Motor6D or AnimationConstraint: both expose Transform) ------
local function makeAvatarCopy(): Model?
	local soldier = game:GetService("StarterPlayer"):WaitForChild("StarterCharacter", 10)
	if not soldier then
		return nil
	end
	local model = soldier:Clone() :: Model
	SuitKit.wear(model, ArmorRules.shown(player))
	local h = model:FindFirstChildOfClass("Humanoid")
	if h then
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		if not h:FindFirstChildOfClass("Animator") then
			Instance.new("Animator").Parent = h -- for CinematicAssets.gunRaiseAnim
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
		root.Transparency = 1
	end
	model.Name = "QA_DropAvatar"
	return model
end

-- The player's own gun, rebuilt on the avatar copy at the held pose other players see
-- (hands posed by GunRig.poseHold in the pose loop). Returns the joint to animate.
local function giveGun(avatar: Model): (Motor6D?, CFrame?)
	local char = player.Character
	local tool = char and (char:FindFirstChildOfClass("Tool") or player.Backpack:FindFirstChildOfClass("Tool"))
	local torso = avatar:FindFirstChild("UpperTorso") :: BasePart?
	if not (tool and torso) then
		return nil, nil
	end
	local clone = tool:Clone()
	local gun = Instance.new("Model")
	gun.Name = "Gun"
	for _, c in clone:GetChildren() do
		c.Parent = gun
	end
	clone:Destroy()
	local grip: Motor6D? = nil
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("Motor6D") and d.Name == "GunGrip" then
			grip = d
		end
	end
	if not grip then
		gun:Destroy()
		return nil, nil
	end
	local g = grip :: Motor6D
	g.Part0 = torso
	-- the held pose, not the copied C0: the real gun's C0 is re-aimed at the camera every
	-- frame, which during the cinematic put the copy's gun ~8 studs off and out of arm reach
	local aimC0 = GunRig.restC0(torso)
	g.C0 = aimC0
	gun.Parent = avatar
	local id = (player:GetAttribute("Primary") :: string?) or Arsenal.START.Primary
	HeldGun.dress(gun, if Arsenal.GUNS[id].melee then player:GetAttribute("Secondary") :: string else id) -- both hands are on it: not a sword
	Looks.gun(gun, UnlockRules.worn(player, "Gun"))
	return g, aimC0
end

local function jointsOf(model: Model): { [string]: any }
	local map = {}
	for _, d in model:GetDescendants() do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Name ~= "GunGrip" and not d:FindFirstAncestor("Gun") then
			map[d.Name] = d
		end
	end
	return map
end

-- one cinematic or observer playback ------------------------------------------
type Run = { stop: () -> () }
local ownRun: Run? = nil

local function play(kind: string, spot: CFrame, startTime: number, own: boolean): Run
	if own then
		ShipLight.off() -- the map's own light is what gets read and put back below
	end
	local T = TIMES[kind] or TIMES.short
	local mapKind = if kind == "full" then "full" else "short"
	local landCF = spot * CFrame.new(0, -GROUND_OFFSET, 0)
	local front, right, up = spot.LookVector, spot.RightVector, Vector3.yAxis
	local ground = spot.Position -- spots sit on the ground
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType, terrainOnly.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
	local emitters: { ParticleEmitter } = {}
	local lastS = -1
	local timeline = CineTimeline.new("Drop")
	local fx = Instance.new("Folder")
	fx.Name = "QA_DropFX"
	fx.Parent = Workspace

	local capsule = template:Clone()
	capsule.Name = "QA_DropCapsule"
	for _, d in capsule:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanTouch = true, false
		end
	end
	local hull = (capsule :: any).Hull :: BasePart
	local hatch = (capsule :: any).Hatch :: Model
	local thrusterGlow = (capsule :: any).ThrusterGlow :: BasePart
	local ventGlow = (capsule :: any).VentGlow :: BasePart
	local seatAtt = hull:FindFirstChild("SeatAttachment") :: Attachment
	local doorAtt = hatch.PrimaryPart and hatch.PrimaryPart:FindFirstChild("DoorAttachment") :: Attachment?
	capsule:PivotTo(landCF) -- effect attachments are placed in this pose, then the capsule is lifted

	-- capsule-borne effects
	local shieldAtt = Instance.new("Attachment")
	shieldAtt.Parent = hull
	shieldAtt.WorldCFrame = landCF * CFrame.new(0, 0.9, 0)
	-- re-entry plasma: a bow-shock layer locked to the shield, and streaks that pour back past the hull (the pod's speed draws them out)
	local heat = emitter(emitters, shieldAtt, { Flipbook = "none", Texture = SMOKE_TEX, Color = ColorSequence.new(Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 96, 30)), LightEmission = 0.9, Rate = 0,
		LockedToPart = true, Lifetime = NumberRange.new(0.12, 0.2), Speed = NumberRange.new(0, 0), Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.6), NumberSequenceKeypoint.new(1, 4.6) }), -- sits on the shield and wraps it
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(1, 1) }), EmissionDirection = Enum.NormalId.Bottom })
	-- plasma sheath (Blender sim around this capsule): the glow tracing the shield and hull and streaming back,
	-- scaled 1:1 to the pod from the sim's frame (CinematicAssets.sheathFrame)
	local sheath: ParticleEmitter? = nil
	local shieldPart = capsule:FindFirstChild("Shield") :: BasePart?
	if CinematicAssets.flipbooks.sheath.texture ~= "" and shieldPart then
		local F = CinematicAssets.sheathFrame
		local k = shieldPart.Size.X / F.shieldWidth -- studs per sim unit (~3.6)
		local size = F.size * k
		local sheathAtt = Instance.new("Attachment")
		sheathAtt.Parent = hull
		sheathAtt.WorldCFrame = shieldPart.CFrame * CFrame.new(0, F.centre * k, 0) -- +Y on the pod = downstream in flight
		sheath = emitter(emitters, sheathAtt, { Flipbook = "sheath", Color = ColorSequence.new(Color3.fromRGB(255, 215, 150)), LightEmission = 1, Brightness = 2,
			Rate = 0, LockedToPart = true, Orientation = Enum.ParticleOrientation.VelocityParallel, EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(0.01), Lifetime = NumberRange.new(0.5, 0.7), ZOffset = 3, -- over the hull, like the photo's glare
			Size = NumberSequence.new(size), Transparency = ns({ { 0, 1 }, { 0.25, 0.15 }, { 0.75, 0.15 }, { 1, 1 } }) })
	end
	-- glare around the shield rim (the stagnation glow), bigger than the pod: a billboard once CinematicAssets.flare is uploaded
	local flare: BillboardGui? = nil
	local flareImg: ImageLabel? = nil
	if CinematicAssets.flare ~= "" then
		local bb = Instance.new("BillboardGui")
		bb.Name, bb.Size, bb.LightInfluence, bb.Brightness, bb.Enabled = "HeatFlare", UDim2.fromScale(26, 26), 0, 2, false
		local img = Instance.new("ImageLabel")
		img.Size, img.BackgroundTransparency, img.Image, img.ImageColor3 = UDim2.fromScale(1, 1), 1, CinematicAssets.flare, Color3.fromRGB(255, 228, 170)
		img.Parent = bb
		bb.Parent = shieldAtt
		flare, flareImg = bb, img
	end
	-- flames licking back up the hull from all round the shield's rim
	local plasma = {}
	for i = 0, 9 do
		local a = Instance.new("Attachment")
		a.Parent = hull
		a.WorldCFrame = landCF * CFrame.Angles(0, i * math.pi / 5, 0) * CFrame.new(0, 2.6, -3.3) * CFrame.Angles(math.rad(-9), 0, 0) -- leaning out a little, clear of the hull
		table.insert(plasma, emitter(emitters, a, { Color = cs({ { 0, 255, 214, 150 }, { 0.3, 255, 130, 45 }, { 1, 130, 36, 12 } }),
			LightEmission = 0.7, Brightness = 0.8, Rate = 0, Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(-90), LockedToPart = true,
			Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(28, 46), SpreadAngle = Vector2.new(5, 5),
			Size = ns({ { 0, 0.8 }, { 0.3, 1.9 }, { 1, 1.2 } }), Squash = NumberSequence.new(0.9), Transparency = ns({ { 0, 0.88 }, { 0.3, 0.55 }, { 1, 1 } }), EmissionDirection = Enum.NormalId.Top }))
	end
	local smoke = sheet(emitters, shieldAtt, Sheets.SMOKE, { Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.7, Rate = 0, Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(2, 4), Rotation = NumberRange.new(0, 360), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }), EmissionDirection = Enum.NormalId.Top })
	local wake = FxTail.wake(hull, landCF * CFrame.new(0, 0.6, 0), fx, wakeLayers(if ShipLight.lowQuality() then 8 else 26))
	local smokeTrail = addTrail(hull, landCF, SMOKE_TRAIL)
	local heatLight = Instance.new("PointLight") -- the glow lights the hull warm white
	heatLight.Color, heatLight.Range, heatLight.Brightness = Color3.fromRGB(255, 168, 88), 34, 0
	local heatAtt = Instance.new("Attachment") -- ahead of the shield, so it lights the faces the air hits
	heatAtt.Parent = hull
	heatAtt.WorldCFrame = landCF * CFrame.new(0, -5, 0)
	heatLight.Parent = heatAtt
	local jets = {}
	for _, name in { "ThrusterL", "ThrusterR" } do
		local a = hull:FindFirstChild(name)
		if a then
			table.insert(jets, emitter(emitters, a, { Color = ColorSequence.new(CYAN, Color3.fromRGB(20, 120, 220)), LightEmission = 1, Rate = 0,
				LockedToPart = true, -- the pod outruns loose particles: they read as dots left behind, not a flame
				Lifetime = NumberRange.new(0.12, 0.2), Speed = NumberRange.new(40, 55), SpreadAngle = Vector2.new(4, 4),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0.2) }), EmissionDirection = Enum.NormalId.Bottom }))
		end
	end
	local steam = {}
	for _, name in { "SteamVent", "SteamBase" } do
		local a = hull:FindFirstChild(name)
		if a then
			table.insert(steam, sheet(emitters, a, Sheets.SMOKE, { Color = ColorSequence.new(Color3.fromRGB(235, 240, 246)), LightInfluence = 0.8, Rotation = NumberRange.new(0, 360), Rate = 0, Lifetime = NumberRange.new(1, 1.6),
				Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 3) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }) }))
		end
	end
	local doorRest = if doorAtt then doorAtt.WorldPosition else landCF.Position + up * 7 -- read while the pod sits landed
	-- heat-shield glow shell (spec look table: orange-white while falling, cools to scorched in the burn)
	local shield = shieldPart
	local heatShell: BasePart? = nil
	local shock: BasePart? = nil
	local shieldSkin = shield and shield:FindFirstChildOfClass("SurfaceAppearance")
	if shield then
		local g = shield:Clone()
		g:ClearAllChildren()
		g.Name, g.Material, g.Color = "HeatGlow", Enum.Material.Neon, Color3.fromRGB(255, 104, 28) -- red-hot metal; see-through, so the scorched shield shows
		g.Size, g.CFrame, g.Transparency, g.CastShadow = shield.Size * 1.04, shield.CFrame, 1, false
		g.Parent = capsule
		heatShell = g
		if own then -- the squashed air standing off ahead of it: a see-through shell, bright only at its edge
			local b = shield:Clone()
			b:ClearAllChildren()
			b.Name, b.Material, b.Color, b.Transparency, b.CastShadow = "BowShock", Enum.Material.ForceField, Color3.fromRGB(255, 140, 60), 1, false
			b.Size, b.CFrame = shield.Size * Vector3.new(1.35, 1.35, 1.35), shield.CFrame * CFrame.new(0, -shield.Size.Y * 0.12, 0)
			b.Parent = capsule
			shock = b
		end
	end
	capsule:PivotTo(landCF + up * 2000)
	capsule.Parent = Workspace

	-- ===== envelopes: when each effect rises and how it dies =====
	-- All in story seconds. A drop with no space half (short, supply, a partner's) starts at its own first second.
	local tail = FxTail.new()
	local far = own and kind == "full"
	local lit = if far then T.space else T.fallFrom -- the air starts to burn
	local grow = if kind == "full" then 1.4 else 0.1
	local out = if kind == "full" then T.braking + 1.1 else T.impact + 0.3 -- the fire is gone: braked, or put out by the sand
	local hot = if kind == "full" then T.braking - 0.1 else T.impact
	tail.add({ { lit + grow * 0.2, 0 }, { lit + grow * 1.2, 1 }, { hot, 1 }, { out, 0 } }, wake.level)
	if not sheath then -- the puffs are the fallback for the sheath
		tail.rate({ { lit + grow * 0.15, 0 }, { lit + grow, 0.3 }, { math.max(T.reentry, lit + grow), 0.3 }, { math.max(T.reentry, lit + grow) + 0.2, 1 }, { hot, 1 }, { out, 0 } }, 90, { heat })
	else
		tail.rate({ { lit + grow * 0.2, 0 }, { lit + grow, 1 }, { hot, 1 }, { out, 0 } }, 10, { sheath :: ParticleEmitter })
	end
	tail.rate({ { lit + grow * 0.55, 0 }, { lit + grow * 1.45, 1 }, { math.max(T.reentry, lit + grow * 1.45), 1 }, { hot, 0.65 }, { out - 0.1, 0 } }, 34, plasma)
	tail.add({ { lit, 0 }, { lit + grow, 1 }, { math.max(T.reentry, lit + grow), 1 }, { hot, 0.35 }, { out, 0 } }, function(k)
		heatLight.Brightness = 2.5 * k * FxTail.flicker(lastS, 3)
	end)
	if flare then
		tail.add({ { lit + 0.3, 0 }, { lit + 1.1, 1 }, { hot, 1 }, { out, 0 } }, function(k)
			local size = 26 * FxTail.flicker(lastS, 7) ^ 0.2
			;(flare :: BillboardGui).Enabled, (flare :: BillboardGui).Size = k > 0.01, UDim2.fromScale(size, size)
			;(flareImg :: ImageLabel).ImageTransparency = 1 - k * 0.9
		end)
	end
	if heatShell then -- a tint, not a cap: bloom and the entry exposure lift it a lot. It is still warm in the sand
		tail.add({ { lit, 0 }, { lit + grow * 0.6, 1 }, { math.max(T.reentry, lit + grow * 0.6), 1 }, { math.max(T.reentry, lit + grow * 0.6) + 0.2, 0.45 }, { hot, 0.4 }, { math.max(T.impact, hot + 0.2), 0.3 }, { T.impact + 2.4, 0 } }, function(k)
			(heatShell :: BasePart).Transparency = 1 - 0.42 * k * FxTail.flicker(lastS, 5)
		end)
	end
	if shock and far then
		tail.add({ { T.space + 0.4, 0 }, { T.space + 1.8, 1 }, { T.reentry, 1 }, { T.reentry + 0.5, 0 } }, function(k)
			(shock :: BasePart).Transparency = 1 - 0.75 * k * FxTail.flicker(lastS, 9)
		end)
	end
	if kind == "full" then -- the braking burn: lights hard, sputters out in the sand, and its nozzles cool slowly
		tail.rate({ { T.braking, 0 }, { T.braking + 0.16, 1 }, { T.impact - 0.14, 1 }, { T.impact - 0.06, 0 } }, 60, jets) -- more stacks up to plain white
		local glow = { { T.braking - 0.05, 0 }, { T.braking + 0.12, 1 }, { T.impact, 1 }, { T.impact + 1.5, 0 } }
		tail.part(glow, 1, 0, thrusterGlow)
		tail.part(glow, 0.35, 0, ventGlow)
	end
	tail.rate({ { T.impact, 0 }, { T.impact + 0.25, 1 }, { T.impact + 2.5, 1 }, { T.impact + 5, 0 } }, 12, { smoke }) -- landed only: in the fall it leaves a bead per frame, so the trail does it
	tail.rate({ { T.impact + 0.25, 0 }, { T.impact + 0.5, 1 }, { math.min(T.cut, T.impact + 1.6), 1 }, { math.min(T.cut, T.impact + 1.6) + 1.6, 0 } }, 30, steam)

	if shieldSkin then -- cools from hot to scorched where it lies
		local new = (shieldSkin :: SurfaceAppearance).Color
		tail.add({ { T.impact, 0 }, { T.impact + 1.8, 1 } }, function(k)
			(shieldSkin :: SurfaceAppearance).Color = new:Lerp(Color3.fromRGB(120, 95, 85), k)
		end)
	end

	-- ground effects (stay put while the capsule moves)
	local base = Instance.new("Part")
	base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency = "Ground", true, false, false, false, 1
	base.Size, base.CFrame = Vector3.new(1, 1, 1), CFrame.new(ground) * (spot - spot.Position)
	base.Parent = fx
	local wash = sheet(emitters, base, Sheets.SMOKE, { -- what the braking burn blows away, just before
		EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(6, 180), Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(26, 40), Drag = 3.5, Rotation = NumberRange.new(0, 360),
		Size = ns({ { 0, 1.2 }, { 1, 5 } }), Color = ColorSequence.new(Color3.fromRGB(196, 164, 132)), LightInfluence = 1, Transparency = ns({ { 0, 0.4 }, { 1, 1 } }),
	})
	local rimPart = Instance.new("Part")
	rimPart.Name, rimPart.Anchored, rimPart.CanCollide, rimPart.CanQuery, rimPart.CanTouch, rimPart.Transparency = "Rim", true, false, false, false, 1
	rimPart.Size, rimPart.Position = Vector3.new(0.2, 0.2, 0.2), ground + front * (STEP_OUT - 2.5) - right * 3 + up * 5
	rimPart.Parent = fx
	local rim = Instance.new("PointLight")
	rim.Color, rim.Range, rim.Brightness, rim.Shadows, rim.Enabled = Color3.fromRGB(120, 220, 255), 9, 0, false, own
	rim.Parent = rimPart
	local slamLight = Instance.new("PointLight")
	slamLight.Color, slamLight.Range, slamLight.Brightness, slamLight.Shadows = Color3.fromRGB(255, 160, 80), 40, 0, false
	slamLight.Parent = base

	-- Boot scuffs issue along the sand, away from the soles.
	local scuffs: {ParticleEmitter} = {}
	if own then
		for _,side in {-1, 1} do
			local a = Instance.new("Attachment")
			a.Position = Vector3.new(side * 0.48, 0.09, -STEP_OUT)
			a.Parent = base
			table.insert(scuffs, emitter(emitters, a, {
				Rate = 0, Lifetime = NumberRange.new(0.24, 0.56),
				Color = ColorSequence.new(Color3.fromRGB(160, 142, 119)),
				EmissionDirection = if side < 0 then Enum.NormalId.Left else Enum.NormalId.Right,
				Speed = NumberRange.new(3, 8), Drag = 4, SpreadAngle = Vector2.new(14, 32),
				Size = ns({{0, 0.22}, {0.42, 0.7}, {1, 1.2}}),
				Transparency = ns({{0, 0.5}, {0.35, 0.67}, {1, 1}}),
			}))
		end
	end

	-- avatar copy and its gun (own drop only)
	local avatar: Model? = nil
	local joints: { [string]: any } = {}
	local gunJoint: Motor6D? = nil
	local aimC0 = CFrame.identity
	local gunModel: Instance? = nil
	local hold: GunRig.Hold? = nil
	local holdW = 0 -- torso leads the muzzle into the final pose
	local drawPose = CFrame.identity
	local elbowOpening = 0
	local poseConn: RBXScriptConnection? = nil
	local currentPose: { [string]: CFrame } = {}
	local packs: { [Weld]: CFrame } = {} -- the kit on his back, and where it rests
	local gunOn = false
	local gunAnim: AnimationTrack? = nil -- CinematicAssets.gunRaiseAnim playing: the code pose steps aside
	local gunAnimTried = false
	local avatarSeen: boolean? = nil
	local avatarCancelled = false -- the drop ended (skip, landing) before the copy finished building
	if own and (kind == "full" or kind == "short") then
		task.spawn(function()
			local m = makeAvatarCopy()
			if not m then
				return
			end
			if avatarCancelled then
				m:Destroy() -- built after the drop ended: never leave it standing in the world
				return
			end
			avatar = m
			joints = jointsOf(m)
			local torso = m:FindFirstChild("UpperTorso")
			for _, w in m:GetDescendants() do -- the pack hangs from its straps instead of being part of him
				local pack = if w:IsA("WeldConstraint") then w.Part1 else nil
				if pack and pack.Name:find("Backpack") and torso and torso:IsA("BasePart") then
					w:Destroy()
					local hang = Instance.new("Weld")
					hang.Part0, hang.Part1, hang.C0, hang.Parent = torso, pack, torso.CFrame:ToObjectSpace(pack.CFrame), pack
					packs[hang] = hang.C0
				end
			end
			m.Parent = Workspace
			local gj, c0 = giveGun(m)
			gunJoint, aimC0 = gj, c0 or CFrame.identity
			gunModel = m:FindFirstChild("Gun")
			if gunModel then
				hold = GunRig.getHold(m, gunModel :: Instance)
				for _, p in (gunModel :: Instance):GetDescendants() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = 1 -- the gun comes out at the ground cut
					end
				end
			end
			poseConn = RunService.PreSimulation:Connect(function()
				for name, cf in currentPose do
					local j = joints[name]
					if j and not gunAnim and not (gunOn and ARM_JOINTS[name]) then
						j.Transform = cf
					end
				end
				if gunOn and not gunAnim and hold then
					GunRig.poseHold(hold :: GunRig.Hold, holdW, currentPose.Waist, currentPose.Neck, drawPose, elbowOpening)
				end
			end)
		end)
	end

	-- UI and look for the own drop: letterbox, flash, skip, colour grade
	local gui: ScreenGui? = nil
	local skipGui: ScreenGui? = nil
	local flash: Frame? = nil
	local dip: Frame? = nil
	local hidden: { ScreenGui } = {}
	local touchWas: boolean? = nil -- GuiService.TouchControlsEnabled before the drop, restored on hand-back
	local grade: { Instance } = {}
	local rig: CineCamera.Rig? = nil
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local baseDensity, baseHaze = if atmo then atmo.Density else 0, if atmo then atmo.Haze else 0
	local mapDof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local mapDofOn = if mapDof then mapDof.Enabled else false
	local dofFx: DepthOfFieldEffect? = nil
	local raysFx: SunRaysEffect? = nil
	local baseExposure = Lighting.ExposureCompensation
	local baseClock, baseLatitude = Lighting.ClockTime, Lighting.GeographicLatitude
	local dim = ShipLight.lowQuality()
	local baseLight = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness, ColorShift_Top = Lighting.ColorShift_Top, ColorShift_Bottom = Lighting.ColorShift_Bottom,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale, EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale }
	local mapSky = Lighting:FindFirstChildOfClass("Sky")
	local ride: PodRide.Ride? = nil -- the boarding and the chute, in the real room
	local lane: DropRide.Side = "left"
	local carrier: Model? = nil
	local hatchLocal = capsule:GetPivot():ToObjectSpace(hatch:GetPivot())
	local set: DropSet.Set? = nil -- the space stage (own full drop)
	local rocks: { BasePart } = {} -- foreground for the beach shot
	local spaceSky: Sky? = nil
	local clip: VideoFrame? = nil
	local skippedAt: number? = nil
	local bars: { Frame } = {}
	local opened = os.clock()
	if own then
		local g = Instance.new("ScreenGui")
		g.Name, g.IgnoreGuiInset, g.ResetOnSpawn, g.DisplayOrder = "DropCinematic", true, false, 50
		local f = Instance.new("Frame")
		f.BackgroundColor3, f.BorderSizePixel, f.BackgroundTransparency, f.Size = Color3.new(1, 1, 1), 0, 1, UDim2.fromScale(1, 1)
		f.Parent = g
		flash = f
		local faces = CinematicAssets.sky
		if kind == "full" and faces.Bk ~= "" and faces.Dn ~= "" and faces.Ft ~= "" and faces.Lf ~= "" and faces.Rt ~= "" and faces.Up ~= "" then
			local sky = Instance.new("Sky")
			sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt, sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = faces.Bk, faces.Dn, faces.Ft, faces.Lf, faces.Rt, faces.Up
			sky.SkyboxOrientation = Vector3.new(0, 110, 0) -- the quiet part of the sky behind the entry, not the brown band
			sky.CelestialBodiesShown, sky.StarCount, sky.SunAngularSize, sky.MoonTextureId = true, 0, 5, "" -- the stars are in the faces; the sun is ours
			spaceSky = sky
		end
		if kind == "full" and CinematicAssets.entryClip ~= "" then
			local v = Instance.new("VideoFrame")
			v.Name, v.Video, v.Size, v.ZIndex, v.Visible, v.Looped = "EntryClip", CinematicAssets.entryClip, UDim2.fromScale(1, 1), 0, false, false
			v.BackgroundTransparency = 1
			v.Parent = g -- below the flash and the letterbox bars
			clip = v
		end
		local d = Instance.new("Frame")
		d.BackgroundColor3, d.BorderSizePixel, d.BackgroundTransparency, d.Size, d.ZIndex = Color3.new(0, 0, 0), 0, 1, UDim2.fromScale(1, 1), 5
		d.Parent = g
		dip = d
		for _, y in { 0, 1 } do
			local bar = Instance.new("Frame")
			bar.BackgroundColor3, bar.BorderSizePixel = Color3.new(0, 0, 0), 0
			bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(0, y), UDim2.fromScale(0, y), UDim2.fromScale(1, 0)
			bar.Parent = g
			table.insert(bars, bar)
		end
		-- phones: the thumbstick and jump button do nothing while dropping, and the jump button sat under Skip
		touchWas = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
		for _, other in player.PlayerGui:GetChildren() do
			if other:IsA("ScreenGui") and other.Enabled and other ~= g then
				other.Enabled = false
				table.insert(hidden, other)
			end
		end
		g.Parent = player.PlayerGui
		gui = g
		if player:GetAttribute("DropSkippable") then -- after the hide loop, beside the letterbox
			skipGui = SkipButton(function()
				if not skippedAt then
					skippedAt = os.clock() -- to black now; the server lands us a round trip later
					Net.fire("DropDone")
				end
			end)
		end
		-- warm highlights, punchy contrast, glow on the hot and powered parts (cutscene only)
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name, cc.TintColor, cc.Saturation, cc.Contrast, cc.Brightness = "DropGrade", Color3.fromRGB(255, 238, 222), 0.2, 0.15, 0.02
		cc.Parent = Lighting
		local bloom = Instance.new("BloomEffect")
		bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold = "DropBloom", 0.7, 28, 1.2
		bloom.Parent = Lighting
		grade = { cc, bloom }
		if not ShipLight.lowQuality() then -- per-shot focus; phones on low settings skip the blur
			local d = Instance.new("DepthOfFieldEffect")
			d.Name, d.Enabled = "DropDoF", false
			d.Parent = Lighting
			dofFx = d
			table.insert(grade, d)
		end
		if mapDof then
			mapDof.Enabled = false
		end
		if not ShipLight.lowQuality() then
			local rays = Instance.new("SunRaysEffect")
			rays.Name, rays.Intensity, rays.Spread = "DropRays", 0.08, 0.6
			raysFx = rays
			rays.Parent = Lighting
			table.insert(grade, rays)
		end
		rig = CineCamera.take()
		if kind ~= "full" then
			ShipLight.present(false)
		else
			local sun = CinematicGrade.shot("exit", 0).sun :: CinematicGrade.Sun
			Lighting.ClockTime, Lighting.GeographicLatitude = sun.clock, sun.latitude
			local orbit = DropSet.build(fx, Lighting:GetSunDirection(), ShipLight.lowQuality())
			set = orbit
			local index = 1 -- the pod that goes with this landing spot
			for _, s in CollectionService:GetTagged("DropSpot") do
				if s:IsA("BasePart") and (s.Position - spot.Position).Magnitude < 1 then
					index = (s:GetAttribute("Index") :: number?) or 1
				end
			end
			lane = if index % 2 == 1 then "left" else "right"
			local ship = ReplicatedStorage.Assets.LongWatchExterior:Clone()
			ship:PivotTo(orbit.stage * DropFilm.ship(lane))
			if ShipLight.lowQuality() then
				ship.Wear:Destroy()
			end
			ship.Parent, carrier = fx, ship
			Dressing.number(capsule, index)
			ride = PodRide(fx, index, ShipLight.lowQuality())
			Lighting.ClockTime, Lighting.GeographicLatitude = baseClock, baseLatitude
			-- the war on the horizon behind the landing: standing smoke columns, each lit from below by its fire
			for _, spec in { { -190, -340, 26 }, { -60, -430, 34 }, { 170, -330, 22 } } do -- ships, burning out at sea
				local foot = ground + front * spec[1] + right * spec[2]
				for _, b in { { 7, 1, 2.6, Color3.fromRGB(30, 28, 33), Color3.fromRGB(52, 48, 56), 0, 0.25 }, { 1.1, 0.8, 1, Color3.fromRGB(255, 120, 40), Color3.fromRGB(120, 40, 15), 1, 0.45 } } do
					local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
					a0.Parent, a1.Parent = base, base
					a0.WorldPosition, a1.WorldPosition = foot - up * 2, foot + up * spec[3] * b[1] + right * spec[3] * b[1] * 0.35 -- the wind leans it
					local beam = Instance.new("Beam")
					beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = a0, a1, true, 12
					beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = SMOKE_TEX, Enum.TextureMode.Stretch, 1, 0
					beam.Width0, beam.Width1, beam.LightEmission, beam.LightInfluence = spec[3] * b[2], spec[3] * b[3], b[6], 0
					beam.Color, beam.Transparency = ColorSequence.new(b[4], b[5]), ns({ { 0, b[7] }, { 0.5, b[7] + 0.2 }, { 1, 1 } })
					beam.Parent = base
				end
			end
			-- two boulders by the lens, so the beach shot has a near, a middle and a far
			local src = ReplicatedStorage.Assets:FindFirstChild("DropRocks")
			for i, spec in { { 7.5, -4.6, 4.5 }, { 10, 5.4, 6 } } do
				local rock = src and src:GetChildren()[i]
				if rock and rock:IsA("MeshPart") then
					local r = rock:Clone()
					r.Material, r.Color = Enum.Material.Slate, Color3.fromRGB(44, 40, 40) -- wet basalt, near black
					r.Size *= spec[3] / math.max(r.Size.X, r.Size.Y, r.Size.Z)
					r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch = true, false, false, false
					local away = ((ground - BEACH_CAM(spot)) * Vector3.new(1, 0, 1)).Unit
					r.CFrame = CFrame.new(BEACH_CAM(spot) * Vector3.new(1, 0, 1) + up * (ground.Y + 0.2) + away * spec[1] + away:Cross(up) * spec[2]) * CFrame.Angles(0, i * 2.1, 0.2)
					r.Parent = fx
					table.insert(rocks, r)
				end
			end
		end
	end

	-- debris: dirt chunks thrown at the slam, moved in story time so they hang in the slow motion
	type Chunk = { part: BasePart, vel: Vector3, spin: Vector3, rest: boolean }
	local chunks: { Chunk } = {}
	local function throwDebris()
		local rng = Random.new(math.floor(startTime * 10))
		-- Blender rocks (D:\osmels-Games\Assets\Debris\DropRocks_v01.fbx) once imported to Assets.DropRocks; boxes until then
		local set = ReplicatedStorage.Assets:FindFirstChild("DropRocks")
		local rocks = {}
		if set then
			for _, r in set:GetDescendants() do
				if r:IsA("MeshPart") then
					table.insert(rocks, r)
				end
			end
		end
		for _ = 1, if ShipLight.lowQuality() then 6 else 14 do
			local s = rng:NextNumber(0.5, 1.5)
			local p: BasePart
			if #rocks > 0 then
				p = rocks[rng:NextInteger(1, #rocks)]:Clone()
				p.Size *= s / math.max(p.Size.X, p.Size.Y, p.Size.Z)
			else
				p = Instance.new("Part")
				p.Size = Vector3.new(s, s * rng:NextNumber(0.5, 0.9), s * rng:NextNumber(0.6, 1))
			end
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = "Chunk", true, false, false, false
			p.Material, p.Color = if rng:NextNumber() < 0.5 then Enum.Material.Mud else Enum.Material.Rock, DIRT:Lerp(Color3.fromRGB(60, 50, 42), rng:NextNumber())
			local a = rng:NextNumber(0, math.pi * 2)
			local dir = right * math.cos(a) + front * math.sin(a)
			p.CFrame = CFrame.new(ground + dir * 3 + up * 0.5) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
			p.Parent = fx
			table.insert(chunks, { part = p, vel = dir * rng:NextNumber(12, 26) + up * rng:NextNumber(14, 30), spin = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8)), rest = false })
		end
	end

	-- every sound of the film, so a skip can let them all go
	local sounds: { SoundRecipes.Handle } = {}
	local function sfx(name: string, at: Instance?, gain: number?, swell: number?): SoundRecipes.Handle
		local h = SoundRecipes.play(name, at, gain, swell)
		table.insert(sounds, h)
		return h
	end
	local wind: SoundRecipes.Handle? = nil
	local bed: SoundRecipes.Handle? = nil
	local roar: SoundRecipes.Handle? = nil
	local hatchVel = front * 10 + up * 26 - right * 8 -- up and to the left: lands ~12 studs out, inside the eject framing
	local hatchFlight = 0
	local hatchCF: CFrame? = nil
	local hatchRest = false
	local doorStart = CFrame.identity
	local reduced = GuiService.ReducedMotionEnabled
	local vapor = if flash and kind == "full" then cloudPass(flash, dim, reduced) else nil

	-- Speed never drops to zero before contact: the fall keeps accelerating (600 -> 160 studs,
	-- ~220 studs/s at the end), the burn brakes it hard, and it still hits at ~60 studs/s.
	local function capsuleHeight(s: number): number
		if kind == "full" then
			if s < T.braking then
				local x = clamp01((s - T.fallFrom) / (T.braking - T.fallFrom))
				return 600 - 440 * x ^ 1.5
			end
			-- Hermite from (160, fall's end speed) to (0, -60 studs/s) over the burn
			local u, dur = clamp01((s - T.braking) / (T.impact - T.braking)), T.impact - T.braking
			local v0 = 1.5 * 440 / (T.braking - T.fallFrom)
			local h00, h10, h11 = 2 * u ^ 3 - 3 * u ^ 2 + 1, u ^ 3 - 2 * u ^ 2 + u, u ^ 3 - u ^ 2
			return math.max(0, 160 * h00 - v0 * dur * h10 - 60 * dur * h11)
		end
		return 90 * (1 - clamp01(s / T.impact)) -- short/supply: last stretch, constant speed
	end

	-- a partner's pod takes its own line; your own keeps the path its shots are framed on
	local vary: DropRules.Variation = if own then { side = 0, roll = 0, phase = 0 } else DropRules.variation(startTime)
	local function podPos(s: number): Vector3
		local off = Vector3.zero
		if kind == "full" and s < T.braking then
			local x = clamp01((s - T.fallFrom) / (T.braking - T.fallFrom))
			off = (right * vary.side - front * 260) * (1 - x) ^ 2 -- comes in from far behind, flattening to vertical
		end
		return landCF.Position + up * capsuleHeight(s) + off
	end
	local function podCF(s: number): CFrame
		if set and s < T.reentry then
			return set.stage * DropFilm.pod(s)
		end
		local p = podPos(s)
		local v = podPos(s + 0.02) - p
		local axis = if s < T.impact and v.Magnitude > 1e-3 then -v.Unit else up -- shield leads the way
		local side = (right - axis * right:Dot(axis)).Unit -- square to the axis when the path leans sideways
		return CFrame.fromMatrix(p, side, axis) * CFrame.Angles(0, vary.roll * (1 - smooth(s / T.impact)), 0)
	end

	-- amp: studs the picture jumps at its worst
	local function shake(amp: number, dur: number)
		if rig then
			(rig :: CineCamera.Rig).kick(amp, dur, Workspace:GetServerTimeNow())
		end
	end

	-- avatar root and pose by story time
	local face = CFrame.lookAt(Vector3.zero, front)
	-- after landing he turns 40 degrees away from the camera side, so the rifle reads in profile, not end-on
	local aimFace = CFrame.lookAt(Vector3.zero, front * math.cos(math.rad(30)) - right * math.sin(math.rad(30)))
	local landPos = ground + front * STEP_OUT
	local sill = (landCF * CFrame.new(0, 3.66, -3.4)).Position + up * 1.85 -- crouched, loaded to jump
	local landing: DropActor.Clip? = if own then DropActor.landing(T) else nil
	local touch = if landing then DropActor.reach(landing(T.land)) else 0
	local reveal = math.max(T.cut, T.jump - 0.15)
	local function avatarAt(s: number): CFrame
		if s < T.land then -- the jump: an arc out of the hatch, falling fast at the end
			local u = clamp01((s - T.jump) / (T.land - T.jump))
			local brace = 1 - Cine.smooth(reveal, T.jump, s)
			local launch = sill + up * (0.23 * brace) - front * (0.36 * brace)
			-- A short push off the sill and a constant-gravity arc into the lead foot.
			return CFrame.new(launch:Lerp(landPos + up * touch - front * 0.28, u) + up * (2.8 * u * (1 - u))) * face
		end
		return CFrame.new(landPos - front * (0.28 * (1 - clamp01((s - T.land) / DropActor.sink(T))) ^ 2) + up * DropActor.reach((landing :: DropActor.Clip)(s))) * -- his legs carry him, so the boots stay on the sand
			 face:Lerp(aimFace, Cine.smooth(T.rise, T.stand, s))
	end

	-- ===== the beats =====
	-- Your own drop sounds flat: its cameras sit up to 300 studs out, where a sound placed on the pod is too quiet to
	-- hear. A partner's pod keeps its place in the world. Long sounds start under the shot before theirs and end under the
	-- one after it, so the picture cuts and the sound doesn't.
	if far then
		local D, F = DropRide.T, DropFilm.T
		timeline.at(D.start, function()
			bed = sfx("SpaceBed", nil, nil, 1.2)
		end)
		if ride then
			-- Match the boot plants to the bob minima in DropActor.board.
			local board = DropActor.BOARD
			for i = 1, 4 do
				timeline.at(board.start + i / 3.6, function()
					sfx(if i % 2 == 0 then "DeckR" else "DeckL", nil, 0.9)
					if i % 2 == 1 then sfx("Webbing", nil, 0.65) end
				end)
			end
			timeline.at(board.plant, function()
				sfx("DeckL", nil, 1.25)
				sfx("Pack")
			end)
			timeline.at(board.sat, function()
				sfx("Brace")
				sfx("Sling")
			end)
			timeline.at(D.slam, function()
				sfx("HatchSeal")
				shake(0.07, 0.4)
			end)
			timeline.at(D.harness, function()
				sfx("HarnessLock")
				shake(0.03, 0.25)
			end)
			timeline.at(D.release, function()
				if ride then
					ride.release()
				end
				sfx("CapsuleRelease")
				sfx("SteamHiss", nil, 0.6)
				shake(0.14, 0.7) -- carries over the cut to the outside
			end)
			timeline.at(D.chase - 0.6, function()
				roar = sfx("ChuteRide", nil, nil, 0.35)
			end)
		end
		timeline.at(F.out - 0.1, function()
			SoundRecipes.fade(roar, 0.9)
			sfx("ChuteExit")
			shake(0.6, 0.9)
		end)
		timeline.at(F.pass - 0.1, function()
			sfx("PassBy")
		end)
		timeline.at(DropFilm.PASS_AT + 0.05, function()
			shake(0.45, 0.8)
		end)
		-- The first rush peaks as we enter the bank, the second as the lens clears.
		timeline.at(T.reentry - 0.23, function()
			wind = sfx("CloudRush", nil, 1, 0.21)
			local pressure = (wind :: SoundRecipes.Handle).players[1]
			if pressure then
				TweenService:Create(pressure, TweenInfo.new(1.05), { PlaybackSpeed = 1.23 }):Play()
			end
		end)
		timeline.at(T.reentry + 0.54, function()
			sfx("CloudBreak")
		end)
		timeline.at(T.braking + 0.04, function()
			SoundRecipes.fade(wind, 0.34)
		end)
		timeline.at(T.reentry - 0.1, function()
			SoundRecipes.fade(bed, 1.4) -- rolls on under the white flash and into the sky
			SoundRecipes.fade(roar, 1.2)
		end)
	end
	if kind == "full" then
		timeline.at(T.space - 0.5, function()
			roar = sfx("CapsuleReentry", if own then nil else hull, nil, 1.1)
		end)
		timeline.at(T.braking - 0.05, function()
			roar = sfx("CapsuleBurn", if own then nil else hull, nil, 0.12)
		end)
		timeline.at(T.impact - 0.15, function()
			SoundRecipes.fade(roar, 0.13) -- a breath of silence makes the slam hit harder
		end)
	end
	if own and kind == "full" then
		local low = T.braking
		while capsuleHeight(low) > 32 do
			low += 0.02
		end
		timeline.at(low, function()
			wash:Emit(if dim then 8 else 20)
		end)
	end
	timeline.at(T.impact, function()
		sfx("CapsuleImpact", if own then nil else base, if own then 0.8 else 1)
		groundHit(base, 9, if dim then 0.5 else 1, false, function(e)
			table.insert(emitters, e)
		end)
		throwDebris()
		shake(0.92, 0.58)
	end)
	timeline.at(T.impact, function()
		for _, r in rocks do
			r:Destroy()
		end
		table.clear(rocks)
	end, true)
	timeline.at(T.impact + 0.4, function()
		sfx("SteamHiss", if own then nil else hull, if own then 0.5 else 1)
	end)
	timeline.at(T.eject, function()
		sfx("DoorBlast", if own then nil else hatch.PrimaryPart or hull, if own then 0.6 else 1)
		shake(0.4, 0.7)
		for i = 1, 4 do
			local a = hull:FindFirstChild("EjectBolt" .. i)
			if a then
				sheet(emitters, a, Sheets.SPARK, {
					Color = ColorSequence.new(Color3.fromRGB(255, 220, 165), HEAT), LightEmission = 1, LightInfluence = 0, Brightness = 2.5, Lifetime = NumberRange.new(0.12, 0.4), Speed = NumberRange.new(20, 58), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -50, 0),
					Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(2), Size = NumberSequence.new(0.3, 0),
				}):Emit(if dim then 7 else 14)
				sheet(emitters, a, Sheets.SMOKE, {
					Color = ColorSequence.new(Color3.fromRGB(215, 215, 220)), LightInfluence = 0.8, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(4, 10), SpreadAngle = Vector2.new(50, 50), Drag = 3, Rotation = NumberRange.new(0, 360),
					Size = ns({ { 0, 0.4 }, { 1, 2 } }), Transparency = ns({ { 0, 0.3 }, { 1, 1 } }),
				}):Emit(2)
			end
		end
	end)
	timeline.at(T.eject, function()
		doorStart = hatch:GetPivot()
		local height = math.max(0, doorStart.Position.Y - ground.Y - 0.4)
		hatchFlight = (26 + math.sqrt(26 ^ 2 + 140 * height)) / 70
		hatchCF = doorStart
	end, true)
	if own then
		timeline.at(reveal, function()
			sfx("Brace")
		end)
		timeline.at(T.jump, function()
			sfx("DeckL", nil, 1.35)
			sfx("Webbing")
		end)
		timeline.at(T.rise, function()
			sfx("Pack")
		end)
		timeline.at(T.land, function()
			sfx("BootsLand")
			shake(0.05, 0.35)
			for _, e in scuffs do
				e:Emit(if dim then 3 else 7)
			end
		end)
		timeline.at(T.draw, function()
			sfx("Sling")
			sfx("GunReady")
		end)
	end

	local function step()
		if timeline.state == "done" then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local t = now - startTime
		local s = DropRules.storyTime(mapKind, t)
		local speed = DropRules.storySpeed(mapKind, t)
		local freeze = if own then player:GetAttribute("QA_DropFreeze") :: number? else nil -- QA only: hold one frame
		if freeze then
			s, speed = freeze, 0
		end
		local ds = if lastS >= 0 then math.clamp(s - lastS, 0, 0.1) else 0
		for _, e in emitters do
			e.TimeScale = speed
		end
		-- capsule: the thicker the air, the more it shudders; the hit rocks it and it settles
		local h = capsuleHeight(s)
		local air = 0.02 * Cine.smooth(lit, lit + grow, s) * (1 - Cine.smooth(T.impact - 0.1, T.impact, s))
		local cloudTime = s - T.reentry
		local cloud = if kind == "full" then Cine.smooth(-0.26, 0.06, cloudTime) * (1 - Cine.smooth(0.86, 1.32, cloudTime)) else 0
		local veil = cloud * (0.28 + 0.67 * Cine.smooth(0.46, 0.76, cloudTime))
		local gust = cloud * (0.65 + 0.35 * math.sin(cloudTime * 16))
		air += gust * 0.034
		local rock = math.rad(2.3) * Cine.ring(s - T.impact, 2.7, 8)
		local wobble = CFrame.Angles(math.sin(s * 9 + vary.phase) * air + rock, 0, math.cos(s * 7 + vary.phase) * air - rock * 0.6)
		local staged = set ~= nil and s < T.reentry
		capsule:PivotTo(if staged or s >= T.fallFrom or kind ~= "full" then podCF(s) * wobble else landCF + up * 2000)
		if set and not staged then -- under the white flash: from here on the pod is over the beach
			set.destroy()
			set = nil
		end
		local indoors = own and ride ~= nil and s < 0
		if carrier then
			if s >= DropFilm.T.pass then
				carrier:Destroy()
				carrier = nil
			else
				carrier.Parent = if indoors then nil else fx
			end
		end
		if indoors and ride then
			local cf = ride.pod(s)
			capsule:PivotTo(cf)
			ride.step(s, cf)
			local hinge = CFrame.new(0, 10.55, -3.35)
			hatch:PivotTo(cf * hinge * CFrame.Angles(math.rad(99) * DropRide.hatch(s), 0, 0) * hinge:Inverse() * hatchLocal)
		elseif ride and s >= 0 then
			hatch:PivotTo(capsule:GetPivot() * hatchLocal)
			ride.destroy()
			ride = nil
		end
		tail.step(s)
		wake.step(podCF, s)
		smokeTrail.Enabled = not staged and s >= math.max(T.reentry, lit + 0.1) -- it stays on: a landed pod lays no more of it, and what hangs there thins out
		-- the beach lights up as it comes in, before the hit
		slamLight.Brightness = if s >= T.impact then 2 * (1 - clamp01((s - T.impact) / 0.6)) elseif kind == "full" and not staged then 1.6 * clamp01(1 - h / 170) ^ 2 else 0
		rim.Brightness = if s >= T.cut then 1.8 * smooth((s - T.cut) / 0.46) else 0
		timeline.step(s)
		-- hatch flight and debris: ballistic in story time, so slow motion slows them too
		if hatchCF and not hatchRest then
			-- Evaluate from release, so a slow frame never shifts the hatch into the exit path.
			local age = math.clamp(s - T.eject, 0, hatchFlight)
			local pos = doorStart.Position + hatchVel * age - up * (35 * age ^ 2)
			local spin = doorStart.Rotation * CFrame.Angles(-age * 9, 0, 0)
			local flat = CFrame.lookAt(Vector3.zero, up, front)
			hatchCF = CFrame.new(pos) * spin:Lerp(flat, Cine.smooth(hatchFlight - 0.16, hatchFlight, age))
			hatchRest = age >= hatchFlight
		end
		if hatchCF then
			hatch:PivotTo(hatchCF :: CFrame)
		end
		for _, c in chunks do
			if not c.rest then
				c.vel -= up * 60 * ds
				local p = c.part.Position + c.vel * ds
				if p.Y <= ground.Y + c.part.Size.Y * 0.3 and c.vel.Y < 0 then
					p = Vector3.new(p.X, ground.Y + c.part.Size.Y * 0.3, p.Z)
					c.rest = true
				end
				c.part.CFrame = CFrame.new(p) * (c.part.CFrame - c.part.Position) * CFrame.Angles(c.spin.X * ds, c.spin.Y * ds, c.spin.Z * ds)
			end
		end
		-- avatar copy and gun
		if avatar then
			local seen = s >= reveal or (indoors and s < DropRide.T.drop)
			if seen ~= avatarSeen then
				avatarSeen = seen
				for _, d in (avatar :: Model):GetDescendants() do
					if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and not d:FindFirstAncestor("Gun") then
						d.LocalTransparencyModifier = if seen then 0 else 1
					end
				end
			end
			local root = (avatar :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local pose: DropActor.Pose
				if indoors and ride and seatAtt then
					local pod = capsule:GetPivot()
					root.CFrame = ride.soldier(s, CFrame.new(seatAtt.WorldPosition + pod.UpVector * 0.9 - pod.LookVector * 0.4) * pod.Rotation)
					pose = DropActor.board(s)
				else
					root.CFrame = avatarAt(s)
					pose = (landing :: DropActor.Clip)(s)
				end
				local swing = CFrame.new(0, 1.1, 0) * CFrame.Angles(math.rad(DropActor.slack(if indoors then DropActor.board else landing :: DropActor.Clip, s)), 0, 0) * CFrame.new(0, -1.1, 0)
				for w, rest in packs do
					w.C0 = CFrame.new(rest.Position) * swing * rest.Rotation
				end
				for name in joints do
					local d = pose[name]
					currentPose[name] = if d then CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(d.Z)) else CFrame.identity
				end
			end
			if s >= reveal and not gunOn and gunJoint then
				gunOn = true
				if gunModel then
					for _, p in (gunModel :: Instance):GetDescendants() do
						if p:IsA("BasePart") then
							p.LocalTransparencyModifier = 0
						end
					end
				end
			end
			if s >= T.draw and not gunAnimTried and avatar and CinematicAssets.gunRaiseAnim ~= "" then
				gunAnimTried = true
				local animator = (avatar :: Model):FindFirstChildWhichIsA("Animator", true)
				if animator then
					local a = Instance.new("Animation")
					a.AnimationId = CinematicAssets.gunRaiseAnim
					local ok, track = pcall(animator.LoadAnimation, animator, a)
					if ok and track then
						gunAnim = track
						track:Play(0.1)
					end
				end
			end
			if gunJoint and not gunAnim then
				local x = clamp01((s - T.draw) / math.max(0.01, T.ready - T.draw))
				holdW = 0.55 + 0.45 * smooth(math.min(1, x * 1.25))
				drawPose, elbowOpening = GunRig.drawC0(aimC0, x)
				-- Counter the chest pitch while the knees fold so the muzzle clears the sand.
				local carry = Cine.smooth(T.jump, T.land, s) * (1 - Cine.smooth(T.rise, T.stand, s))
				if carry > 0 then
					drawPose = CFrame.new(0, 0.19 * carry, 0) * CFrame.Angles(0.42 * carry, 0, 0) * drawPose
				end
				-- Hands follow the grip through compression, rebound, then the deliberate raise.
				if s >= T.land and s < T.draw then
					local age = (s - T.land) / (T.draw - T.land)
					local load = math.sin(2 * math.pi * age) * (1 - age) ^ 3
					drawPose = CFrame.new(0, -0.11 * load, 0.08 * load) * CFrame.Angles(-0.07 * load, 0, 0.04 * load) * drawPose
					elbowOpening += 0.12 * load
				end
				if s > T.ready then
					local breath, flex = GunRig.breathe(s - T.ready)
					drawPose *= breath
					elbowOpening = flex
				end
				if not hold then (gunJoint :: Motor6D).C0 = drawPose end
			end
		end
		-- camera (own drop). Each shot: a lens in mm (full-frame equivalent), a focus point, a feel.
		if own then
			local id, pos, look, mm = "", Vector3.zero, Vector3.zero, 35
			local basis: CFrame? = nil -- a shot that sets its own camera axes (rotation only)
			local focus: Vector3? = nil
			local dof = { 0, 0, 0 } -- in-focus radius, far blur, near blur
			local hand, lag, rough = 0.1, 0, false -- see CineCamera.Frame
			local p = capsule:GetPivot().Position
			if indoors and ride then
				local shot = DropRide.shot(s, lane)
				local cf = ride.ship * shot.cf
				id, pos, look, mm, hand, basis = shot.id, cf.Position, p, shot.mm, shot.hand, cf.Rotation
				if id == "board" or id == "seal" then
					focus, dof = p + up * 7, { 7, 0.16, 0.1 }
				elseif id == "lock" then
					local pod = capsule:GetPivot()
					cf = pod * DropRide.lockCam(s)
					pos, basis = cf.Position, cf.Rotation
					-- racks from the harness coming down to his visor
					focus, dof = (pod * CFrame.new(0, 6.4 + 1.8 * Cine.smooth(DropRide.T.harness - 0.05, DropRide.T.harness + 0.25, s), -0.6)).Position, { 0.9, 0.2, 0.25 }
				elseif id == "chase" or id == "mouth" then
					rough = true
					hand *= Cine.smooth(5, 60, DropRide.speed(s)) -- the faster, the rougher
				end
			elseif set and s < T.reentry then
				-- EXIT, PASS, ENTRY: DropFilm places the camera on the stage
				local shot = DropFilm.shot(s)
				local cf = set.stage * shot.cf
				id, pos, look, mm, hand, basis = shot.id, cf.Position, p, shot.mm, shot.hand, cf.Rotation
				rough = id == "entry" -- grows with the heat: DropFilm
			elseif kind == "full" and cloudTime < 0.78 then
				-- Ride just off the heat shield. Pull away as the second cloud hides the cut.
				id, rough = "cloud", true
				local u = smooth(cloudTime / 0.78)
				local drift = if reduced then 0 else gust
				pos = p + right * (22 + 10 * u) - front * (10 - 15 * u) + up * (3 - 11 * u)
				look = p + up * (6.3 - 0.6 * u + drift * 0.24 * math.sin(25 * cloudTime))
				mm, hand = 22 + 5 * u, 0.28 + 1.2 * gust
				basis = CFrame.lookAt(pos, look).Rotation * CFrame.Angles(0, 0, math.rad(drift * (3.5 * math.sin(8 * cloudTime) + 0.9 * math.sin(34 * cloudTime))))
			elseif s < T.impact then
				-- Track the real position through the turn, leading down toward the horizon.
				id = "herowide"
				pos = BEACH_CAM(spot)
				local angle, lens = DropFilm.beachLens(h)
				local flat = (p - pos) * Vector3.new(1, 0, 1)
				look, mm, hand = pos + flat + up * (flat.Magnitude * math.tan(angle)), lens, 0.19 + 0.75 * gust
				rough = cloud > 0
			elseif s < T.impact + T.slam then
				-- 6 SLAM, 35 to 30 mm low: punched in, easing back through the slow motion
				id = "slam"
				local u = (s - T.impact) / T.slam
				pos = (ground + front * 18 + right * 14 + up * 0.9):Lerp(ground + front * 16 + right * 12.5 + up * 1, u)
				look = ground + up * (5.1 - (if reduced then 0 else 0.55 * Cine.ring(s - T.impact, 4, 9)))
				mm, focus, dof, hand = 30 + 5 * (1 - smooth(u)), ground + up * 4, { 8, 0.3, 0.5 }, 0.5 * (1 - u) ^ 2
				rough = true
			elseif s < T.cut then
				-- 7 HATCH, 35 mm three-quarters: focus on the hatch, the steam in front soft; slow push, then the eject
				id = "hatch"
				local u = smooth((s - T.impact - T.slam) / math.max(0.01, T.cut - T.impact - T.slam))
				pos = (ground + right * 12 + front * 15 + up * 5):Lerp(ground + right * 10.5 + front * 13 + up * 5.3, u)
				look, mm, focus, dof, hand = doorRest, 35, doorRest, { 4, 0.35, 0.55 }, 0.15
			else
				-- Follow the whole jump from the hatch side, then close in as the rifle rises.
				id = "hero"
				local travel = Cine.smooth(reveal, T.land + 0.11, s)
				local u = Cine.smooth(T.land + 0.12, T.ready, s)
				local push = Cine.smooth(T.stand, T.finish, s)
				local target = landPos - front * (2.6 * (1 - travel))
				pos = landPos + front * (10.8 - 2.1 * push) + right * (9 - 3.7 * u) + up * (2.5 - 1.2 * travel + 2.3 * u)
				look = target + up * (4.1 - 2.05 * travel + 1.82 * u)
				mm, focus, dof, hand, lag = 30 + 10 * u, target + up * (3.8 - 1.4 * travel + 1.85 * u), { 2.6, 0.32, 0.08 }, 0.09, 19
			end
			if id == "slam" or id == "hatch" or id == "hero" then
				-- Leave headroom for handheld shake on uneven landing sites.
				local floor = Workspace:Raycast(pos + up * 15, -up * 30, terrainOnly)
				if floor then
					local clearance = if id == "hero" then 0.65 else 1.85
					pos += up * math.max(0, floor.Position.Y + clearance - pos.Y)
				end
			end
			local dt = math.max(ds / math.max(speed, 0.05), 1 / 240)
			-- the engine culls and lights around the Focus: left on the ground, low graphics never drew the pod in space
			local around = focus or (if set and not indoors then (set.stage * CFrame.new(DropFilm.middle(s))).Position else p)
			local cf = (rig :: CineCamera.Rig).apply({ id = id, pos = pos, look = look, basis = basis, mm = mm, hand = hand, rough = rough, lag = lag, focus = around }, now, dt)
			if dofFx then
				local d = dofFx :: DepthOfFieldEffect
				d.Enabled = focus ~= nil
				if focus then
					d.FocusDistance, d.InFocusRadius, d.FarIntensity, d.NearIntensity = ((focus :: Vector3) - pos).Magnitude, dof[1], dof[2], dof[3]
				end
			end
			if set and not indoors then
				set.step(s, cf)
			end
			local g = CinematicGrade.shot(id, (s - T.space) / (T.reentry - T.space)) -- tune the look in Shared/Rules/CinematicGrade
			if raysFx then
				raysFx.Enabled = g.space == nil -- they wash the black of space blue
			end
			for k, v in g.space or baseLight do
				(Lighting :: any)[k] = v
			end
			if indoors then
				-- the grade's own light: the room and its lamps
			elseif id == "exit" then
				-- Cold planetary bounce on the ship's underside, falling off as the pod leaves it.
				local bounce = Color3.fromRGB(138, 157, 181):Lerp(Color3.fromRGB(60, 72, 92), smooth((s - 0.6) / 1.5))
				Lighting.Ambient, Lighting.OutdoorAmbient = bounce, bounce
			elseif id == "hero" then
				Lighting.Ambient = Lighting.Ambient:Lerp(Color3.fromRGB(150, 162, 177), 0.34)
			elseif id == "pass" then
				-- Earthlight on the rear cap as the silhouette crosses the dark hemisphere.
				local bounce = Color3.fromRGB(60, 68, 84):Lerp(Color3.fromRGB(98, 115, 142), smooth((s - 2.9) / 1.2))
				Lighting.Ambient, Lighting.OutdoorAmbient = bounce, bounce
			elseif g.space and dim then -- keep the shadow side readable without local lamps
				Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(59, 66, 82), Color3.fromRGB(59, 66, 82)
			end
			if atmo then
				atmo.Density, atmo.Haze = baseDensity * g.atmosphere, baseHaze * g.atmosphere
			end
			-- night (black sky, stars) only without the space sky: the skybox shows stars at any hour, so with it
			-- the shot's own sun lights the pod and the planet
			local sun = if spaceSky then g.sun else nil
			local clock = if sun then sun.clock elseif g.clock == "night" then 0 else baseClock
			if Lighting.ClockTime ~= clock then
				Lighting.ClockTime = clock
				Lighting.GeographicLatitude = if sun then sun.latitude else baseLatitude
			end
			if spaceSky then -- the space sky stands in for the map's sky during the space shots
				local want = g.clock == "night" or id == "chase" or id == "mouth" -- up already in the tube: its pictures take half a second to come
				if want and spaceSky.Parent ~= Lighting then
					if mapSky then
						mapSky.Parent = nil
					end
					spaceSky.Parent = Lighting
				elseif not want and spaceSky.Parent then
					spaceSky.Parent = nil
					if mapSky then
						mapSky.Parent = Lighting
					end
				end
			end
			Lighting.ExposureCompensation = baseExposure + g.exposure - 0.32 * veil + 0.15 * cloud * Cine.smooth(0.8, 1.1, cloudTime)
			local cc = grade[1] :: ColorCorrectionEffect?
			if cc then
				cc.Brightness, cc.Contrast, cc.Saturation, cc.TintColor = g.brightness + 0.045 * veil, g.contrast - 0.24 * veil, g.saturation - 0.28 * veil, g.tint:Lerp(Color3.fromRGB(255, 232, 200), veil)
			end
			if flash then -- the white-flash cut from the entry to the live landing, then the pop of the hit
				local white = if kind == "full" then CinematicGrade.flash(s, T.reentry) else 0
				if s >= T.impact then
					white = (if reduced then 0.06 else 0.18) * (1 - clamp01((s - T.impact) / 0.16)) ^ 2
				end
				local wipe = if kind == "full" then Cine.smooth(0.64, 0.76, cloudTime) * (1 - Cine.smooth(0.8, 1.05, cloudTime)) else 0
				local screen = flash :: Frame
				screen.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(172, 156, 128), cloud)
				screen.BackgroundTransparency = 1 - math.max(white, 0.34 * veil, wipe)
				if vapor then vapor(cloudTime, cloud) end
			end
			if clip then -- optional pre-rendered entry: plays under the flash, else the live shots show
				local v = clip :: VideoFrame
				if s < T.reentry and v.IsLoaded and (v.Playing or s < CinematicAssets.clipLoadTimeout) then
					if not v.Playing then
						v.TimePosition = s -- late load: join at the current story time
						v:Play()
					end
					v.Visible = true
				else
					v.Visible = false
					if v.Playing then
						v:Pause()
					end
				end
			end
			-- opens from black, ends in black, and a skip goes to black without waiting for the server
			local age = os.clock() - opened
			local black = math.max(1 - Cine.smooth(0.05, 0.5, age), Cine.smooth(T.finish - 0.3, T.finish - 0.02, s), if skippedAt then clamp01((os.clock() - skippedAt) / 0.15) else 0)
			;(dip :: Frame).BackgroundTransparency = 1 - black
			for _, bar in bars do
				bar.Size = UDim2.fromScale(1, 0.09 * Cine.smooth(0, 0.6, age))
			end
		end
		lastS = s
	end

	local renderName = "DropCinematic" .. tostring(startTime)
	RunService:BindToRenderStep(renderName, Enum.RenderPriority.Camera.Value + 1, function()
		local ok, err = pcall(step)
		if not ok then
			warn("[Drop] " .. tostring(err))
		end
	end)

	local function stopCinematicOnly()
		if ride then
			ride.destroy()
			ride = nil
		end
		if carrier then carrier:Destroy() carrier = nil end
		for _, inst in { gui, skipGui } :: { Instance? } do
			if inst then
				inst:Destroy()
			end
		end
		gui, skipGui = nil, nil
		for _, g in hidden do
			g.Enabled = true
		end
		table.clear(hidden)
		for _, e in grade do
			e:Destroy()
		end
		table.clear(grade)
		if poseConn then
			(poseConn :: RBXScriptConnection):Disconnect()
			poseConn = nil
		end
		avatarCancelled = true
		if avatar then
			(avatar :: Model):Destroy()
			avatar = nil
		end
		if own then
			if set then
				set.destroy()
				set = nil
			end
			for k, v in baseLight do
				(Lighting :: any)[k] = v
			end
			Lighting.ExposureCompensation = baseExposure
			Lighting.ClockTime, Lighting.GeographicLatitude = baseClock, baseLatitude
			if spaceSky then
				spaceSky:Destroy()
				spaceSky = nil
				if mapSky then
					mapSky.Parent = Lighting
				end
			end
			if atmo then
				atmo.Density, atmo.Haze = baseDensity, baseHaze
			end
			if mapDof then
				mapDof.Enabled = mapDofOn
			end
			if touchWas ~= nil then
				GuiService.TouchControlsEnabled = touchWas
			end
			if rig then
				(rig :: CineCamera.Rig).release(front)
			end
			-- fade up from black into first person, so the switch isn't a jump cut
			local fade = Instance.new("ScreenGui")
			fade.Name, fade.IgnoreGuiInset, fade.ResetOnSpawn, fade.DisplayOrder = "DropFade", true, false, 60
			local black = Instance.new("Frame")
			black.BackgroundColor3, black.BorderSizePixel, black.Size = Color3.new(0, 0, 0), 0, UDim2.fromScale(1, 1)
			black.Parent = fade
			fade.Parent = player.PlayerGui
			local tw = TweenService:Create(black, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
			tw.Completed:Once(function()
				fade:Destroy()
			end)
			tw:Play()
		end
	end

	timeline.own(function()
		RunService:UnbindFromRenderStep(renderName)
	end)
	timeline.own(stopCinematicOnly)

	local function finishAll()
		if not timeline.finish() then
			return
		end
		local flying = lastS < T.impact -- skipped before the landing: nothing in the sky may follow it down
		tail.drain(if flying then 0 else 1.5)
		if flying then
			smokeTrail.Enabled = false
			smokeTrail:Clear()
		end
		for _, e in emitters do
			e.TimeScale = 1
			if flying then
				e:Clear()
			end
		end
		for _, h in sounds do
			SoundRecipes.fade(h, if flying then 0.35 else 1.2)
		end
		TweenService:Create(rim, TweenInfo.new(0.4), { Brightness = 0 }):Play() -- it lit the first-person gun teal until the capsule sank
		-- leave the landed capsule (and hatch) a few seconds, then sink and remove it
		capsule:PivotTo(landCF)
		if T.eject < math.huge then
			local rest = ground + front * 9 + up * 0.4
			hatch:PivotTo(if hatchRest and hatchCF then hatchCF :: CFrame else CFrame.lookAt(rest, rest + up))
		end
		task.delay(SINK_AFTER, function()
			local t0 = os.clock()
			local hatchFrom = hatch:GetPivot()
			while os.clock() - t0 < 3 and capsule.Parent do
				local k = smooth((os.clock() - t0) / 3)
				capsule:PivotTo(landCF - up * 14 * k)
				hatch:PivotTo(hatchFrom - up * 3 * k)
				for _, c in chunks do
					c.part.Position -= up * 0.03
				end
				task.wait()
			end
			capsule:Destroy()
			fx:Destroy()
		end)
	end

	-- observers and supply: finish on the timeline; own drop: finish when the server lands us
	local run: Run = { stop = finishAll }
	if own then
		timeline.own(player:GetAttributeChangedSignal("Dropping"):Connect(function()
			if not player:GetAttribute("Dropping") then
				finishAll() -- a skip or an early land: jump to the landed state
			end
		end))
		-- whatever fails, the camera comes back: timed from the drop's start on the server clock
		task.delay(math.max(0, startTime + DropRules.MAX_WAIT + 1 - Workspace:GetServerTimeNow()), finishAll)
	else
		local total = DropRules.DURATION[kind] or DropRules.DURATION.short
		task.delay(math.max(0, total - (Workspace:GetServerTimeNow() - startTime)) + 0.1, finishAll)
	end
	return run
end

-- A CapsuleDrop fired before this script connected is queued by Roblox and delivered on connect.
Net.listen("CapsuleDrop", function(owner: Player?, kind: string, spot: CFrame, startTime: number)
	if typeof(spot) ~= "CFrame" or typeof(startTime) ~= "number" then
		return
	end
	if owner == player then
		player:SetAttribute("QA_DropLag", Workspace:GetServerTimeNow() - startTime) -- how late this client heard of its drop
	end
	if owner == player then
		-- heard late (slow join, hitch): the server already landed us and no change of
		-- Dropping is coming, so don't take the camera and controls (Dropping is set before the event fires)
		if not player:GetAttribute("Dropping") then
			return
		end
		if ownRun then
			(ownRun :: Run).stop()
		end
		ownRun = play(kind, spot, startTime, true)
	else
		play(kind, spot, startTime, false)
	end
end)

-- QA only (off unless the attribute is set): replay your drop locally, for frame checks with QA_DropFreeze.
player:GetAttributeChangedSignal("QA_DropPreview"):Connect(function()
	local kind = player:GetAttribute("QA_DropPreview") :: string?
	local spots = Workspace:FindFirstChild("OutpostArena") and (Workspace :: any).OutpostArena:FindFirstChild("DropSpots")
	local spot = spots and spots:FindFirstChild("DropSpot1") :: BasePart?
	if kind == "partner" and spot then -- a teammate's pod, as you see it from the ground
		play("full", spot.CFrame, Workspace:GetServerTimeNow(), false)
	elseif (kind == "full" or kind == "short") and spot then
		if ownRun then
			(ownRun :: Run).stop()
		end
		ownRun = play(kind, spot.CFrame, Workspace:GetServerTimeNow(), true)
	end
end)
