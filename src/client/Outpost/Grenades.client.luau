--!strict
-- Grenades as you throw and see them (GrenadeRules; the server's half is server/Grenades). Hold the key, button or trigger: the line
-- shows the way it will go and the ring what it will reach, exactly, because the server walks the same path (GrenadeCast). Let go: it
-- flies. Aim or a menu puts it away. The local attribute Throwing keeps the gun quiet and one-handed meanwhile (GunClient, GunHold).
-- Also for everyone: the flight, the plasma's burst, the EMP's, and the sparks over whoever that froze (attribute Stunned).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GrenadeCast = require(Shared:WaitForChild("GrenadeCast"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("GrenadeRules"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local PadRules = require(Shared.Rules:WaitForChild("PadRules"))
local Cine = require(Shared.Rules:WaitForChild("Cine"))
local GrenadeProp = require(script.Parent:WaitForChild("GrenadeProp"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local blast = require(script.Parent:WaitForChild("Blast"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local V, smooth = Vector3.new, Cine.smooth
local COLOR = { Plasma = Color3.fromRGB(70, 225, 255), Emp = Color3.fromRGB(150, 110, 255) }
local WHITE = Color3.fromRGB(235, 245, 255)

local function ghost(name: string): Part -- carries lights and beams, never in the way
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, Vector3.one, 1, true, false, false, false, false
	return p
end

-- ===== the line and the ring
local start, land = ghost("ThrowStart"), ghost("ThrowLand")
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Parent, a1.Parent = start, land
local lines: { Beam } = {}
for i, wide in { 0.12, 0.34 } do -- a thin bright line in a soft wide one
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.Segments, b.FaceCamera, b.LightEmission, b.LightInfluence = a0, a1, 48, true, 1, 0
	b.Width0, b.Width1, b.Parent = wide * 0.4, wide, start
	b.Transparency = if i == 1 then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.35), NumberSequenceKeypoint.new(1, 0) }) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.9), NumberSequenceKeypoint.new(1, 0.7) })
	lines[i] = b
end
local edge, pulse, middle = Ring.new(land, 0.32, WHITE), Ring.new(land, 0.2, WHITE), Ring.new(land, 0.16, WHITE)
local glow = Instance.new("PointLight")
glow.Range, glow.Brightness, glow.Shadows, glow.Parent = 18, 1.6, false, land
local function paint(color: Color3)
	for _, b in lines do
		b.Color = ColorSequence.new(color:Lerp(WHITE, 0.25))
	end
	for _, ring in { edge, pulse, middle } do
		for _, b in ring.beams do
			b.Color = ColorSequence.new(color)
		end
	end
	glow.Color = color
end

-- ===== yours
local held: string? = nil -- what is in your hand
local began, let = 0, -math.huge -- when it came up, and when it went
local last: string = "Plasma"
local radius = 14
local nextAt = 0
local view: { [string]: GrenadeProp.Prop }, worn: { [string]: GrenadeProp.Prop } = {}, {} -- in first person, and on your soldier
local arm: { { part: BasePart, seat: CFrame } } = {}
local armModel = Instance.new("Model")
armModel.Name = "ThrowingArm"
local arms = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild("TidelineArms")
local fist = (arms:WaitForChild("Hand_Left") :: BasePart).CFrame:Inverse()
for _, p in arms:GetChildren() do
	if p:IsA("BasePart") and p.Name:find("_Left$") then
		local copy = p:Clone()
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow, copy.Parent = true, false, false, false, false, armModel
		table.insert(arm, { part = copy, seat = fist * p.CFrame }) -- from the hand
	end
end

local function can(): boolean
	for _, name in { "Dropping", "Menu", "Mortar", "Placing", "Downed", "Reviving", "Knifing", "Riding" } do
		if player:GetAttribute(name) then
			return false
		end
	end
	return player:GetAttribute("Aboard") == false and not state:GetAttribute("Paused")
end

local function eyes(): CFrame?
	local head, camera = player.Character and player.Character:FindFirstChild("Head"), Workspace.CurrentCamera
	return if head and head:IsA("BasePart") and camera then CFrame.lookAlong(head.Position + GrenadeCast.EYE, camera.CFrame.LookVector) else nil
end

local function away()
	held = nil
	start.Parent, land.Parent = nil, nil
	if os.clock() - let > Rules.THROW then
		player:SetAttribute("Throwing", nil)
	end
end

local function take(kind: string)
	local left = player:GetAttribute(Rules.attribute(kind))
	if held or os.clock() < nextAt or typeof(left) ~= "number" or left < 1 or not can() then
		return
	end
	held, last, began = kind, kind, os.clock()
	local level = player:GetAttribute(TurretRules.SHOP[kind].word .. "Radius")
	radius = Rules.stat(kind, "Radius", if typeof(level) == "number" then level else 0)
	paint(COLOR[kind])
	player:SetAttribute("Throwing", kind)
	SoundRecipes.play("GrenadePin")
end

local function throw()
	local kind, eye = held, eyes()
	if not kind then
		return
	end
	if eye and can() then
		let, nextAt = os.clock(), os.clock() + Rules.THROW
		Net.fire("ThrowGrenade", kind, Rules.launch(eye), eye.LookVector)
		SoundRecipes.play("GrenadeThrow")
	end
	away()
end

-- the keys, the pad and the thumb
local byKey = { [Rules.KEYS.Plasma] = "Plasma", [Rules.KEYS.Emp] = "Emp", [PadRules.PLASMA] = "Plasma" }
local pressed = 0 -- which press of the EMP's button is still down; 0: none
local presses = 0
UserInputService.InputBegan:Connect(function(input, processed)
	if held and (input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == PadRules.AIM) then
		away() -- changed your mind
	elseif input.KeyCode == PadRules.EMP then -- a tap there is the class gadget
		presses += 1
		local this = presses
		pressed = this
		task.delay(PadRules.TAP, function()
			if pressed == this then
				take("Emp")
			end
		end)
	elseif not processed and byKey[input.KeyCode] then
		take(byKey[input.KeyCode])
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == PadRules.EMP then
		pressed = 0
	end
	if held and (byKey[input.KeyCode] == held or held == "Emp" and input.KeyCode == PadRules.EMP) then
		throw()
	end
end)
if UserInputService.TouchEnabled then
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("GunnerHUD")
	local turn = Vector2.zero -- how far that thumb has pulled the view since the last frame, in pixels
	for kind in Rules.KINDS do
		local button = hud:WaitForChild(kind .. "Button") :: TextButton
		local word = Instance.new("TextLabel")
		word.Name, word.BackgroundTransparency, word.FontFace, word.TextColor3 = "Word", 1, (hud:WaitForChild("LowButton"):WaitForChild("Word") :: TextLabel).FontFace, COLOR[kind]
		word.AnchorPoint, word.Position, word.Size, word.TextScaled, word.Parent = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.8, 0.24), true, button
		local function count()
			local left, wait = player:GetAttribute(Rules.attribute(kind)), player:GetAttribute(Rules.attribute(kind) .. "Next")
			word.Text = if left == 0 and typeof(wait) == "number" then `{math.ceil(wait)}s` else `x{left or 0}`
			button.Interactable = typeof(left) == "number" and left > 0
			local color = if button.Interactable then COLOR[kind] else Color3.fromRGB(120, 135, 150)
			word.TextColor3, (button:FindFirstChild("Icon") :: ImageLabel).ImageColor3 = color, color
		end
		player:GetAttributeChangedSignal(Rules.attribute(kind)):Connect(count)
		player:GetAttributeChangedSignal(Rules.attribute(kind) .. "Next"):Connect(count)
		count()
		button.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			take(kind)
			local at = input.Position
			local moved = UserInputService.InputChanged:Connect(function(change)
				if change == input and held == kind then
					turn += Vector2.new(change.Position.X - at.X, change.Position.Y - at.Y)
					at = change.Position
				end
			end)
			while input.UserInputState ~= Enum.UserInputState.End and input.UserInputState ~= Enum.UserInputState.Cancel do
				task.wait()
			end
			moved:Disconnect()
			if held == kind then
				if input.UserInputState == Enum.UserInputState.End then
					throw()
				else
					away()
				end
			end
		end)
	end
	RunService:BindToRenderStep("ThrowTurn", Enum.RenderPriority.Camera.Value + 1, function() -- your thumb is on the button: it turns the view from there
		local camera = Workspace.CurrentCamera
		if camera and turn.Magnitude > 0 then
			local yaw, pitch = PadRules.angles(camera.CFrame.LookVector)
			local speed = 0.0055 * (667 / math.max(667, camera.ViewportSize.X))
			camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.fromOrientation(math.clamp(pitch - turn.Y * speed, -1.35, 1.35), yaw - turn.X * speed, 0)
		end
		turn = Vector2.zero
	end)
