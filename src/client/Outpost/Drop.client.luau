--!strict
--[[ Capsule drop cinematic (client). Spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md
	The server owns the clock (DropService). Every shot is placed in STORY time, mapped from
	real time t = server time - DropStart by DropRules.storyTime (slow motion lives there), so a
	late client joins mid-shot and a skip just ends it. Control comes back when the server clears "Dropping".

	SHOT LIST (full drop: 14 s real, 12.5 s story; short drop: 3 s, same shots compressed)
	| story s     | shot          | camera                                   | idea                                       |
	|-------------|---------------|------------------------------------------|--------------------------------------------|
	| 0 - 2       | INSIDE        | close-up, eye level, from the hatch      | strapped in, red light, countdown          |
	| 2 - 5       | FALL          | medium chase, above and behind           | heat shield glowing, fire and smoke trail  |
	| 5 - 7       | HERO WIDE     | ground level, far out, tilting down      | cyan braking burn coming at the beach      |
	| 7 - 7.45    | SLAM (0.35x)  | hard cut closer, ground level, FOV punch | flash, shockwave, dirt and embers hang     |
	| 7.45 - 8.2  | SIDE          | close on the hatch from the side         | smoke and steam, a beat                    |
	| 8.2 - 8.6   | EJECT (0.5x)  | same, shake                              | bolts flash, the hatch blasts clear        |
	| 8.6 - 9.5   | BOOTS         | on the ground, pod base behind           | the soldier drops in: only his boots       |
	| 9.5 - 12.5  | TILT UP       | pans up his body to a low hero angle     | he rises and brings his weapon up          |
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
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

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
	pcall(ContentProvider.PreloadAsync, ContentProvider, { template, table.unpack(SoundRecipes.templates()) })
end)

-- story-time beats per kind
local TIMES = {
	full = { fallFrom = 2, space = 3.2, reentry = 4.4, braking = 5, impact = 7, slam = 0.45, eject = 8.2, cut = 8.6, jump = 8.75, land = 9.15, rise = 9.5, stand = 10.2, draw = 10.3, ready = 11.2, finish = 12.76 },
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
	e.Texture = if (props.LightEmission or 0) > 0 then FIRE_TEX else SMOKE_TEX -- never the default star
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	table.insert(list, e)
	return e
end
-- Reentry streaks on a capsule, placed while it sits at `pivot`: a white-hot plasma core that
-- tapers to a point, a fire tail behind it and a long smoke trail.
local STREAKS = {
	{ w = 2.2, life = 0.6, glow = 0.25, alpha = 0, taper = 0.1, solid = true, color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 210)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 170, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 80, 20)) }) },
	{ w = 2.4, life = 1.0, glow = 0.8, alpha = 0.1, taper = 0.4, color = ColorSequence.new(Color3.fromRGB(255, 120, 35)) },
	{ w = 1.6, life = 2.4, glow = 0, alpha = 0.4, taper = 3, color = ColorSequence.new(Color3.fromRGB(60, 56, 52)) },
}
local function addStreaks(hull: BasePart, pivot: CFrame): { Trail }
	local list = {}
	for _, st in STREAKS do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = hull, hull
		a0.WorldCFrame, a1.WorldCFrame = pivot * CFrame.new(-st.w, 0.6, 0), pivot * CFrame.new(st.w, 0.6, 0)
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1, tr.FaceCamera, tr.Enabled = a0, a1, true, false
		tr.Texture, tr.TextureMode, tr.TextureLength = if (st :: any).solid then "" else SMOKE_TEX, Enum.TextureMode.Stretch, 1 -- solid core: graphics quality can't thin it
		tr.Color, tr.Lifetime, tr.LightEmission = st.color, st.life, st.glow
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, st.alpha), NumberSequenceKeypoint.new(0.35, math.max(st.alpha, 0.25)), NumberSequenceKeypoint.new(1, 1) })
		tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, st.taper) })
		tr.Parent = hull
		table.insert(list, tr)
	end
	return list
end

local function lowQuality(): boolean
	local ok, q = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and q ~= Enum.SavedQualitySetting.Automatic and q.Value <= 3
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
			Instance.new("Animator").Parent = h -- IK runs through the Animator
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

