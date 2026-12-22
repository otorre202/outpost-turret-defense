--!strict
--[[ Capsule drop cinematic (client). Spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md
	The server owns the clock (DropService). Every shot is placed in STORY time, mapped from
	real time t = server time - DropStart by DropRules.storyTime (slow motion lives there), so a
	late client joins mid-shot and a skip just ends it. Control comes back when the server clears "Dropping".

	SHOT LIST (full drop: 13.2 s real, 12 s story; short drop: 3 s, the ground shots compressed).
	The soldier is unseen until he drops into the boots shot (user, 2026-12-20).
	| story s     | shot          | lens / focus                              | idea                                       |
	|-------------|---------------|-------------------------------------------|--------------------------------------------|
	| 0 - 1.2     | ESTABLISH     | 35 mm                                     | the pod small against the planet's curve   |
	| 1.2 - 2.4   | SPACE         | 85 mm, slow track                         | the pod alone, cold, heading down          |
	| 2.4 - 4.4   | ENTRY         | 120 -> 150, side, planet edge below        | white-hot shield, plasma wake; WHITE FLASH |
	| 4.4 - 7     | HERO WIDE     | 85 -> 50 mm from the beach, focus on pod  | live cut under the flash; the cyan braking |
	|             |               |                                           | burn coming at you                         |
	Look: Shared/Rules/CinematicGrade (per-shot grade, flash curve). Assets: Shared/Config/CinematicAssets
	(sky, planet mesh, flipbooks, optional entry clip, gun-raise animation); empty = the built-in fallback.
	| 7 - 7.45    | SLAM (0.35x)  | 35 mm low, punch-in                       | flash, shockwave, dirt hangs in the air    |
	| 7.45 - 8.6  | HATCH         | 35 mm three-quarters, focus on the hatch  | steam, then the canopy eject (0.5x)        |
	| 8.6 - 9.5   | BOOTS         | 35 mm at ground level, shallow focus      | he drops into frame: only his boots        |
	| 9.5 - 12    | HERO          | focus pulls boots -> face, 35 -> 50 mm    | camera cranes up as he aims at the enemy   |
	Others' drops and supply capsules: fall, slam and eject at their spot, no camera. ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local DropRules = require(Shared:WaitForChild("Rules"):WaitForChild("DropRules"))
local CinematicGrade = require(Shared.Rules:WaitForChild("CinematicGrade"))
local CinematicAssets = require(Shared:WaitForChild("Config"):WaitForChild("CinematicAssets"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local template = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("DropCapsule") :: Model
local GROUND_OFFSET = (template:GetAttribute("GroundOffset") :: number?) or 1.6429

local CYAN = Color3.fromRGB(46, 230, 240)
-- The planet texture is Earth's, so turn its open southern ocean toward both space cameras: from where it
-- sits after a half turn (SEA) to up and a little toward them (SEEN). Drop this once we have our own planet.
local SEA, SEEN = Vector3.new(-0.675, -0.731, -0.095).Unit, Vector3.new(-0.527, 0.766, 0.369).Unit
local PLANET_SIDE = CFrame.fromAxisAngle(SEA:Cross(SEEN).Unit, math.acos(SEA:Dot(SEEN))) * CFrame.Angles(0, math.pi, 0)
local HEAT = Color3.fromRGB(255, 130, 40)
local DIRT = Color3.fromRGB(96, 78, 60)
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SINK_AFTER = 5 -- seconds a landed capsule stays before it sinks away
local STEP_OUT = 6 -- matches DropService: soldier lands 6 studs in front of the hatch
local ARM_JOINTS = { LeftShoulder = true, RightShoulder = true, LeftElbow = true, RightElbow = true, LeftWrist = true, RightWrist = true }

task.spawn(function()
	pcall(ContentProvider.PreloadAsync, ContentProvider, { template, table.unpack(SoundRecipes.templates()) })
end)

-- story-time beats per kind
local TIMES = {
	full = { fallFrom = 0, establish = 1.2, space = 2.4, reentry = 4.4, braking = 5.4, impact = 7, slam = 0.45, eject = 8.2, cut = 8.6, jump = 8.75, land = 9.15, rise = 9.5, stand = 10.2, draw = 10.3, ready = 11.2, finish = 11.96 },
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
-- Re-entry wake (user reference 2026-12-20, a capsule entering the atmosphere): one smooth, continuous wake
-- in layers, white-yellow core -> orange body -> a wide translucent pink-violet fringe (glowing air; not red,
-- red is enemies), spreading as it ages. Trails, not Beams: a trail follows the pod's curved path.
-- w = half width (studs), life = seconds (~107 studs/s in the entry, so the fringe runs ~9 pod lengths).
local WAKE = {
	{ w = 2.2, life = 0.3, glow = 1, spread = 1.3, color = cs({ { 0, 255, 250, 232 }, { 1, 255, 205, 120 } }), alpha = ns({ { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }) },
	{ w = 3.6, life = 0.65, glow = 0.85, spread = 1.8, color = cs({ { 0, 255, 185, 90 }, { 0.5, 255, 120, 45 }, { 1, 205, 80, 70 } }), alpha = ns({ { 0, 0.15 }, { 0.6, 0.55 }, { 1, 1 } }) },
	{ w = 5.5, life = 1.1, glow = 0.5, spread = 2.4, color = cs({ { 0, 255, 175, 150 }, { 0.4, 235, 115, 175 }, { 1, 150, 95, 205 } }), alpha = ns({ { 0, 0.55 }, { 0.5, 0.72 }, { 1, 1 } }) },
}
-- lower down (after the cut): a long dark smoke trail
local SMOKE_TRAIL = { w = 2.4, life = 2.4, glow = 0, spread = 3, color = cs({ { 0, 60, 56, 52 }, { 1, 60, 56, 52 } }), alpha = ns({ { 0, 0.15 }, { 0.35, 0.3 }, { 1, 1 } }) }
-- one trail on the capsule, its attachments placed while the pod sits at `pivot` (across the shield)
local function addTrail(hull: BasePart, pivot: CFrame, st: any, streaks: boolean): Trail
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = hull, hull
	local w = st.w * (if CinematicAssets.trailStreak == "" then 1.7 else 1) -- the stand-in puff fades well inside its edges
	a0.WorldCFrame, a1.WorldCFrame = pivot * CFrame.new(-w, 0.6, 0), pivot * CFrame.new(w, 0.6, 0)
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1, tr.FaceCamera, tr.Enabled = a0, a1, true, false
	if streaks then
		-- fine streaks along the whole wake; until uploaded, the soft puff stretched over it: a bare trail has hard edges
		tr.Texture, tr.TextureMode = if CinematicAssets.trailStreak ~= "" then CinematicAssets.trailStreak else SMOKE_TEX, Enum.TextureMode.Stretch
	else
		tr.Texture, tr.TextureMode = SMOKE_TEX, Enum.TextureMode.Stretch -- wrapped, the puffs read as a string of beads
	end
	tr.Color, tr.Lifetime, tr.LightEmission, tr.Transparency = st.color, st.life, st.glow, st.alpha
	tr.WidthScale = NumberSequence.new(1, st.spread)
	tr.Parent = hull
	return tr
end

local function lowQuality(): boolean
	local ok, q = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	if not ok then
		return false
	end
	if q == Enum.SavedQualitySetting.Automatic then
		-- the default on phones: a touch-only device takes the light path
		local UIS = game:GetService("UserInputService")
		return UIS.TouchEnabled and not UIS.KeyboardEnabled
	end
	return q.Value <= 3
end

-- avatar copy posing (Motor6D or AnimationConstraint: both expose Transform) ------
local POSES: { [string]: { [string]: Vector3 } } = { -- degrees about the joint's X, Y, Z
	sit = { LeftHip = Vector3.new(90, 0, 0), RightHip = Vector3.new(90, 0, 0), LeftKnee = Vector3.new(-90, 0, 0), RightKnee = Vector3.new(-90, 0, 0),
		LeftShoulder = Vector3.new(25, 0, 0), RightShoulder = Vector3.new(25, 0, 0), LeftElbow = Vector3.new(40, 0, 0), RightElbow = Vector3.new(40, 0, 0) },
	stand = {},
	crouch = { Waist = Vector3.new(20, 0, 0), LeftHip = Vector3.new(60, 0, 0), RightHip = Vector3.new(60, 0, 0), LeftKnee = Vector3.new(-100, 0, 0), RightKnee = Vector3.new(-100, 0, 0),
		LeftAnkle = Vector3.new(40, 0, 0), RightAnkle = Vector3.new(40, 0, 0), LeftShoulder = Vector3.new(75, 0, 0), RightShoulder = Vector3.new(75, 0, 0) },
	jump = { LeftHip = Vector3.new(35, 0, 0), RightHip = Vector3.new(15, 0, 0), LeftKnee = Vector3.new(-60, 0, 0), RightKnee = Vector3.new(-30, 0, 0) },
	land = { Waist = Vector3.new(30, 0, 0), LeftHip = Vector3.new(85, 0, 0), RightHip = Vector3.new(50, 0, 0), LeftKnee = Vector3.new(-120, 0, 0), RightKnee = Vector3.new(-110, 0, 0),
		LeftAnkle = Vector3.new(40, 0, 0), RightAnkle = Vector3.new(50, 0, 0) },
}
local function poseCF(pose: { [string]: Vector3 }, joint: string): CFrame
	local d = pose[joint]
	return if d then CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(d.Z)) else CFrame.identity
end

local function makeAvatarCopy(): Model?
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local ok, desc = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	if not ok then
		return nil
	end
	local ok2, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok2 or not model then
		return nil
	end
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
	local T = TIMES[kind] or TIMES.short
	local mapKind = if kind == "full" then "full" else "short"
	local landCF = spot * CFrame.new(0, -GROUND_OFFSET, 0)
	local front, right, up = spot.LookVector, spot.RightVector, Vector3.yAxis
	local ground = spot.Position -- spots sit on the ground
	local emitters: { ParticleEmitter } = {}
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
	local heat = emitter(emitters, shieldAtt, { Flipbook = "none", Texture = SMOKE_TEX, Color = ColorSequence.new(Color3.fromRGB(255, 245, 220), Color3.fromRGB(255, 200, 120)), LightEmission = 0.8, Rate = 0,
		LockedToPart = true, Lifetime = NumberRange.new(0.12, 0.2), Speed = NumberRange.new(0, 0), Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4.2), NumberSequenceKeypoint.new(1, 5) }), -- sits on the shield and wraps it
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }), EmissionDirection = Enum.NormalId.Bottom })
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
	local plasma = emitter(emitters, shieldAtt, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 225, 170)), ColorSequenceKeypoint.new(0.4, HEAT), ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 55, 20)) }),
		LightEmission = 0.7, Rate = 0, Orientation = Enum.ParticleOrientation.VelocityParallel, LockedToPart = true, -- licks up the hull
		Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(30, 45), SpreadAngle = Vector2.new(14, 14),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.2), NumberSequenceKeypoint.new(1, 1.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }), EmissionDirection = Enum.NormalId.Top })
	local smoke = emitter(emitters, shieldAtt, { Color = ColorSequence.new(Color3.fromRGB(70, 66, 62)), Rate = 0, Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(2, 4), Rotation = NumberRange.new(0, 360), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }), EmissionDirection = Enum.NormalId.Top })
	local wake = {}
	for _, st in WAKE do
		table.insert(wake, addTrail(hull, landCF, st, true))
	end
	local smokeTrail = addTrail(hull, landCF, SMOKE_TRAIL, false)
	local heatLight = Instance.new("PointLight") -- the glow lights the hull warm white
	heatLight.Color, heatLight.Range, heatLight.Brightness = Color3.fromRGB(255, 225, 180), 26, 0
	heatLight.Parent = shieldAtt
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
			table.insert(steam, emitter(emitters, a, { Color = ColorSequence.new(Color3.fromRGB(230, 235, 240)), Rate = 0, Lifetime = NumberRange.new(1, 1.6),
				Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 3) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }) }))
		end
	end
	local doorRest = if doorAtt then doorAtt.WorldPosition else landCF.Position + up * 7 -- read while the pod sits landed
	-- heat-shield glow shell (spec look table: orange-white while falling, cools to scorched in the burn)
	local shield = shieldPart
	local heatShell: BasePart? = nil
	local shieldSkin = shield and shield:FindFirstChildOfClass("SurfaceAppearance")
	if shield then
		local g = shield:Clone()
		g:ClearAllChildren()
		g.Name, g.Material, g.Color = "HeatGlow", Enum.Material.Neon, Color3.fromRGB(255, 225, 170) -- white-hot (reference); see-through, so the scorched shield shows
		g.Size, g.CFrame, g.Transparency, g.CastShadow = shield.Size * 1.04, shield.CFrame, 1, false
		g.Parent = capsule
		heatShell = g
	end
	capsule:PivotTo(landCF + up * 2000)
	capsule.Parent = Workspace

	-- ground effects (stay put while the capsule moves)
	local base = Instance.new("Part")
	base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency = "Ground", true, false, false, false, 1
	base.Size, base.CFrame = Vector3.new(1, 1, 1), CFrame.new(ground) * (spot - spot.Position)
	base.Parent = fx
	local dust = emitter(emitters, base, { Color = ColorSequence.new(Color3.fromRGB(88, 74, 60), Color3.fromRGB(130, 116, 98)), Rate = 0, Lifetime = NumberRange.new(1.4, 2.2),
		Speed = NumberRange.new(10, 22), SpreadAngle = Vector2.new(70, 70), Drag = 3, Acceleration = Vector3.new(0, 1, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 8) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }) })
	local embers = emitter(emitters, base, { Flipbook = "none", Texture = SMOKE_TEX, Color = ColorSequence.new(Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 90, 20)), LightEmission = 1, Rate = 0,
		Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(25, 45), SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -40, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) }), Brightness = 4 })
	local ring = {} -- shockwave: 8 emitters fanned around the spot, flat along the ground
	for i = 0, 7 do
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0.3, -2.5)
		a.Parent = base
		table.insert(ring, emitter(emitters, a, { Color = ColorSequence.new(Color3.fromRGB(150, 132, 108)), Rate = 0, Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(45, 60), SpreadAngle = Vector2.new(22, 6), Drag = 3.5, EmissionDirection = Enum.NormalId.Front,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 6) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }) }))
	end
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

	-- space shot set (own full drop): the planet the pod heads for, and starlight on the hull
	local planet: BasePart? = nil
	local spaceLights: { PointLight } = {}
	if own and kind == "full" then
		-- smooth planet mesh (CinematicAssets.planetMesh in ReplicatedStorage.Assets) or a Ball until it exists
		local planetSrc = ReplicatedStorage.Assets:FindFirstChild(CinematicAssets.planetMesh)
		local function sphere(skin: boolean): BasePart
			if planetSrc and planetSrc:IsA("MeshPart") then
				local m = planetSrc:Clone()
				if not skin then
					m:ClearAllChildren() -- the rim is plain neon, no surface texture
				end
				return m
			end
			local b = Instance.new("Part")
			b.Shape = Enum.PartType.Ball
			return b
		end
		local pl = sphere(true)
		pl.Name, pl.Anchored, pl.CanCollide, pl.CanQuery, pl.CanTouch, pl.CastShadow = "Planet", true, false, false, false, false
		pl.Size = Vector3.new(330, 330, 330)
		pl.Material = Enum.Material.Sand -- rough: smooth plastic threw a clipped white sun glare off the sea
		if not pl:FindFirstChildOfClass("SurfaceAppearance") and not (pl:IsA("MeshPart") and pl.TextureID ~= "") then
			pl.Material, pl.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(12, 18, 30) -- night side: a dark disc against the stars
		end
		pl.CFrame = CFrame.new(0, -9000, 0)
		local atmo = sphere(false) -- thin cyan rim of atmosphere
		if atmo:IsA("MeshPart") then
			pcall(function()
				(atmo :: MeshPart).TextureID = "" -- the copied planet texture hid the glow: the rim was never cyan
			end)
		end
		atmo.Name, atmo.Anchored, atmo.CanCollide, atmo.CanQuery, atmo.CanTouch, atmo.CastShadow = "Atmosphere", false, false, false, false, false
		atmo.Size, atmo.Material, atmo.Color, atmo.Transparency, atmo.Massless = Vector3.new(332, 332, 332), Enum.Material.Neon, Color3.fromRGB(120, 200, 255), 0.93, true
		atmo.CFrame = pl.CFrame
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = pl, atmo, pl
		atmo.Parent = pl
		pl.Parent = fx
		planet = pl
		for i, spec in { { Color3.fromRGB(255, 236, 210), 30 }, { Color3.fromRGB(150, 180, 255), 40 } } do
			local lp = Instance.new("Part") -- moved each frame: rim behind the pod, key on the camera side
			lp.Name, lp.Anchored, lp.CanCollide, lp.CanQuery, lp.CanTouch, lp.Transparency, lp.Size = "SpaceLight" .. i, true, false, false, false, 1, Vector3.one * 0.2
			lp.Parent = fx
			local sl = Instance.new("PointLight")
			sl.Color, sl.Range, sl.Brightness, sl.Shadows = spec[1], spec[2], 0, false
			sl.Parent = lp
			table.insert(spaceLights, sl)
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
	local inputCtx: InputContext? = nil
	local grade: { Instance } = {}
	local baseFov = camera.FieldOfView
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local baseDensity, baseHaze = if atmo then atmo.Density else 0, if atmo then atmo.Haze else 0
	local mapDof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local mapDofOn = if mapDof then mapDof.Enabled else false
	local dofFx: DepthOfFieldEffect? = nil
	local shotId, lagLook = "", Vector3.zero
	local baseExposure = Lighting.ExposureCompensation
	local baseClock, baseLatitude = Lighting.ClockTime, Lighting.GeographicLatitude
	local mapSky = Lighting:FindFirstChildOfClass("Sky")
	local spaceSky: Sky? = nil
	local clip: VideoFrame? = nil
	local skipped = false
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
			sky.CelestialBodiesShown, sky.StarCount = false, 0 -- the stars are in the faces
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
			bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(0, y), UDim2.fromScale(0, y), UDim2.fromScale(1, 0.09)
			bar.Parent = g
		end
		if player:GetAttribute("DropSkippable") then
			local b = Instance.new("TextButton")
			b.Name, b.Text, b.Font, b.TextSize = "Skip", "SKIP  ▶", Enum.Font.GothamBold, 20
			b.TextColor3, b.BackgroundColor3, b.BackgroundTransparency, b.AutoButtonColor = Color3.new(1, 1, 1), Color3.fromRGB(15, 20, 28), 0.2, true
			b.AnchorPoint, b.Position, b.Size = Vector2.new(1, 1), UDim2.new(1, -16, 0.9, -8), UDim2.fromOffset(132, 48) -- >= 44 px tap target
			local corner = Instance.new("UICorner")
			corner.CornerRadius, corner.Parent = UDim.new(0, 8), b
			local stroke = Instance.new("UIStroke")
			stroke.Color, stroke.Thickness, stroke.Parent = CYAN, 1.5, b
			local safe = Instance.new("ScreenGui")
			safe.Name, safe.ResetOnSpawn, safe.DisplayOrder = "DropSkip", false, 51
			safe.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- never under a notch or rounded corner
			b.Parent = safe
			skipGui = safe
			local function skip()
				if not skipped then
					skipped = true
					Net.fire("DropDone")
				end
			end
			b.Activated:Connect(skip)
			local ctx = Instance.new("InputContext")
			ctx.Name, ctx.Priority, ctx.Sink = "DropSkipContext", 2000, true
			local action = Instance.new("InputAction")
			action.Name, action.Parent = "Skip", ctx
			for _, key in { Enum.KeyCode.Space, Enum.KeyCode.ButtonB } do
				local bind = Instance.new("InputBinding")
				bind.KeyCode, bind.Parent = key, action
			end
			action.Pressed:Connect(skip)
			ctx.Parent = ReplicatedStorage
			inputCtx = ctx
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
		if skipGui then
			(skipGui :: ScreenGui).Parent = player.PlayerGui -- after the hide loop, beside the letterbox
		end
		-- warm highlights, punchy contrast, glow on the hot and powered parts (cutscene only)
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name, cc.TintColor, cc.Saturation, cc.Contrast, cc.Brightness = "DropGrade", Color3.fromRGB(255, 238, 222), 0.2, 0.15, 0.02
		cc.Parent = Lighting
		local bloom = Instance.new("BloomEffect")
		bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold = "DropBloom", 0.7, 28, 1.2
		bloom.Parent = Lighting
		grade = { cc, bloom }
		if not lowQuality() then -- per-shot focus; phones on low settings skip the blur
			local d = Instance.new("DepthOfFieldEffect")
			d.Name, d.Enabled = "DropDoF", false
			d.Parent = Lighting
			dofFx = d
			table.insert(grade, d)
		end
		if mapDof then
			mapDof.Enabled = false
		end
		if not lowQuality() then
			local rays = Instance.new("SunRaysEffect")
			rays.Name, rays.Intensity, rays.Spread = "DropRays", 0.08, 0.6
			rays.Parent = Lighting
			table.insert(grade, rays)
		end
		camera.CameraType = Enum.CameraType.Scriptable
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
		for _ = 1, if lowQuality() then 6 else 14 do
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

	-- state for the one-off beats
	local fired: { [string]: boolean } = {}
	local bed: { AudioPlayer }, roar: { AudioPlayer } = {}, {}
	local function once(key: string): boolean
		if fired[key] then
			return false
		end
		fired[key] = true
		return true
	end
	local hatchVel = front * 10 + up * 26 - right * 8 -- up and to the left: lands ~12 studs out, inside the eject framing
	local hatchSpin = 0
	local hatchCF: CFrame? = nil
	local hatchRest = false
	local doorStart = CFrame.identity
	local shakeUntil, shakeAmp = 0, 0
	local reduced = GuiService.ReducedMotionEnabled
	local ended = false
	local lastS = -1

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
		local p = podPos(s)
		local v = podPos(s + 0.02) - p
		local axis = if s < T.impact and v.Magnitude > 1e-3 then -v.Unit else up -- shield leads the way
		local side = (right - axis * right:Dot(axis)).Unit -- square to the axis when the path leans sideways
		return CFrame.fromMatrix(p, side, axis) * CFrame.Angles(0, vary.roll * (1 - smooth(s / T.impact)), 0)
	end

	local function shake(amp: number, dur: number, now: number)
		shakeAmp = if reduced then amp * 0.5 else amp
		shakeUntil = now + dur
	end

	-- avatar root and pose by story time
	local face = CFrame.lookAt(Vector3.zero, front)
	-- after landing he turns 40 degrees away from the camera side, so the rifle reads in profile, not end-on
	local aimFace = CFrame.lookAt(Vector3.zero, front * math.cos(math.rad(30)) - right * math.sin(math.rad(30)))
	local landPos = ground + front * STEP_OUT
	local function avatarAt(s: number): (CFrame, { [string]: Vector3 }, { [string]: Vector3 }, number)
		local seat = if seatAtt then seatAtt.WorldCFrame.Position else landCF.Position
		local seated = CFrame.new(seat + up * 0.9 - front * 0.4) * face
		local sill = CFrame.new((landCF * CFrame.new(0, 3.66, -3.4)).Position + up * 2.2) * face
		local keys = {
			{ T.eject, seated, POSES.sit },
			{ T.cut, sill, POSES.crouch },
			{ T.jump - 0.12, sill, POSES.crouch },
			{ T.jump, sill - up * 0.35, POSES.land, true }, -- loads down before the push off; next segment is the jump
			{ T.land, CFrame.new(landPos + up * 1.9) * face, POSES.land },
			{ T.land + 0.09, CFrame.new(landPos + up * 1.55) * face, POSES.land }, -- the weight sinks in
			{ T.rise, CFrame.new(landPos + up * 1.9) * face, POSES.land },
			{ T.stand - 0.12, CFrame.new(landPos + up * 3.08) * aimFace, POSES.stand }, -- rises a touch past upright
			{ T.stand, CFrame.new(landPos + up * 3) * aimFace, POSES.stand },
		}
		if s <= keys[1][1] then
			return seated, POSES.sit, POSES.sit, 0
		end
		for i = 1, #keys - 1 do
			local a, b = keys[i], keys[i + 1]
			if s <= b[1] then
				local u = (s - a[1]) / math.max(0.001, b[1] - a[1])
				local cf: CFrame
				if a[4] then -- the jump: an arc out of the hatch, falling fast at the end
					local p = (a[2] :: CFrame).Position:Lerp((b[2] :: CFrame).Position, u) + up * math.sin(math.pi * u) * 1.5
					cf = CFrame.new(p) * face
					return cf, POSES.jump, POSES.land, u * u
				end
				u = smooth(u)
				return (a[2] :: CFrame):Lerp(b[2] :: CFrame, u), a[3] :: any, b[3] :: any, u
			end
		end
		return keys[#keys][2] :: CFrame, POSES.stand, POSES.stand, 1
	end

	local function step()
		if ended then
			return
		end
		local now = Workspace:GetServerTimeNow()
		local t = now - startTime
		local s = DropRules.storyTime(mapKind, t)
		local speed = DropRules.storySpeed(mapKind, t)
		local freeze = if own then player:GetAttribute("QA_DropFreeze") :: number? else nil -- QA only: hold one frame
		if freeze then
			s, speed = freeze, 1
		end
		local ds = if lastS >= 0 then math.clamp(s - lastS, 0, 0.1) else 0
		for _, e in emitters do
			e.TimeScale = speed
		end
		-- capsule
		local h = capsuleHeight(s)
		local wobble = if s < T.impact then CFrame.Angles(math.sin(s * 9 + vary.phase) * 0.02, 0, math.cos(s * 7 + vary.phase) * 0.02) else CFrame.identity
		capsule:PivotTo(if s >= T.fallFrom or kind ~= "full" then podCF(s) * wobble else landCF + up * 2000)
		local falling = s >= T.fallFrom and s < T.impact
		local entering = falling and (kind ~= "full" or s >= T.space + 0.2) -- no fire in space
		heat.Rate = if entering and s < T.braking + 0.4 and not sheath then 90 else 0 -- the puffs are the fallback for the sheath
		-- flame licks only in the lower air (after the cut); up high it's the smooth wake (reference)
		plasma.Rate = if entering and s >= T.reentry and s < T.braking + 0.4 then 140 else 0
		smoke.Rate = if s >= T.impact and s < T.impact + 4 then 12 else 0 -- landed only: in the fall it leaves a bead per frame, so the trail does it
		local burns = entering and s < T.braking + 0.4
		local streak = burns and (if kind == "full" then s > T.space + 0.3 else s > 0.05) -- the wake comes in once it burns
		for _, tr in wake do
			tr.Enabled = streak
		end
		smokeTrail.Enabled = falling and s >= T.reentry and (kind ~= "full" or s > T.space + 0.3)
		heatLight.Brightness = if burns then 0.5 else 0
		if sheath then
			(sheath :: ParticleEmitter).Rate = if streak then 10 else 0
		end
		if flare then
			local fk = if kind == "full" then (if s < T.space + 0.3 then 0 else smooth((s - T.space - 0.3) / 0.8)) else 1
			fk *= if s < T.braking then 1 else 1 - clamp01((s - T.braking) / 0.4)
			;(flare :: BillboardGui).Enabled = burns and fk > 0.01
			;(flare :: BillboardGui).Size = UDim2.fromScale(26 * (0.96 + 0.06 * math.sin(s * 37)), 26 * (0.96 + 0.06 * math.sin(s * 37))) -- flicker
			;(flareImg :: ImageLabel).ImageTransparency = 1 - fk * 0.9
		end
		local burning = kind == "full" and s >= T.braking and s < T.impact
		for _, j in jets do
			j.Rate = if burning then 60 else 0 -- more stacks up to plain white
		end
		thrusterGlow.Transparency = if burning then 0 else 1
		ventGlow.Transparency = if burning then 0 else 0.35
		for _, e in steam do
			e.Rate = if s >= T.impact + 0.3 and s < T.cut + 1 then 30 else 0
		end
		if heatShell then
			local heatK = if kind == "full"
				then (if s < T.space then 0 elseif s < T.braking then smooth((s - T.space) / 0.8) else 1 - clamp01((s - T.braking) / (T.impact - T.braking)))
				else 1 - clamp01(s / T.impact)
			;(heatShell :: BasePart).Transparency = 1 - heatK * (0.18 + 0.04 * math.sin(s * 40)) -- a tint, not a cap: bloom and the entry exposure lift it a lot
		end
		slamLight.Brightness = if s >= T.impact then 2 * (1 - clamp01((s - T.impact) / 0.6)) else 0
		rim.Brightness = if s >= T.cut then 0.8 * smooth((s - T.cut) / 0.6) else 0
		-- one-off beats. Your own drop sounds flat: its cameras sit up to 300 studs out, where a sound
		-- placed on the pod is too quiet to hear. A partner's pod keeps its place in the world.
		if own and kind == "full" and s < T.space and once("space") then
			SoundRecipes.play("CapsuleRelease")
			bed = SoundRecipes.play("SpaceBed")
		end
		if kind == "full" and s >= T.space and s < T.braking and once("reentry") then
			roar = SoundRecipes.play("CapsuleReentry", if own then nil else hull)
		end
		if s >= T.reentry and once("cut") then
			SoundRecipes.fade(bed, 0.15) -- the white flash takes the roar with it, so the sky opens quiet
			SoundRecipes.fade(roar, 0.15)
		end
		if kind == "full" and s >= T.braking and s < T.impact and once("burn") then
			roar = SoundRecipes.play("CapsuleBurn", if own then nil else hull)
		end
		if kind == "full" and s >= T.impact - 0.15 and once("hush") then
			SoundRecipes.fade(roar, 0.1) -- a breath of silence makes the slam hit harder
		end
		if s >= T.impact and once("impact") then
			SoundRecipes.play("CapsuleImpact", if own then nil else base, if own then 0.8 else 1)
			dust:Emit(40)
			embers:Emit(if lowQuality() then 20 else 45)
			for _, e in ring do
				e:Emit(12)
			end
			throwDebris()
			shake(1.6, 1.0, now)
			if shieldSkin then
				(shieldSkin :: SurfaceAppearance).Color = Color3.fromRGB(120, 95, 85) -- cooled and scorched
			end
			if flash then
				(flash :: Frame).BackgroundTransparency = 0.1
				TweenService:Create(flash :: Frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			end
		end
		if s >= T.impact + 0.4 and s < T.eject and once("steam") then
			SoundRecipes.play("SteamHiss", if own then nil else hull, if own then 0.5 else 1)
		end
		if s >= T.eject and once("eject") then
			SoundRecipes.play("DoorBlast", if own then nil else hatch.PrimaryPart or hull, if own then 0.6 else 1)
			shake(0.8, 0.5, now)
			for i = 1, 4 do
				local a = hull:FindFirstChild("EjectBolt" .. i)
				if a then
					emitter(emitters, a, { Flipbook = "explosion", Texture = SMOKE_TEX, Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), HEAT), LightEmission = 1, Brightness = 3, Rate = 0,
						Lifetime = NumberRange.new(0.15, 0.35), Speed = NumberRange.new(20, 40), SpreadAngle = Vector2.new(60, 60),
						Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) }) }):Emit(20)
				end
			end
			doorStart = hatch:GetPivot()
			hatchCF = doorStart
		end
		if own and s >= T.land and once("boots") then
			SoundRecipes.play("BootsLand")
		end
		if own and s >= T.draw and once("gun") then
			SoundRecipes.play("GunReady")
		end
		-- hatch flight and debris: ballistic in story time, so slow motion slows them too
		if hatchCF and not hatchRest then
			hatchVel -= up * 70 * ds
			hatchSpin += ds * 9
			local pos = (hatchCF :: CFrame).Position + hatchVel * ds
			if pos.Y <= ground.Y + 0.4 and hatchVel.Y < 0 then
				pos = Vector3.new(pos.X, ground.Y + 0.4, pos.Z)
				hatchRest = true
				hatchCF = CFrame.lookAt(pos, pos + up) -- lies face up
			else
				hatchCF = CFrame.new(pos) * (doorStart - doorStart.Position) * CFrame.Angles(-hatchSpin, 0, 0)
			end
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
			local seen = s >= T.jump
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
				local cf, pa, pb, u = avatarAt(s)
				root.CFrame = cf
				for name in joints do
					currentPose[name] = poseCF(pa, name):Lerp(poseCF(pb, name), u)
				end
			end
			if s >= T.jump and not gunOn and gunJoint then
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
			local hand, lag = 0.1, 0 -- handheld drift (degrees); lag > 0: the operator trails the subject
			local p = capsule:GetPivot().Position
			local lead = if falling then (podPos(s + 0.1) - podPos(s)).Unit else -up
			if kind == "full" and s < T.establish then
				-- 1 ESTABLISH, 35 mm: the pod small against the planet's curve, a slow drift
				id = "establish"
				local u = s / T.establish
				pos = p - front * 100 - right * (60 - 12 * u) - up * 16
				look, mm, hand = p, 35, 0.01
			elseif kind == "full" and s < T.space then
				-- 2 SPACE, 85 mm: a closer slow track on the pod against the planet's curve
				id = "space"
				local u = (s - T.establish) / (T.space - T.establish)
				pos = p - front * 150 - right * (95 - 25 * u) - up * 31 -- sun side: the low sun lights the hull
				look, mm, hand = p, 85, 0.015
			elseif kind == "full" and s < T.reentry then
				-- 3 ENTRY, 120 to 150 mm: long-lens tracking, side-on, closing in; the buffeting grows with the heat
				id = "entry"
				local u = (s - T.space) / (T.reentry - T.space)
				-- user reference (2026-12-20): side-on, the pod crossing the frame right-and-down at 20 degrees, the wake
				-- trailing up-left, the planet's edge below (placed from this frame). Built from the motion, so it holds
				-- on any map; the path runs in the up/front plane, so `right` looks straight across it (sun side).
				local a = math.rad(20)
				local y0 = (-right):Cross(lead)
				basis = CFrame.fromMatrix(Vector3.zero, lead * math.cos(a) + y0 * math.sin(a), -lead * math.sin(a) + y0 * math.cos(a))
				pos, look, mm, hand = p - right * 300, p, 120 + 30 * u, 0.03 + 0.12 * u
			elseif s < T.impact then
				-- 4 HERO WIDE (live, after the white-flash cut), 85 mm from the beach: focus on the pod, the foreground soft; the operator trails it down
				id = "herowide"
				pos = ground + front * 150 + right * 65 + up * 1.6
				-- the lens opens as it falls, so the beach rushes into frame just before the hit
				look, mm, lag = ground + up * (h * 0.85 + 3), 50 + 35 * clamp01(h / 250), 5
				focus, dof, hand = p, { 25, 0.25, 0.6 }, 0.05 + 0.25 * (1 - clamp01(h / 160))
			elseif s < T.impact + T.slam then
				-- 6 SLAM, 35 mm low: punched in, easing back through the slow motion
				id = "slam"
				local u = (s - T.impact) / T.slam
				pos = (ground + front * 18 + right * 14 + up * 0.9):Lerp(ground + front * 16 + right * 12.5 + up * 1, u)
				look = ground + up * 4.5
				mm, focus, dof, hand = 35 + 25 * (1 - smooth(u)), ground + up * 4, { 8, 0.3, 0.5 }, 0.3
			elseif s < T.cut then
				-- 7 HATCH, 35 mm three-quarters: focus on the hatch, the steam in front soft; slow push, then the eject
				id = "hatch"
				local u = smooth((s - T.impact - T.slam) / math.max(0.01, T.cut - T.impact - T.slam))
				pos = (ground + right * 12 + front * 15 + up * 5):Lerp(ground + right * 10.5 + front * 13 + up * 5.3, u)
				look, mm, focus, dof, hand = doorRest, 35, doorRest, { 4, 0.35, 0.55 }, 0.15
			else
				-- 8 BOOTS -> 9 HERO, 50 to 43 mm: starts at boot height 5 studs out (only boots and shins in frame),
				-- focus pulls from the boots to the face as the camera cranes up to chest height and back,
				-- so the raised weapon reads level, not aimed at the sky; a slow push into the final frame
				id = "hero"
				local u = smooth((s - T.rise) / math.max(0.01, T.ready + 0.3 - T.rise))
				local push = smooth((s - T.ready) / math.max(0.01, T.finish - T.ready))
				local dist = 5 + 5 * u - 1.5 * push
				pos = landPos + front * dist + right * (1.2 + 4.1 * u) + up * (0.25 + 3.3 * u)
				look = landPos + up * (0.25 + 3.72 * u)
				mm, focus, dof, hand, lag = 50 - 7 * u, landPos + up * (0.3 + 4.1 * u), { 1 + 1.5 * u, 0.55, 0 }, 0.1, 12
			end
			-- the operator: a cut snaps, otherwise the aim trails a moving subject a little
			local dt = math.max(ds / math.max(speed, 0.05), 1 / 240)
			if id ~= shotId or lag <= 0 then
				lagLook = look
			else
				lagLook = lagLook:Lerp(look, 1 - math.exp(-lag * dt))
			end
			shotId = id
			local cf = if basis then CFrame.new(pos) * basis else CFrame.lookAt(pos, lagLook)
			local framed = cf -- before the handheld drift: set pieces placed from the frame don't shake with it
			-- handheld: slow drift, plus fast rumble on the rough shots
			local hz = if hand > 0.5 then 9 else 1.2
			local k = math.rad(hand)
			cf *= CFrame.Angles(math.noise(now * hz, 1.7) * k, math.noise(now * hz, 5.3) * k, math.noise(now * hz * 0.7, 9.1) * k * 0.4)
			if now < shakeUntil then
				local kk = (shakeUntil - now) * shakeAmp
				cf *= CFrame.new(math.noise(now * 25, 1) * kk, math.noise(now * 25, 2) * kk, 0)
			end
			camera.CFrame = cf
			camera.Focus = CFrame.new(focus or p) -- the engine culls and lights around the Focus: left on the ground, low graphics never drew the pod in space
			camera.FieldOfView = 2 * math.deg(math.atan(12 / mm)) -- lens -> vertical field of view
			if dofFx then
				local d = dofFx :: DepthOfFieldEffect
				d.Enabled = focus ~= nil
				if focus then
					d.FocusDistance, d.InFocusRadius, d.FarIntensity, d.NearIntensity = ((focus :: Vector3) - pos).Magnitude, dof[1], dof[2], dof[3]
				end
			end
			-- light per shot: dark cabin with a red strobe; black space; the sky brightening through the entry
			local inSpace, entering2 = id == "space" or id == "establish", id == "entry"
			local eu = if entering2 then (s - T.space) / (T.reentry - T.space) else 0
			if planet then
				if inSpace then
					local flat = ((p - pos) * Vector3.new(1, 0, 1)).Unit
					-- 500 studs out (inside draw distance on low graphics), 12 degrees below the eye line
					;(planet :: BasePart).CFrame = CFrame.new(pos + flat * 500 * math.cos(math.rad(12)) - up * 500 * math.sin(math.rad(12))) * PLANET_SIDE
				elseif entering2 then
					-- the planet's edge just under the pod in frame, 500 studs out (behind the pod at 300)
					local r = (planet :: BasePart).Size.Y / 2
					;(planet :: BasePart).CFrame = CFrame.new(pos + framed.LookVector * 500 - framed.UpVector * (r + 500 * math.tan(math.rad(1)))) * PLANET_SIDE
				else
					(planet :: BasePart).CFrame = CFrame.new(0, -9000, 0)
				end
			end
			if #spaceLights == 2 then
				local toPod = (p - pos).Unit
				;(spaceLights[1].Parent :: BasePart).Position = p + toPod * 10 + up * 5 -- rim: the sun behind the pod
				;(spaceLights[2].Parent :: BasePart).Position = p - toPod * 12 + up * 6
				spaceLights[1].Brightness = if inSpace or entering2 then 1.2 else 0 -- accents: the sun is the key light
				spaceLights[2].Brightness = if inSpace or entering2 then 0.4 else 0
			end
			local g = CinematicGrade.shot(id, eu) -- tune the look in Shared/Rules/CinematicGrade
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
				local want = g.clock == "night"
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
			Lighting.ExposureCompensation = baseExposure + g.exposure
			local cc = grade[1] :: ColorCorrectionEffect?
			if cc then
				cc.Brightness, cc.Contrast, cc.Saturation, cc.TintColor = g.brightness, g.contrast, g.saturation, g.tint
			end
			if flash and kind == "full" and s < T.impact then -- the white-flash cut from the entry to the live landing
				(flash :: Frame).BackgroundTransparency = 1 - CinematicGrade.flash(s, T.reentry)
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
			if dip and T.finish < math.huge then
				(dip :: Frame).BackgroundTransparency = 1 - clamp01((s - (T.finish - 0.25)) / 0.25)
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
		for _, inst in { gui, skipGui, inputCtx } :: { Instance? } do
			if inst then
				inst:Destroy()
			end
		end
		gui, skipGui, inputCtx = nil, nil, nil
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
			camera.FieldOfView = baseFov
			if touchWas ~= nil then
				GuiService.TouchControlsEnabled = touchWas
			end
			camera.CameraType = Enum.CameraType.Custom
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if h then
				camera.CameraSubject = h
			end
			local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
			if head then
				camera.CFrame = CFrame.lookAt(head.Position, head.Position + front)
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

	local function finishAll()
		if ended then
			return
		end
		ended = true
		RunService:UnbindFromRenderStep(renderName)
		stopCinematicOnly()
		for _, e in emitters do
			e.TimeScale = 1
		end
		for _, tr in wake do
			tr.Enabled = false -- a skip mid-fall must not streak from the sky to the ground
		end
		smokeTrail.Enabled = false
		SoundRecipes.fade(bed, 0.2) -- skipped in flight
		SoundRecipes.fade(roar, 0.2)
		rim.Enabled = false -- it lit the first-person gun teal until the capsule sank
		if flare then
			(flare :: BillboardGui).Enabled = false
		end
		-- leave the landed capsule (and hatch) a few seconds, then sink and remove it
		capsule:PivotTo(landCF)
		if heatShell then
			(heatShell :: BasePart).Transparency = 1
		end
		if T.eject < math.huge then
			local rest = ground + front * 9 + up * 0.4
			hatch:PivotTo(if hatchRest and hatchCF then hatchCF :: CFrame else CFrame.lookAt(rest, rest + up))
		end
		task.delay(SINK_AFTER, function()
			local t0 = os.clock()
			local hatchFrom = hatch:GetPivot()
			while os.clock() - t0 < 3 and capsule.Parent do
				local k = (os.clock() - t0) / 3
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
		local conn: RBXScriptConnection? = nil
		conn = player:GetAttributeChangedSignal("Dropping"):Connect(function()
			if not player:GetAttribute("Dropping") then
				if conn then
					(conn :: RBXScriptConnection):Disconnect()
				end
				finishAll() -- a skip or an early land: jump to the landed state
			end
		end)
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
	if (kind == "full" or kind == "short") and spot then
		if ownRun then
			(ownRun :: Run).stop()
		end
		ownRun = play(kind, spot.CFrame, Workspace:GetServerTimeNow(), true)
	end
end)