end

-- From the camera: the fist comes up from the lower left with the back of the glove to you, and the grenade stands on it.
local FIST, ALONG, SHOWS = V(-1.14, -1.1, -2.2), V(0.3, 0.62, -0.72).Unit, V(-0.35, 0.75, 0.55)
local PALM: CFrame
do
	local back = -(SHOWS - ALONG * SHOWS:Dot(ALONG)).Unit
	PALM = CFrame.fromMatrix(FIST, (-ALONG):Cross(back), -ALONG, back)
end
local STANDS = PALM:Inverse() * CFrame.new(FIST + ALONG * 0.5) * CFrame.Angles(math.rad(-8), math.rad(30), math.rad(-10))
local SHOULDER = CFrame.new(-1.6, -2.4, -0.6) -- what the arm swings about
local BACK, OUT = CFrame.Angles(math.rad(13), 0, math.rad(4)), CFrame.new(0.25, 0.3, -0.7) * CFrame.Angles(math.rad(-30), math.rad(-10), 0)
RunService:BindToRenderStep("Grenades", Enum.RenderPriority.Camera.Value + 3, function()
	local camera, now = Workspace.CurrentCamera :: Camera, os.clock()
	local swing = now - let
	if held and not can() then
		away()
	end
	if not held and player:GetAttribute("Throwing") and swing > 0.34 then
		player:SetAttribute("Throwing", nil)
	end
	-- the arm, in first person
	local arming = (held ~= nil or swing < 0.4) and not player:GetAttribute("Shoulder") and not player:GetAttribute("Knifing") and not player:GetAttribute("Dropping")
	armModel.Parent = if arming then camera else nil
	if arming then
		local up = smooth(0, 0.16, now - began)
		local bent = if held then CFrame.identity:Lerp(BACK, 0.4 * smooth(0.1, 0.5, now - began)) else BACK:Lerp(OUT, smooth(0, 0.13, swing))
		if not held then
			up = 1 - smooth(0.16, 0.38, swing)
		end
		local palm = camera.CFrame * CFrame.new(-0.2 * (1 - up), -1.7 * (1 - up) + 0.012 * math.sin(now * 2.1), 0.3 * (1 - up)) * SHOULDER * bent * SHOULDER:Inverse() * PALM
		for _, piece in arm do
			piece.part.CFrame = palm * piece.seat
		end
		view[last] = view[last] or GrenadeProp(last, 0.72)
		view[last].model.Parent = if held or swing < 0.07 then camera else nil
		view[last].put(palm * STANDS)
	elseif view[last] then
		view[last].model.Parent = nil
	end
	-- over the shoulder it is in your soldier's own hand
	local palm = if held and player:GetAttribute("Shoulder") then (player.Character :: Model):FindFirstChild("LeftHand") else nil
	if palm and palm:IsA("BasePart") then
		worn[last] = worn[last] or GrenadeProp(last, 0.8)
		worn[last].put(palm.CFrame * CFrame.new(0, -0.45, -0.1) * CFrame.Angles(math.pi, 0, 0))
		worn[last].model.Parent = camera
	elseif worn[last] then
		worn[last].model.Parent = nil
	end
	-- where it will go
	local eye = eyes()
	if held and eye then
		local from, speed = Rules.launch(eye)
		local begins, at, normal, time = GrenadeCast.walk(eye.Position, from, speed)
		local out, last_, back = Rules.bend(speed, time)
		start.CFrame = CFrame.new(begins)
		a0.WorldCFrame = CFrame.fromMatrix(begins, speed.Unit, speed.Unit:Cross(camera.CFrame.LookVector).Unit)
		local side = if math.abs(normal.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis:Cross(normal).Unit
		land.CFrame = CFrame.fromMatrix(at + normal * 0.15, side, normal)
		a1.WorldCFrame = CFrame.fromMatrix(at, last_.Unit, last_.Unit:Cross(camera.CFrame.LookVector).Unit)
		for _, b in lines do
			b.CurveSize0, b.CurveSize1 = out, back
		end
		local n = 0 -- somebody in it: the ring says so
		local robots = Workspace:FindFirstChild("ActiveRobots")
		for _, robot in if robots then robots:GetChildren() else {} do
			local root, humanoid = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChildOfClass("Humanoid")
			n += if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 and (root.Position - at).Magnitude <= radius then 1 else 0
		end
		local u = now % 1.1 / 1.1
		edge.move(radius)
		edge.fade(if n > 0 then 0.95 else 0.6)
		pulse.move(math.max(0.5, radius * u))
		pulse.fade((if n > 0 then 0.8 else 0.4) * (1 - u))
		middle.move(0.7)
		middle.fade(0.9)
		start.Parent, land.Parent = camera, camera
	end
end)
player:GetAttributeChangedSignal("Aboard"):Connect(away)

-- ===== the EMP going off
local function emp(at: Vector3, reach: number)
	local color = COLOR.Emp
	local spot = ghost("EmpBurst")
	spot.CFrame, spot.Parent = CFrame.new(at + V(0, 0.6, 0)), Workspace
	local dome = Instance.new("Part")
	dome.Shape, dome.Material, dome.Color, dome.Anchored, dome.CanCollide, dome.CanQuery, dome.CanTouch, dome.CastShadow = Enum.PartType.Ball, Enum.Material.ForceField, color, true, false, false, false, false
	dome.CFrame, dome.Parent = spot.CFrame, spot
	local core = dome:Clone()
	core.Material, core.Color, core.Parent = Enum.Material.Neon, WHITE, spot
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Parent = color, 60, spot
	local wave, second = Ring.new(spot, 0.9, color), Ring.new(spot, 0.4, WHITE)
	local bolts: { { beam: Beam, tip: Attachment, way: Vector3 } } = {}
	local hub = Instance.new("Attachment")
	hub.Parent = spot
	for i = 1, 9 do
		local tip, b = Instance.new("Attachment"), Instance.new("Beam")
		tip.Parent = spot
		b.Attachment0, b.Attachment1, b.FaceCamera, b.LightEmission, b.LightInfluence, b.Segments = hub, tip, true, 1, 0, 8
		b.Width0, b.Width1, b.Color, b.Parent = 0.5, 0.08, ColorSequence.new(WHITE, color), spot
		local a = i / 9 * 2 * math.pi + math.random() * 0.4
		bolts[i] = { beam = b, tip = tip, way = V(math.cos(a), 0.1 + math.random() * 0.5, math.sin(a)).Unit }
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture, sparks.Rate, sparks.Lifetime, sparks.Speed, sparks.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.3, 0.9), NumberRange.new(14, 46), Vector2.new(85, 85)
	sparks.Size, sparks.Squash, sparks.Orientation, sparks.Color, sparks.LightEmission, sparks.LightInfluence, sparks.Drag, sparks.Parent = NumberSequence.new(0.8, 0), NumberSequence.new(1.8), Enum.ParticleOrientation.VelocityParallel, ColorSequence.new(WHITE, color), 1, 0, 2, spot
	sparks:Emit(44)
	SoundRecipes.play("EmpBurst", spot)
	jolt(0.5, at, 60)
	local born = os.clock()
	local loop
	loop = RunService.Heartbeat:Connect(function()
		local t = os.clock() - born
		local u = 1 - (1 - math.min(t / 0.38, 1)) ^ 2
		dome.Size, dome.Transparency = Vector3.one * 2 * math.max(0.5, reach * u), 0.1 + 0.9 * smooth(0.2, 0.65, t)
		core.Size, core.Transparency = Vector3.one * (1 + 5 * u), math.min(1, t / 0.2)
		light.Brightness = 12 * math.exp(-t * 5)
		wave.move(math.max(0.5, reach * u))
		wave.fade(0.95 * (1 - smooth(0.25, 0.8, t)))
		second.move(math.max(0.5, reach * smooth(0.12, 0.7, t)))
		second.fade(0.7 * (1 - smooth(0.4, 0.8, t)))
		for _, b in bolts do -- each one jumps about, then it is over
			b.tip.Position = b.way * reach * (0.35 + 0.6 * math.random())
			b.beam.CurveSize0, b.beam.CurveSize1 = math.random(-6, 6), math.random(-6, 6)
			b.beam.Enabled = t < 0.42 and math.random() < 0.7 and not GuiService.ReducedMotionEnabled
		end
		if t > 1.6 then
			loop:Disconnect()
			spot:Destroy()
		end
	end)
