--!strict
-- The knife as you see it (KnifeRules; the server decides: server/Takedown). V, the right stick or the button next to an enemy: one long
-- shot goes round the fight, both bodies play their half, and it goes back to your eyes. Everybody sees the bodies, only you the camera.
-- Also the word on your screen when somebody is close enough.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Shots = require(Shared:WaitForChild("Shots"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("KnifeRules"))
local CameraRules = require(Shared.Rules:WaitForChild("CameraRules"))
local PadRules = require(Shared.Rules:WaitForChild("PadRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local Cine = require(Shared.Rules:WaitForChild("Cine"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Posing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Posing"))
local KeyTag = require(script.Parent:WaitForChild("KeyTag"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local Blade = require(script.Parent:WaitForChild("Blade"))
local Grime = require(script.Parent:WaitForChild("Grime"))
local Rubble = require(script.Parent:WaitForChild("Rubble"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local TakedownSound = require(script.Parent:WaitForChild("TakedownSound"))

local player = Players.LocalPlayer
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("FieldKit")
local state = ReplicatedStorage:WaitForChild("GameState")
local V, smooth = Vector3.new, Cine.smooth
local KEY = Enum.KeyCode.V
local SIZE = 0.85 -- of the drawn knife, in a hand
local BAR = 0.09 -- of the screen, black, above and below
local CYAN = Color3.fromRGB(110, 235, 255)
-- What you hear of each moment (of your own: TakedownSound), how hard it shakes your view (studs), and what flies.
local MOMENTS: { [string]: { sound: string, shake: number, sparks: "wet" | "dry" | nil, dust: number? } } = {
	swing = { sound = "KnifeSwing", shake = 0 }, -- you hear it coming
	stab = { sound = "KnifeStab", shake = 0.1, sparks = "wet" },
	slash = { sound = "KnifeSlash", shake = 0.05, sparks = "wet" },
	pull = { sound = "KnifeOut", shake = 0, sparks = "wet" },
	kick = { sound = "KnifeKick", shake = 0.16, sparks = "dry" },
	step = { sound = "KnifeKick", shake = 0.06, sparks = "dry" },
	parry = { sound = "KnifeGrab", shake = 0.05, sparks = "dry" },
	grab = { sound = "KnifeGrab", shake = 0.03 },
	land = { sound = "KnifeGrab", shake = 0.03 },
	lay = { sound = "KnifeLay", shake = 0.02 },
	slam = { sound = "KnifeSlam", shake = 0.2, dust = 1 },
	twirl = { sound = "KnifeTwirl", shake = 0 },
	foot = { sound = "KnifeFoot", shake = 0 },
}

type Body = { model: Model, root: BasePart, size: number, joints: { any }, hips: any?, from: { CFrame }, at: CFrame } -- joints: KnifeRules.JOINTS. from: how it stood when it began
type Scene = {
	who: Player, kind: string, t: number, base: CFrame, slope: Vector3, actor: Body, victim: Body?, rifle: GunRig.Hold?, knife: Model, grip: Weld, hidden: { [BasePart]: number },
	done: number, from: CFrame?, wide: number, light: BasePart?, focus: DepthOfFieldEffect?, grade: ColorCorrectionEffect?, bars: ScreenGui?, away: { ScreenGui }, film: TakedownSound.Film?, loose: { ParticleEmitter },
}
local scenes: { [Player]: Scene } = {}

local function bodyOf(model: Instance?): Body?
	local root, middle = model and model:FindFirstChild("HumanoidRootPart"), model and model:FindFirstChild("LowerTorso")
	if not (model and model:IsA("Model") and root and root:IsA("BasePart") and middle and middle:IsA("BasePart")) then
		return nil
	end
	local found = {}
	for _, limb in model:GetChildren() do
		for _, j in if limb:IsA("BasePart") then limb:GetChildren() else {} do
			if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then
				found[j.Name] = j
			end
		end
	end
	local joints, from = {}, {}
	for i, name in Rules.JOINTS do
		local joint: any = found[name]
		if not joint then
			return nil
		end
		joints[i], from[i] = joint, joint.Transform
	end
	return { model = model, root = root, size = model:GetScale(), joints = joints, hips = found.Root, from = from, at = middle.CFrame }
end

-- into: 0 as it stood, 1 in the take. out: 1 back with its own animation. Returns where the hips are.
local function pose(s: Scene, body: Body, p: Rules.Body, into: number, out: number): CFrame
	local hips = body.at:Lerp(Rules.hips(s.base, s.slope, p.hips, body.size), into)
	local root = body.hips
	if root then
		Posing.set(root, Rules.root(body.root.CFrame, hips, body.size):Lerp(root.Transform, out))
	end
	for i, joint in body.joints do
		Posing.set(joint, body.from[i]:Lerp(p.joints[i], into):Lerp(joint.Transform, out))
	end
	return hips
end

-- wet: it went in, and what a machine has in it comes out.
local function sparks(s: Scene, part: BasePart, at: Vector3, away: Vector3, wet: boolean)
	local spot = Instance.new("Attachment")
	spot.WorldPosition, spot.Parent = at, part
	spot.WorldCFrame = CFrame.lookAlong(at, away) * CFrame.Angles(-math.pi / 2, 0, 0)
	for _, it in { { Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 120, 40), 26, 26 }, { Color3.fromRGB(225, 250, 255), Color3.fromRGB(70, 225, 255), 10, 16 } } do
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.2, 0.6), NumberRange.new(it[4] * 0.4, it[4]), Vector2.new(50, 50)
		e.Size, e.Squash, e.Orientation, e.Acceleration, e.Color, e.LightEmission, e.LightInfluence, e.Parent = NumberSequence.new(0.42, 0), NumberSequence.new(2), Enum.ParticleOrientation.VelocityParallel, V(0, -46, 0), ColorSequence.new(it[1], it[2]), 1, 0, spot
		e:Emit(it[3])
	end
	if wet then
		Grime.drops(spot, Color3.fromRGB(15, 14, 12), 0.26, 15, 38):Emit(16)
	end
	for _, e in spot:GetChildren() do
		if e:IsA("ParticleEmitter") then
			table.insert(s.loose, e)
		end
	end
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness, flash.Parent = Color3.fromRGB(255, 170, 80), 12, 6, spot
	task.delay(0.08, flash.Destroy, flash)
	task.delay(1.4, spot.Destroy, spot) -- slow motion included
end

-- In first person Roblox turns you to where the camera looks, and here that is at you.
local function turning(actor: Body, on: boolean)
	local humanoid = actor.model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = on
	end
end

local function over(s: Scene)
	scenes[s.who] = nil
	s.knife:Destroy()
	for part, was in s.hidden do
		part.LocalTransparencyModifier = was
	end
	if s.who == player then
		RunService:UnbindFromRenderStep("Takedown")
		turning(s.actor, true)
		if s.film then
			TakedownSound.stop(s.film)
		end
		for _, it in { s.light, s.focus, s.grade, s.bars } :: { Instance } do
			it:Destroy()
		end
		for _, other in s.away do
			other.Enabled = true
		end
	end
end

-- A film has no buttons on it: everything else goes off your screen until it is over.
local function screen(): (ScreenGui, { ScreenGui })
	local film, away = Instance.new("ScreenGui"), {}
	film.Name, film.IgnoreGuiInset, film.ResetOnSpawn, film.DisplayOrder = "KnifeFilm", true, false, 50
	for _, y in { 0, 1 } do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3, bar.BorderSizePixel, bar.AnchorPoint, bar.Position, bar.Size, bar.Parent = Color3.new(), 0, Vector2.new(0, y), UDim2.fromScale(0, y), UDim2.fromScale(1, 0), film
	end
	for _, other in player.PlayerGui:GetChildren() do
		if other:IsA("ScreenGui") and other.Enabled then
			other.Enabled = false
			table.insert(away, other)
		end
	end
	film.Parent = player.PlayerGui
	return film, away
end

-- Your own view: the shot of the take, from where you were and back.
local function film(s: Scene)
	local camera = Workspace.CurrentCamera :: Camera
	local take, p = Rules.TAKES[s.kind], Rules.at(s.kind, s.t)
	local eye, at = Rules.world(s.base, s.slope, CFrame.new(p.eye)).Position, Rules.world(s.base, s.slope, CFrame.new(p.at)).Position
	local robots = Workspace:FindFirstChild("ActiveRobots") :: Instance
	local hit = Workspace:Spherecast(at, 0.35, eye - at, Shots.params({ s.actor.model, robots })) -- no wall and no hill in front of it
	if hit then
		eye = at + (eye - at).Unit * math.max(1.6, hit.Distance)
	end
	local shot, punch = CFrame.lookAt(eye, at), 0
	if not GuiService.ReducedMotionEnabled then
		local z, shake = s.t, 0
		for _, e in take.events do
			if e.t <= s.t then
				shake += MOMENTS[e.kind].shake * math.exp(-8 * (s.t - e.t))
			end
		end
		punch = shake * 26 -- degrees: the picture jumps in on the blow
		shot *= CFrame.new(math.noise(z * 17, 1) * shake * 1.6, math.noise(z * 17, 2) * shake * 2.2, 0) * CFrame.Angles(math.noise(z * 0.9, 3) * 0.012, math.noise(z * 0.9, 4) * 0.012, math.noise(z * 15, 5) * shake * 0.14)
	end
	local home = Rules.stand(s.base, s.slope, take.mine) * CFrame.new(0, 2.09, -0.8)
	if player:GetAttribute("LookThird") then
		home *= CFrame.new(CameraRules.offset(0, player:GetAttribute("LookLeft") == true))
	end
	local from = s.from or camera.CFrame
	s.from = from
	local into, out = smooth(0, Rules.FILM, s.t), smooth(take.ends - Rules.FILM, take.ends, s.t)
	local slow = Rules.slow(take, s.t)
	local wide = (if camera.ViewportSize.X > camera.ViewportSize.Y then p.fov * 1.15 else math.min(90, p.fov * 1.5)) - punch - 2.5 * slow -- wider than drawn: the bars take the top and the bottom
	camera.CFrame, camera.Focus = from:Lerp(shot, into):Lerp(home, out), CFrame.new(at)
	camera.FieldOfView = s.wide + (wide - s.wide) * into * (1 - out)
	if s.light then
		s.light.CFrame = CFrame.new(eye + V(0, 1.6, 0));
		(s.light:FindFirstChildOfClass("PointLight") :: PointLight).Brightness = math.clamp((eye - at).Magnitude * 0.2 - 0.6, 0.15, 1.2) -- close by it would burn him white
	end
	if s.focus then
		s.focus.FocusDistance, s.focus.FarIntensity = (eye - at).Magnitude, 0.45 * into * (1 - out)
	end
	if s.grade then -- harder and paler than the game, more so when time stands still
		local on = into * (1 - out)
		s.grade.Contrast, s.grade.Saturation, s.grade.Brightness = on * (0.08 + 0.1 * slow), on * (-0.08 - 0.22 * slow), on * 0.02
	end
	if s.bars then
		for _, bar in s.bars:GetChildren() do
			(bar :: Frame).Size = UDim2.fromScale(1, BAR * into * (1 - out))
		end
	end
	for part in s.hidden do
		part.LocalTransparencyModifier = 1 -- GunClient shows all of you, with the gun
	end
end

-- The knife in a hand, on a grip of its own: it turns between the fingers. The light on its edge draws a line behind it.
local function draw(hand: BasePart): (Model, Weld)
	local knife, root, weld = Instance.new("Model"), Instance.new("Part"), Instance.new("Weld")
	knife.Name, root.Name, root.Size, root.Transparency = "Knife", "Grip", Vector3.one * 0.1, 1
	for _, src in kit:GetChildren() do
		if src:IsA("BasePart") and src.Name:find("^Knife_") then
			local p, seat = src:Clone(), src.PivotOffset:Inverse()
			p.Size *= SIZE
			p.PivotOffset, p.Parent = CFrame.identity, knife
			local on = Instance.new("Weld")
			on.Part0, on.Part1, on.C0, on.Parent = root, p, CFrame.Angles(0, math.pi, 0) * (seat.Rotation + seat.Position * SIZE), p
		end
	end
	root.Parent = knife
	for _, p in knife:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = false, true, false, false, false
		end
	end
	local low, tip, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
	low.Position, tip.Position, low.Parent, tip.Parent = V(0, 0.6, 0), V(0, 1.4, 0), root, root
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.MinLength, trail.FaceCamera = low, tip, 0.09, 0.05, false
	trail.Color, trail.LightEmission, trail.LightInfluence, trail.Transparency, trail.Parent = ColorSequence.new(CYAN), 1, 0, NumberSequence.new(0.55, 1), root
	weld.Part0, weld.Part1, weld.Parent, knife.Parent = hand, root, root, hand.Parent
	return knife, weld
end

Net.listen("Takedown", function(who: any, robot: any, kind: any, base: any, slope: any)
	local char = typeof(who) == "Instance" and who:IsA("Player") and who.Character
	local hand = char and char:FindFirstChild("RightHand")
	if scenes[who] then
		over(scenes[who])
	end
	local actor = bodyOf(char or nil)
	if not Rules.TAKES[kind] or not char or not actor or not (hand and hand:IsA("BasePart")) then
		return
	end
	local knife, grip = draw(hand)
	local hidden: { [BasePart]: number } = {}
	local tool = char:FindFirstChildOfClass("Tool")
	for _, d in if tool then tool:GetDescendants() else {} do
		if d:IsA("BasePart") then
			hidden[d] = d.LocalTransparencyModifier
			d.LocalTransparencyModifier = 1
		end
	end
	local gun = typeof(robot) == "Instance" and robot:FindFirstChild("Rifle")
	local rifle = if gun and robot:IsA("Model") then GunRig.getHold(robot, gun) else nil
	local s: Scene = { who = who, kind = kind, t = 0, base = base, slope = slope, actor = actor, victim = bodyOf(robot), rifle = rifle, knife = knife, grip = grip, hidden = hidden, done = 0, from = nil, wide = (Workspace.CurrentCamera :: Camera).FieldOfView, light = nil, focus = nil, grade = nil, bars = nil, away = {}, film = nil, loose = {} }
	scenes[who] = s
	if who ~= player then
		SoundRecipes.play("KnifeDraw", actor.root)
	else
		s.film = TakedownSound.start(kind)
		turning(actor, false)
		local lamp, glow, focus = Instance.new("Part"), Instance.new("PointLight"), Instance.new("DepthOfFieldEffect") -- whichever way the sun is, you see what your hands do
		lamp.Size, lamp.Transparency, lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.CastShadow = Vector3.one, 1, true, false, false, false, false
		glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Parent, lamp.Parent = Color3.fromRGB(255, 232, 210), 13, 1.2, false, lamp, Workspace.CurrentCamera
		focus.InFocusRadius, focus.NearIntensity, focus.FarIntensity, focus.Parent = 5, 0, 0, Lighting
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name, grade.Parent = "KnifeGrade", Lighting
		s.light, s.focus, s.grade = lamp, focus, grade
		s.bars, s.away = screen()
		RunService:BindToRenderStep("Takedown", Enum.RenderPriority.Camera.Value + 3, function()
			film(s)
		end)
	end
end)

local function moment(s: Scene, e: any)
	local m = MOMENTS[e.kind]
	local at = Rules.world(s.base, s.slope, CFrame.new(e.at)).Position
	local on: any = s.victim and s.victim.model:FindFirstChild("UpperTorso") or s.actor.root
	if m.sparks then
		sparks(s, on, at, s.base:VectorToWorldSpace(e.out).Unit, m.sparks == "wet")
	end
	if m.dust then
		local ground = Workspace:Raycast(at + V(0, 2, 0), V(0, -5, 0), Shots.params({ s.actor.model, Workspace:FindFirstChild("ActiveRobots") :: Instance }))
		if ground then
			local spot = Instance.new("Part")
			spot.Size, spot.Transparency, spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.Position, spot.Parent = V(3.4, 0.2, 4), 1, true, false, false, false, ground.Position, Workspace:FindFirstChild("Debris") or Workspace
			Rubble.dust(spot, 2.2, Grime.earth(ground.Material), 0.4)
			task.delay(2.5, spot.Destroy, spot)
		end
	end
	if s.who ~= player then
		SoundRecipes.play(m.sound, s.actor.root)
	elseif m.shake > 0.05 then
		jolt(m.shake, at, 30) -- the controller feels it too
	end
end

local clock = os.clock()
Posing.each(function()
	local dt = math.min(os.clock() - clock, 0.5) -- the server's seconds: a slow computer skips pictures, or he dies before he is on the ground
	clock = os.clock()
	for _, s in table.clone(scenes) do
		if not state:GetAttribute("Paused") then
			s.t += dt
		end
		local take = Rules.TAKES[s.kind]
		if s.t >= take.ends or not s.actor.root.Parent then
			over(s)
			continue
		end
		local p, into = Rules.at(s.kind, s.t), smooth(0, Rules.CLOSE, s.t)
		if s.film then
			TakedownSound.step(s.film, s.t)
		end
		for _, e in s.loose do
			e.TimeScale = 1 - 0.85 * Rules.slow(take, s.t) -- sparks and oil hang in the air
		end
		pose(s, s.actor, p.mine, into, smooth(take.ends - Rules.OPEN, take.ends, s.t))
		s.grip.C0 = p.mine.held
		local victim = s.victim
		local humanoid = victim and victim.model:FindFirstChildOfClass("Humanoid")
		if victim and humanoid and humanoid.Health > 0 and victim.model.Parent then
			local chest = Rules.chest(pose(s, victim, p.his, into, 0), victim.from[1]:Lerp(p.his.joints[1], into), victim.size)
			local r = s.rifle
			if r and r.grip.Parent and into >= 1 then -- it hangs from the hand that held it, and flies when that lets go
				r.grip.C0 = chest:ToObjectSpace(Rules.world(s.base, s.slope, p.his.held)) * r.grip.C1
			end
		end
		local e = take.events[s.done + 1]
		while e and s.t >= e.t do
			s.done += 1
			moment(s, e)
			e = take.events[s.done + 1]
		end
	end
end)

-- ===== is there somebody for it?
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder, gui.Enabled, gui.Parent = "KnifeHint", false, Enum.ScreenInsets.DeviceSafeInsets, 6, false, player:WaitForChild("PlayerGui")
local tag = KeyTag(gui, Color3.fromRGB(255, 175, 80))
tag.say("Knife", "", KEY, PadRules.KNIFE)
tag.frame.Position, tag.frame.Active = UDim2.fromScale(0.5, 0.66), false
local scale = Instance.new("UIScale")
scale.Parent = tag.frame

local rested = 0
player:GetAttributeChangedSignal("Knifing"):Connect(function()
	if not player:GetAttribute("Knifing") then
		rested = os.clock() + Rules.EVERY
	end
end)
local function target(): boolean
	if os.clock() < rested or player:GetAttribute("Haul") == nil or not Blade.can() or player:GetAttribute("Slashing") then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local robots = Workspace:FindFirstChild("ActiveRobots")
	if not (root and root:IsA("BasePart") and robots) then
		return false
	end
	local spots = {}
	for _, robot in robots:GetChildren() do
		local body, humanoid = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChildOfClass("Humanoid")
		if body and body:IsA("BasePart") and humanoid and humanoid.Health > 0 and not robot:GetAttribute("Knifed") and not robot:GetAttribute("Jet") then
			table.insert(spots, body.Position)
		end
	end
	local i = Rules.choose(root.Position, root.CFrame.LookVector, spots)
	if not i then
		return false
	end
	return Workspace:Raycast(root.Position, spots[i] - root.Position, Shots.params({ player.Character :: Instance, robots })) == nil
end
local button: TextButton? = nil
if UserInputService.TouchEnabled then
	task.spawn(function()
		local b = player.PlayerGui:WaitForChild("GunnerHUD"):WaitForChild("KnifeButton") :: TextButton
		button = b
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Net.fire("Knife")
			end
		end)
	end)
end
UserInputService.InputBegan:Connect(function(input, processed)
	if (input.KeyCode == KEY and not processed or input.KeyCode == PadRules.KNIFE) and target() then
		Net.fire("Knife")
	end
end)
local look = 0
RunService.Heartbeat:Connect(function(dt)
	look -= dt
	if look <= 0 then
		look = 0.1
		local on = target()
		gui.Enabled = on and H.inputMode() ~= "Touch"
		if button then
			button.Visible = on
		end
		scale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
	end
end)