-- The player's own gun, rebuilt on the avatar copy: same torso joint as the real rig,
-- hands placed on its grips by IK (as the server rig does). Returns the joint to animate.
local function giveGun(avatar: Model): (Motor6D?, CFrame?)
	local char = player.Character
	local tool = char and (char:FindFirstChildOfClass("Tool") or player.Backpack:FindFirstChildOfClass("Tool"))
	local torso = avatar:FindFirstChild("UpperTorso") :: BasePart?
	local humanoid = avatar:FindFirstChildOfClass("Humanoid")
	if not (tool and torso and humanoid) then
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
	local aimC0 = g.C0
	gun.Parent = avatar
	for _, side in { "Right", "Left" } do
		local target = gun:FindFirstChild(side .. "GripAtt", true)
		local upper, hand = avatar:FindFirstChild(side .. "UpperArm"), avatar:FindFirstChild(side .. "Hand")
		if target and upper and hand then
			local ik = Instance.new("IKControl")
			ik.Name, ik.Type = side .. "HandIK", Enum.IKControlType.Transform
			ik.ChainRoot, ik.EndEffector, ik.Target = upper, hand, target
			ik.Parent = humanoid
		end
	end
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
	shieldAtt.WorldCFrame = landCF * CFrame.new(0, 0.3, 0)
	local heat = emitter(emitters, shieldAtt, { Color = ColorSequence.new(HEAT, Color3.fromRGB(255, 220, 160)), LightEmission = 1, Rate = 0,
		Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(70, 70),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 0) }), EmissionDirection = Enum.NormalId.Bottom })
	local smoke = emitter(emitters, shieldAtt, { Color = ColorSequence.new(Color3.fromRGB(70, 66, 62)), Rate = 0, Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(2, 4), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }), EmissionDirection = Enum.NormalId.Top })
	local trails = addStreaks(hull, landCF)
	local heatLight = Instance.new("PointLight")
	heatLight.Color, heatLight.Range, heatLight.Brightness = HEAT, 18, 0
	heatLight.Parent = shieldAtt
	local jets = {}
	for _, name in { "ThrusterL", "ThrusterR" } do
		local a = hull:FindFirstChild(name)
		if a then
			table.insert(jets, emitter(emitters, a, { Color = ColorSequence.new(CYAN, Color3.fromRGB(200, 255, 255)), LightEmission = 1, Rate = 0,
				Lifetime = NumberRange.new(0.15, 0.3), Speed = NumberRange.new(25, 35), SpreadAngle = Vector2.new(8, 8),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }), EmissionDirection = Enum.NormalId.Bottom }))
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
	local shield = capsule:FindFirstChild("Shield") :: BasePart?
	local heatShell: BasePart? = nil
	local shieldSkin = shield and shield:FindFirstChildOfClass("SurfaceAppearance")
	if shield then
		local g = shield:Clone()
		g:ClearAllChildren()
		g.Name, g.Material, g.Color = "HeatGlow", Enum.Material.Neon, Color3.fromRGB(255, 165, 85)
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
	local embers = emitter(emitters, base, { Color = ColorSequence.new(Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 90, 20)), LightEmission = 1, Rate = 0,
		Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(25, 45), SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -40, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }) })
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
	local planet: Part? = nil
	local starLight: PointLight? = nil
	if own and kind == "full" then
		local pl = Instance.new("Part")
		pl.Name, pl.Shape, pl.Anchored, pl.CanCollide, pl.CanQuery, pl.CanTouch, pl.CastShadow = "Planet", Enum.PartType.Ball, true, false, false, false, false
		pl.Size, pl.Material, pl.Color = Vector3.new(1990, 1990, 1990), Enum.Material.Neon, Color3.fromRGB(22, 44, 78) -- self-lit: reads in the dark exposure
		pl.CFrame = CFrame.new(0, -9000, 0)
		local atmo = Instance.new("Part") -- thin cyan rim of atmosphere
		atmo.Name, atmo.Shape, atmo.Anchored, atmo.CanCollide, atmo.CanQuery, atmo.CanTouch, atmo.CastShadow = "Atmosphere", Enum.PartType.Ball, false, false, false, false, false
		atmo.Size, atmo.Material, atmo.Color, atmo.Transparency, atmo.Massless = Vector3.new(2048, 2048, 2048), Enum.Material.Neon, Color3.fromRGB(110, 190, 255), 0.55, true
		atmo.CFrame = pl.CFrame
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = pl, atmo, pl
		atmo.Parent = pl
		pl.Parent = fx
		planet = pl
		local lp = Instance.new("Attachment")
		lp.Parent = hull
		lp.WorldCFrame = landCF * CFrame.new(8, 4, 10) -- on the camera side of the pod
		local sl = Instance.new("PointLight")
		sl.Color, sl.Range, sl.Brightness, sl.Shadows = Color3.fromRGB(255, 244, 228), 32, 0, false
		sl.Parent = lp
		starLight = sl
	end
	local redLight: PointLight? = nil
	if own and seatAtt then
		local rl = Instance.new("PointLight")
		rl.Color, rl.Range, rl.Brightness, rl.Shadows = Color3.fromRGB(255, 40, 30), 10, 2, false
		rl.Parent = seatAtt
		redLight = rl
	end

	-- avatar copy and its gun (own drop only)
	local avatar: Model? = nil
	local joints: { [string]: any } = {}
	local gunJoint: Motor6D? = nil
	local aimC0 = CFrame.identity
	local gunModel: Instance? = nil
	local iks: { IKControl } = {}
	local poseConn: RBXScriptConnection? = nil
	local currentPose: { [string]: CFrame } = {}
	local gunOn = false
	if own and (kind == "full" or kind == "short") then
		task.spawn(function()
			local m = makeAvatarCopy()
			if not m then
				return
			end
			avatar = m
			joints = jointsOf(m)
			m.Parent = Workspace
			local gj, c0 = giveGun(m)
			gunJoint, aimC0 = gj, c0 or CFrame.identity
			gunModel = m:FindFirstChild("Gun")
			for _, d in m:GetDescendants() do
				if d:IsA("IKControl") then
					d.Enabled = false
					table.insert(iks, d)
				end
			end
			if gunModel then
				for _, p in (gunModel :: Instance):GetDescendants() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = 1 -- the gun comes out at the ground cut
					end
				end
			end
			poseConn = RunService.PreSimulation:Connect(function()
				for name, cf in currentPose do
					local j = joints[name]
					if j and not (gunOn and ARM_JOINTS[name]) then
						j.Transform = cf
					end
				end
			end)
		end)
	end

	-- UI and look for the own drop: letterbox, countdown, flash, skip, colour grade
	local gui: ScreenGui? = nil
	local skipGui: ScreenGui? = nil
	local countdown: TextLabel? = nil
	local flash: Frame? = nil
	local dip: Frame? = nil
	local hidden: { ScreenGui } = {}
	local inputCtx: InputContext? = nil
	local grade: { Instance } = {}
	local baseFov = camera.FieldOfView
	local baseExposure = Lighting.ExposureCompensation
	local skipped = false
	if own then
		local g = Instance.new("ScreenGui")
		g.Name, g.IgnoreGuiInset, g.ResetOnSpawn, g.DisplayOrder = "DropCinematic", true, false, 50
		local f = Instance.new("Frame")
		f.BackgroundColor3, f.BorderSizePixel, f.BackgroundTransparency, f.Size = Color3.new(1, 1, 1), 0, 1, UDim2.fromScale(1, 1)
		f.Parent = g
		flash = f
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
		local c = Instance.new("TextLabel")
		c.BackgroundTransparency, c.Font, c.TextColor3 = 1, Enum.Font.GothamBold, Color3.fromRGB(255, 80, 70)
		c.AnchorPoint, c.Position, c.Size, c.TextScaled = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.12), UDim2.fromScale(0.5, 0.08), true
		c.Text, c.Parent = "", g
		countdown = c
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
		bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold = "DropBloom", 0.8, 28, 0.85
		bloom.Parent = Lighting
		grade = { cc, bloom }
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
			-- Hermite from (160, -220 studs/s) to (0, -60 studs/s) over the 2 s burn
			local u, dur = clamp01((s - T.braking) / (T.impact - T.braking)), T.impact - T.braking
			local h00, h10, h11 = 2 * u ^ 3 - 3 * u ^ 2 + 1, u ^ 3 - 2 * u ^ 2 + u, u ^ 3 - u ^ 2
			return math.max(0, 160 * h00 - 220 * dur * h10 - 60 * dur * h11)
		end
		return 90 * (1 - clamp01(s / T.impact)) -- short/supply: last stretch, constant speed
	end

	local function podPos(s: number): Vector3
		local off = Vector3.zero
		if kind == "full" and s < T.braking then
			local x = clamp01((s - T.fallFrom) / (T.braking - T.fallFrom))
			off = -front * 260 * (1 - x) ^ 2 -- comes in from far behind, flattening to vertical
		end
		return landCF.Position + up * capsuleHeight(s) + off
	end
	local function podCF(s: number): CFrame
		local p = podPos(s)
		local v = podPos(s + 0.02) - p
		local axis = if s < T.impact and v.Magnitude > 1e-3 then -v.Unit else up -- shield leads the way
		return CFrame.fromMatrix(p, right, axis)
	end

	local function shake(amp: number, dur: number, now: number)
		shakeAmp = if reduced then amp * 0.5 else amp
		shakeUntil = now + dur
	end

	-- avatar root and pose by story time
	local face = CFrame.lookAt(Vector3.zero, front)
	-- after landing he turns 40 degrees away from the camera side, so the rifle reads in profile, not end-on
	local aimFace = CFrame.lookAt(Vector3.zero, front * math.cos(math.rad(40)) - right * math.sin(math.rad(40)))
	local landPos = ground + front * STEP_OUT
	local function avatarAt(s: number): (CFrame, { [string]: Vector3 }, { [string]: Vector3 }, number)
		local seat = if seatAtt then seatAtt.WorldCFrame.Position else landCF.Position
		local seated = CFrame.new(seat + up * 0.9 - front * 0.4) * face
		local sill = CFrame.new((landCF * CFrame.new(0, 3.66, -3.4)).Position + up * 2.2) * face
		local keys = {
			{ T.eject, seated, POSES.sit },
			{ T.cut, sill, POSES.crouch },
			{ T.jump, sill, POSES.crouch },
			{ T.land, CFrame.new(landPos + up * 1.9) * face, POSES.land },
			{ T.rise, CFrame.new(landPos + up * 1.9) * face, POSES.land },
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
				if i == 3 then -- the jump: an arc out of the hatch, falling fast at the end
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
		local ds = if lastS >= 0 then math.clamp(s - lastS, 0, 0.1) else 0
		for _, e in emitters do
			e.TimeScale = speed
		end
		-- capsule
		local h = capsuleHeight(s)
		local wobble = if s < T.impact then CFrame.Angles(math.sin(s * 9) * 0.02, 0, math.cos(s * 7) * 0.02) else CFrame.identity
		capsule:PivotTo(if s >= T.fallFrom or kind ~= "full" then podCF(s) * wobble else landCF + up * 2000)
		local falling = s >= T.fallFrom and s < T.impact
		local entering = falling and (kind ~= "full" or s >= T.space + 0.2) -- no fire in space
		heat.Rate = if entering and s < T.braking + 0.4 then 200 else 0
		smoke.Rate = if falling and s >= T.reentry then 15 elseif falling then 0 else (if s >= T.impact and s < T.impact + 4 then 12 else 0)
		local streak = falling and (if kind == "full" then s > T.space + 0.3 else s > 0.05) -- the trail comes in once it burns
		for _, tr in trails do
			tr.Enabled = streak
		end
		heatLight.Brightness = if entering and s < T.braking + 0.4 then 4 else 0
		local burning = kind == "full" and s >= T.braking and s < T.impact
		for _, j in jets do
			j.Rate = if burning then 180 else 0
		end
		thrusterGlow.Transparency = if burning then 0 else 1
		ventGlow.Transparency = if burning then 0 else 0.35
		for _, e in steam do
			e.Rate = if s >= T.impact + 0.3 and s < T.cut + 1 then 30 else 0
		end
		if redLight then
			(redLight :: PointLight).Enabled = s < T.fallFrom
		end
		if heatShell then
			local heatK = if kind == "full"
				then (if s < T.space then 0 elseif s < T.braking then smooth((s - T.space) / 0.8) else 1 - clamp01((s - T.braking) / (T.impact - T.braking)))
				else 1 - clamp01(s / T.impact)
			;(heatShell :: BasePart).Transparency = 1 - heatK * (0.85 + 0.1 * math.sin(s * 40))
		end
		slamLight.Brightness = if s >= T.impact then 6 * (1 - clamp01((s - T.impact) / 0.6)) else 0
		rim.Brightness = if s >= T.cut then 3 * smooth((s - T.cut) / 0.6) else 0
		-- one-off beats
		if own and kind == "full" and s < T.fallFrom and once("rumble") then
			SoundRecipes.play("CapsuleRumble", hull)
		end
		if kind == "full" and s >= T.fallFrom and s < T.braking and once("reentry") then
			SoundRecipes.play("CapsuleReentry", hull)
		end
		if kind == "full" and s >= T.braking and s < T.impact and once("burn") then
			SoundRecipes.play("CapsuleBurn", hull)
		end
		if s >= T.impact and once("impact") then
			SoundRecipes.play("CapsuleImpact", base)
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
			SoundRecipes.play("SteamHiss", hull)
		end
		if s >= T.eject and once("eject") then
			SoundRecipes.play("DoorBlast", hatch.PrimaryPart or hull)
			shake(0.8, 0.5, now)
			for i = 1, 4 do
				local a = hull:FindFirstChild("EjectBolt" .. i)
				if a then
					emitter(emitters, a, { Color = ColorSequence.new(HEAT, Color3.fromRGB(255, 240, 200)), LightEmission = 1, Rate = 0,
						Lifetime = NumberRange.new(0.15, 0.35), Speed = NumberRange.new(12, 24), SpreadAngle = Vector2.new(60, 60),
						Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) }) }):Emit(20)
				end
			end
			doorStart = hatch:GetPivot()
			hatchCF = doorStart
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
			local root = (avatar :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local cf, pa, pb, u = avatarAt(s)
				root.CFrame = cf
				for name in joints do
					currentPose[name] = poseCF(pa, name):Lerp(poseCF(pb, name), u)
				end
			end
			if s >= T.cut and not gunOn and gunJoint then
				gunOn = true
				for _, ik in iks do
					ik.Enabled = true
				end
				if gunModel then
					for _, p in (gunModel :: Instance):GetDescendants() do
						if p:IsA("BasePart") then
							p.LocalTransparencyModifier = 0
						end
					end
				end
			end
			if gunJoint then
				local u = smooth((s - T.draw) / math.max(0.01, T.ready - T.draw))
				local low = CFrame.new(0.15, -0.9, 0.35) * aimC0 * CFrame.Angles(-0.9, 0, 0) -- slung low, muzzle down
				;(gunJoint :: Motor6D).C0 = low:Lerp(aimC0, u)
			end
		end
		-- camera (own drop)
		if own then
			local cf: CFrame
			local fov = baseFov
			if kind == "full" and s < T.fallFrom then
				local seatPos = if seatAtt then seatAtt.WorldPosition else landCF.Position
				cf = CFrame.lookAt(seatPos + front * 2.6 + up * 2, seatPos + up * 1.5)
				if countdown then
					(countdown :: TextLabel).Text = if s < 1 then "DROP IN 2" else "DROP IN 1"
				end
			elseif kind == "full" and s < T.space then
				-- space: from behind and beside the pod, looking up its path at the planet it heads for;
				-- the planet fills the lower frame, so no ground shows
				local p = capsule:GetPivot().Position
				local d = (front + up * 0.45).Unit
				local camPos = p - front * 35 + right * 14 - up * 6
				cf = CFrame.lookAt(camPos, camPos + d)
				fov = 50
				if planet then
					(planet :: Part).CFrame = CFrame.new(camPos + d * 3200 - up * 700) -- low in frame: its curve against space
				end
				if countdown then
					(countdown :: TextLabel).Text = ""
				end
			elseif kind == "full" and s < T.reentry then
				-- side-on, long lens, rolled: the pod streaks diagonally across a dark sky
				local p = capsule:GetPivot().Position
				local lead = (podPos(s + 0.1) - podPos(s)).Unit
				-- aim behind the pod: it leads the frame (lower right) and the streaks fill it (upper left)
				cf = CFrame.lookAt(p + right * 85 + up * 6, p - lead * 22) * CFrame.Angles(0, 0, math.rad(-22))
				fov = 40
				if countdown then
					(countdown :: TextLabel).Text = ""
				end
			elseif kind == "full" and s < T.braking then
				local p = capsule:GetPivot().Position
				cf = CFrame.lookAt(p + right * 16 + up * 12 - front * 20, p + up * 2)
				if countdown then
					(countdown :: TextLabel).Text = ""
				end
			elseif s < T.impact then
				-- hero wide from the beach, at ground level: the view tilts down with the capsule
				cf = CFrame.lookAt(ground + front * 70 + right * 42 + up * 1.2, ground + up * (h * 0.6 + 3)) * CFrame.Angles(0, math.rad(6), 0)
				fov = 42 -- long lens: compresses the beach, the pod looms
				local k = 0.12 * (1 - clamp01(h / 160))
				cf *= CFrame.Angles(math.noise(now * 18, 3) * k * 0.1, math.noise(now * 18, 4) * k * 0.1, 0)
			elseif s < T.impact + T.slam then
				-- hard cut closer for the slam, FOV punch easing back through the slow motion
				local u = (s - T.impact) / T.slam
				local from, to = ground + front * 15 + right * 13 + up * 1, ground + front * 13 + right * 11.5 + up * 1.1
				cf = CFrame.lookAt(from:Lerp(to, u), ground + up * 3.5)
				fov = baseFov - 22 * (1 - smooth(u))
			elseif s < T.cut then
				-- close from the side on the hatch: a slow push through the steam, then the blast
				local u = smooth((s - T.impact - T.slam) / math.max(0.01, T.cut - T.impact - T.slam))
				local from, to = ground + right * 9 + front * 10 + up * 5, ground + right * 7.5 + front * 8.5 + up * 5.3
				cf = CFrame.lookAt(from:Lerp(to, u), doorRest)
			else
				-- boots on the ground with the pod behind, then the tilt up to the hero shot
				local u = smooth((s - T.rise) / math.max(0.01, T.ready + 0.3 - T.rise))
				local push = smooth((s - T.ready) / math.max(0.01, T.finish - T.ready)) * 0.8
				local camPos = landPos + front * (3.2 + 3.4 * u - push) + right * (0.9 + 0.9 * u) + up * (0.35 + 0.75 * u)
				cf = CFrame.lookAt(camPos, landPos + up * (0.35 + 3.9 * u))
			end
			if now < shakeUntil then
				local k = (shakeUntil - now) * shakeAmp
				cf *= CFrame.new(math.noise(now * 25, 1) * k, math.noise(now * 25, 2) * k, 0)
			end
			camera.CFrame = cf
			camera.FieldOfView = fov
			local inSpace = kind == "full" and s >= T.fallFrom and s < T.space
			local high = kind == "full" and s >= T.space and s < T.reentry
			if planet and not inSpace then
				(planet :: Part).CFrame = CFrame.new(0, -9000, 0)
			end
			if starLight then
				(starLight :: PointLight).Brightness = if inSpace then 40 else 0
			end
			local cc = grade[1] :: ColorCorrectionEffect?
			if cc then
				cc.Brightness, cc.Contrast = if high then -0.22 else 0.02, if high then 0.35 else 0.15
				cc.TintColor = if high then Color3.fromRGB(235, 238, 255) else Color3.fromRGB(255, 238, 222)
			end
			Lighting.ExposureCompensation = if inSpace then baseExposure - 2.4 elseif high then baseExposure - 1.4 else baseExposure -- black space; dark upper sky so the fire reads orange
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
		if avatar then
			(avatar :: Model):Destroy()
			avatar = nil
		end
		if redLight then
			(redLight :: PointLight):Destroy()
			redLight = nil
		end
		if own then
			Lighting.ExposureCompensation = baseExposure
			camera.FieldOfView = baseFov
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
		for _, tr in trails do
			tr.Enabled = false -- a skip mid-fall must not streak from the sky to the ground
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
		task.delay(DropRules.MAX_WAIT + 1, finishAll) -- whatever fails, the camera comes back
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
		if ownRun then
			(ownRun :: Run).stop()
		end
		ownRun = play(kind, spot, startTime, true)
	else
		play(kind, spot, startTime, false)
	end
end)