end

-- ===== everybody's, in the air
Net.listen("GrenadeThrown", function(who: any, kind: any, from: any, speed: any, at: any, _normal: any, time: any, reach: any)
	if not Rules.KINDS[kind] or typeof(from) ~= "Vector3" or typeof(speed) ~= "Vector3" or typeof(time) ~= "number" then
		return
	end
	local thing = GrenadeProp(kind, 0.8)
	local trail, light = Instance.new("Trail"), Instance.new("PointLight")
	local up, down = Instance.new("Attachment"), Instance.new("Attachment")
	up.Position, down.Position = V(0, 0.16, 0), V(0, -0.16, 0)
	up.Parent, down.Parent = thing.core, thing.core
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera, trail.LightEmission, trail.LightInfluence = up, down, 0.35, true, 1, 0
	trail.Color, trail.Transparency, trail.WidthScale, trail.Parent = ColorSequence.new(COLOR[kind]), NumberSequence.new(0.25, 1), NumberSequence.new(1, 0.2), thing.core
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = COLOR[kind], 14, 2.5, false, thing.core
	if who ~= player then
		SoundRecipes.play("GrenadeThrow", from)
	end
	local t = 0
	thing.put(CFrame.new(from))
	thing.model.Parent = Workspace
	local loop
	loop = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			return
		end
		t += dt
		if t >= time then
			loop:Disconnect()
			thing.model:Destroy()
			if kind == "Emp" then
				emp(at, reach)
			else
				blast(at, reach)
			end
			return
		end
		thing.put(CFrame.new(Rules.at(from, speed, t)) * CFrame.Angles(-t * 9, t * 2, 0.4))
	end)
end)

-- ===== who stands frozen: arcs over his armour until it is over
local function numb(model: Instance)
	local fx: { Instance } = {}
	local function show()
		for _, d in fx do
			d:Destroy()
		end
		table.clear(fx)
		if not model:GetAttribute("Stunned") then
			return
		end
		local big = model:FindFirstChild("Body") -- a tank
		for _, name in if big then { "Body", "Top" } else { "UpperTorso", "Head", "RightLowerArm" } do
			local part = model:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				local arcs = Instance.new("ParticleEmitter")
				arcs.Texture, arcs.Rate, arcs.Lifetime, arcs.Speed, arcs.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", if big then 60 else 26, NumberRange.new(0.12, 0.35), NumberRange.new(2, 9), Vector2.new(180, 180)
				arcs.Size, arcs.Squash, arcs.Orientation = NumberSequence.new(if big then 0.8 else 0.4, 0), NumberSequence.new(2.4), Enum.ParticleOrientation.VelocityParallel
				arcs.Color, arcs.LightEmission, arcs.LightInfluence, arcs.Parent = ColorSequence.new(WHITE, COLOR.Emp), 1, 0, part
				table.insert(fx, arcs)
				if #fx == 1 then
					local light = Instance.new("PointLight")
					light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = COLOR.Emp, if big then 22 else 10, 3, false, part
					table.insert(fx, light)
				end
			end
		end
	end
	model:GetAttributeChangedSignal("Stunned"):Connect(show)
	show()
end
for _, name in { "ActiveRobots", "EnemyArmor" } do
	task.spawn(function()
		local folder = Workspace:WaitForChild(name)
		folder.ChildAdded:Connect(numb)
		for _, model in folder:GetChildren() do
			numb(model)
		end
	end)
end
