--!strict
-- The plasma mortar, two halves. Its rounds, for everyone: the ring where one will land, the climb, the fall and the hit.
-- And the view from above for whoever aims it (owner, 2026-12-23): E at the mortar, you see where you stand, who is coming and how far the
-- tube reaches, and you pick the spot. Your body stays at the mortar and can be shot, so it is a choice each time.
-- The server decides about every round (TurretService.fire). The local attribute Mortar keeps the gun and the visor out of the way.
local Players = game:GetService("Players")
local PromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MortarRules = require(Shared:WaitForChild("Rules"):WaitForChild("MortarRules"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local CYAN, WHITE, HEAT, RED = Color3.fromRGB(70, 225, 255), Color3.fromRGB(225, 250, 255), Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 60, 48)
local V = Vector3.new

local function ghost(name: string, size: Vector3): Part -- carries lights and beams, never in the way
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, size, 1, true, false, false, false, false
	return p
end
local function dot(parent: Instance, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position, a.Parent = at, parent
	return a
end

-- ===== the rounds =====
local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local viewing: Model? = nil -- the mortar this player is aiming

local function hit(at: Vector3)
	local spot = ghost("MortarHit", V(5, 1, 5))
	spot.CFrame, spot.Parent = CFrame.new(at + V(0, 0.6, 0)), Workspace
	local ball = Instance.new("Part")
	ball.Shape, ball.Material, ball.Color, ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = Enum.PartType.Ball, Enum.Material.Neon, WHITE, true, false, false, false, false
	ball.Size, ball.CFrame, ball.Parent = V(1, 1, 1), spot.CFrame, spot
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = CYAN, 46, 14, spot
	local wave = Ring.new(spot, 1.1, CYAN)
	emitter(spot, "rbxasset://textures/particles/sparkles_main.dds", { -- thin streaks, thrown up and out
		Size = NumberSequence.new(1.1, 0), Squash = NumberSequence.new(2.2), Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(0.35, 1), Speed = NumberRange.new(28, 70),
		SpreadAngle = Vector2.new(75, 75), Acceleration = V(0, -90, 0), Color = ColorSequence.new(WHITE, CYAN), LightEmission = 1, LightInfluence = 0,
	}):Emit(40)
	emitter(spot, "rbxasset://textures/particles/smoke_main.dds", {
		Size = NumberSequence.new(4, 15), Lifetime = NumberRange.new(1.2, 2.6), Speed = NumberRange.new(8, 26), SpreadAngle = Vector2.new(70, 70), Drag = 3, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
		Color = ColorSequence.new(Color3.fromRGB(92, 82, 78)), LightInfluence = 1, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) }),
	}):Emit(26)
	SoundRecipes.play("MortarHit", if viewing then nil else at, if viewing then 0.6 else 1)
	if not viewing then
		jolt(1.3, at, 110)
	end
	local born = os.clock()
	local loop
	loop = RunService.Heartbeat:Connect(function()
		local t = os.clock() - born
		local u = math.min(t / 0.28, 1)
		ball.Size = Vector3.one * (2 + 11 * math.sqrt(u))
		ball.Transparency = u
		ball.Color = WHITE:Lerp(CYAN, u)
		light.Brightness = 14 * math.exp(-t * 7)
		wave.move(2 + (MortarRules.SPLASH - 2) * math.sqrt(math.min(t / 0.4, 1)))
		wave.fade(0.9 * (1 - math.min(t / 0.5, 1)))
		if t > 3.4 then
			loop:Disconnect()
			spot:Destroy()
		end
	end)
end

Net.listen("MortarShot", function(model: any, from: any, speed: any, time: any)
	if typeof(from) ~= "Vector3" or typeof(speed) ~= "Vector3" or typeof(time) ~= "number" then
		return
	end
	local target = MortarRules.at(from, speed, time)
	SoundRecipes.play("MortarFire", if viewing then nil else from, if viewing then 0.6 else 1)
	local shell = Instance.new("Part")
	shell.Name, shell.Shape, shell.Material, shell.Color, shell.Size = "MortarShell", Enum.PartType.Ball, Enum.Material.Neon, WHITE, Vector3.one * 1.3
	shell.Anchored, shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.CastShadow, shell.CFrame = true, false, false, false, false, CFrame.new(from)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = CYAN, 26, 5, shell
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera, trail.LightEmission, trail.LightInfluence = dot(shell, V(0, 0.55, 0)), dot(shell, V(0, -0.55, 0)), 0.55, true, 1, 0
	trail.Color, trail.Transparency, trail.WidthScale, trail.Parent = ColorSequence.new(WHITE, CYAN), NumberSequence.new(0.1, 1), NumberSequence.new(1, 0.2), shell
	shell.Parent = Workspace
	local mark = ghost("MortarMark", V(1, 1, 1))
	mark.CFrame, mark.Parent = CFrame.new(target), Workspace
	local edge, closing = Ring.new(mark, 0.3, CYAN, 0.8), Ring.new(mark, 0.45, CYAN, 0.8)
	edge.move(MortarRules.SPLASH)
	local born = os.clock()
	local loop
	loop = RunService.Heartbeat:Connect(function()
		local t = os.clock() - born
		if t >= time then
			loop:Disconnect()
			shell:Destroy()
			mark:Destroy()
			hit(target)
			return
		end
		shell.CFrame = CFrame.new(MortarRules.at(from, speed, t))
		local u = t / time
		edge.fade(0.7 * math.min(1, t * 4))
		closing.move(MortarRules.SPLASH * (1 - u) + 0.5) -- shut when it lands
		closing.fade(0.9 * u)
	end)
end)

-- ===== the view from above =====
local HEIGHT, TILT, IN = 122, 0.3, 0.45 -- studs up, how far back per stud up, seconds to rise there
local PAN = 0.45 -- how much of the way to the spot the view goes along

local gui = H.screen("MortarView", 6, Enum.ScreenInsets.DeviceSafeInsets)
gui.Enabled = false
local top = H.new("Frame", "Top", gui, "Layout", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), AutomaticSize = Enum.AutomaticSize.XY })
H.list(top, false, 2).HorizontalAlignment = Enum.HorizontalAlignment.Center
H.label(top, "Title", "PLASMA MORTAR", { tag = "Title", order = 1 })
local hint = H.label(top, "Hint", "", { order = 2 })
hint.TextStrokeTransparency = 0.5
local row = H.new("Frame", "Buttons", gui, "Layout", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), AutomaticSize = Enum.AutomaticSize.XY })
H.list(row, true, 10)
local fire: () -> ()
local close: () -> ()
local _, _, fireWord = H.button(row, "Fire", { text = "FIRE", icon = "crosshairs", tag = "PrimaryButton", height = 52, order = 1, key = Enum.KeyCode.F, gamepad = Enum.KeyCode.ButtonR2, onPress = function()
	fire()
end })
H.button(row, "Leave", { text = "Leave", icon = "x", tag = "QuietButton", height = 52, order = 2, key = Enum.KeyCode.E, gamepad = Enum.KeyCode.ButtonB, onPress = function()
	close()
end })

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances, ground.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, false

-- The circles are drawn on the screen, over the land where they belong: in the world every hill hides a piece of them.
local function circle(name: string, thick: number, clear: number): (Frame, UIStroke)
	local c = H.new("Frame", name, gui, nil, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = -1 })
	local round, line = Instance.new("UICorner"), Instance.new("UIStroke")
	round.CornerRadius, round.Parent = UDim.new(0.5, 0), c
	line.Thickness, line.Color, line.Transparency, line.Parent = thick, CYAN, clear, c
	return c, line
end
local far = circle("Reach", 3, 0.3)
local splash, splashLine = circle("Splash", 4, 0.05)
local core, coreLine = circle("Core", 4, 0.05)
-- face: the way that is up on the screen
local function lay(c: Frame, camera: Camera, middle: Vector3, radius: number, face: Vector3)
	local side = V(-face.Z, 0, face.X)
	local function on(at: Vector3): Vector2
		local p = camera:WorldToScreenPoint(at)
		return Vector2.new(p.X, p.Y) - gui.AbsolutePosition
	end
	local l, r, u, d = on(middle - side * radius), on(middle + side * radius), on(middle + face * radius), on(middle - face * radius)
	c.Position = UDim2.fromOffset((l.X + r.X) / 2, (u.Y + d.Y) / 2)
	c.Size = UDim2.fromOffset(math.abs(r.X - l.X), math.abs(r.X - l.X)) -- round: the slight tilt of the view doesn't show
end
local lamp = Instance.new("ColorCorrectionEffect") -- the beach is in twilight; from up here you have to read it
lamp.Brightness, lamp.Contrast, lamp.Saturation = 0.2, 0.5, -0.1

local signs: { [Player]: TextLabel } = {}
local marks: { [Instance]: Highlight } = {}
local shown: { [BasePart]: number } = {} -- your own body, which first person hides: how hidden each part was

local aim, rose, startedAt = Vector3.zero, 0, CFrame.identity
local wasMouse: Vector2? = nil
local anchored: BasePart? = nil

local function base(model: Model): CFrame
	local body = model.PrimaryPart :: BasePart
	return body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
end

-- What is on the ground under this point of the screen.
local function under(point: Vector2, level: number): Vector3
	local camera = Workspace.CurrentCamera :: Camera
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	local seen = Workspace:Raycast(ray.Origin, ray.Direction * 600, ground)
	return if seen then seen.Position else ray.Origin + ray.Direction * ((level - ray.Origin.Y) / math.min(ray.Direction.Y, -0.05))
end

local function overhead(model: Model): CFrame
	local at = base(model)
	local face = at.LookVector
	local over = at.Position + (aim - at.Position) * V(1, 0, 1) * PAN
	return CFrame.lookAt(over + V(0, HEIGHT, 0) - face * HEIGHT * TILT, over, face)
end

local function mayStay(model: Model): boolean
	local char = player.Character
	return model.Parent ~= nil and not model:GetAttribute("Dead") and char ~= nil and char.PrimaryPart ~= nil and player:GetAttribute("Aboard") == false
		and not player:GetAttribute("Dropping") and not player:GetAttribute("Downed") and not state:GetAttribute("Paused")
end

local function reload(model: Model): number -- seconds left
	local ready = model:GetAttribute("ReadyAt")
	return if typeof(ready) == "number" then math.max(0, ready - Workspace:GetServerTimeNow()) else 0
end

local function follow(dt: number)
	local model, camera = viewing, Workspace.CurrentCamera
	if not model or not camera or not mayStay(model) then
		close()
		return
	end
	local at = base(model)
	-- a mouse points; a finger drags (below); a stick pushes
	local mode = H.inputMode()
	if mode == "Gamepad" then
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if input.KeyCode == Enum.KeyCode.Thumbstick1 and input.Position.Magnitude > 0.15 then
				aim += (at.RightVector * input.Position.X + at.LookVector * input.Position.Y) * 75 * dt
			end
		end
	elseif mode ~= "Touch" and rose >= 1 then
		aim = under(UserInputService:GetMouseLocation(), at.Position.Y)
	end
	aim = MortarRules.reach(at.Position, aim)
	local land = Workspace:Raycast(V(aim.X, at.Position.Y + 150, aim.Z), V(0, -300, 0), ground)
	aim = if land then land.Position else aim
	model:SetAttribute("AimAt", aim) -- only here: the tube follows your hand; the server's own answer comes with the shot
	for part in shown do
		part.LocalTransparencyModifier = 0
	end

	rose = math.min(1, rose + dt / IN)
	local u = rose * rose * (3 - 2 * rose)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = if rose < 1 then startedAt:Lerp(overhead(model), u) else camera.CFrame:Lerp(overhead(model), 1 - math.exp(-dt * 9))
	camera.Focus = CFrame.new(aim)
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default

	local left = reload(model)
	local ready = left <= 0
	fireWord.Text = if ready then "FIRE" else string.format("RELOADING  %.1f", left)
	local color = if ready then WHITE else HEAT
	splashLine.Color, coreLine.Color = color, color
	lay(far, camera, at.Position, MortarRules.RANGE, at.LookVector)
	lay(splash, camera, aim, MortarRules.SPLASH, at.LookVector)
	lay(core, camera, aim, 1.2, at.LookVector)

	-- who is where
	local robots, seen = Workspace:FindFirstChild("ActiveRobots"), {}
	for _, robot in if robots then robots:GetChildren() else {} do
		local humanoid = robot:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			seen[robot] = true
			if not marks[robot] then
				local mark = Instance.new("Highlight")
				mark.FillColor, mark.OutlineColor, mark.FillTransparency, mark.DepthMode = RED, RED, 0.25, Enum.HighlightDepthMode.AlwaysOnTop
				mark.Adornee, mark.Parent = robot, gui
				marks[robot] = mark
			end
		end
	end
	for robot, mark in marks do
		if not seen[robot] then
			mark:Destroy()
			marks[robot] = nil
		end
	end
	for _, who in Players:GetPlayers() do
		local root = who:GetAttribute("Aboard") == false and who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		local b = signs[who]
		if root and root:IsA("BasePart") then
			local word = b
			if not word then
				word = H.label(gui, "Sign", if who == player then "YOU" else who.DisplayName, { tag = "Strong" }) :: TextLabel
				word.AnchorPoint, word.TextStrokeTransparency = Vector2.new(0.5, 1), 0.3
				signs[who] = word
			end
			local on = camera:WorldToScreenPoint(root.Position + V(0, 3, 0))
			word.Position = UDim2.fromOffset(on.X - gui.AbsolutePosition.X, on.Y - gui.AbsolutePosition.Y - 8)
		elseif b then
			b:Destroy()
			signs[who] = nil
		end
	end
end

function fire()
	local model = viewing
	if model and rose >= 1 and reload(model) <= 0 then
		Net.fire("FireMortar", model, aim)
	end
end

function close()
	local model = viewing
	if not model then
		return
	end
	viewing = nil
	RunService:UnbindFromRenderStep("MortarView")
	gui.Enabled, lamp.Parent = false, nil
	for part, hidden in shown do
		part.LocalTransparencyModifier = hidden
	end
	table.clear(shown)
	for _, list in { marks, signs } :: { any } do
		for key, thing in list do
			thing:Destroy()
			list[key] = nil
		end
	end
	if anchored then
		anchored.Anchored = false
		anchored = nil
	end
	local camera = Workspace.CurrentCamera
	if camera and not player:GetAttribute("Dropping") then
		camera.CameraType = Enum.CameraType.Custom
	end
	task.delay(0.2, function() -- the E that closed it must not open it again
		PromptService.Enabled = viewing == nil
	end)
	player:SetAttribute("Mortar", nil)
end

local function open(model: Model)
	local char, camera = player.Character, Workspace.CurrentCamera
	local root = char and char.PrimaryPart
	if viewing or not char or not root or not camera or not mayStay(model) or player:GetAttribute("Placing") then
		return
	end
	viewing, rose, startedAt = model, 0, camera.CFrame
	local at = base(model)
	aim = at.Position + at.LookVector * 60
	root.Anchored, anchored = true, root -- your body waits at the mortar
	PromptService.Enabled = false
	player:SetAttribute("Mortar", true)
	hint.Text = if H.inputMode() == "Touch" then "Drag to choose where the round lands" elseif H.inputMode() == "Gamepad" then "Choose where the round lands" else "Point and click where the round should land"
	gui.Enabled, lamp.Parent = true, camera
	for _, part in char:GetDescendants() do
		if part:IsA("BasePart") then
			shown[part] = part.LocalTransparencyModifier
		end
	end
	RunService:BindToRenderStep("MortarView", Enum.RenderPriority.Camera.Value + 5, follow)
end

PromptService.PromptTriggered:Connect(function(prompt)
	local model = prompt:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("Kind") == "Mortar" then
		open(model)
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if viewing and not gameProcessed then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			fire()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			wasMouse = Vector2.new(input.Position.X, input.Position.Y)
		end
	end
end)
UserInputService.InputChanged:Connect(function(input)
	local was, model = wasMouse, viewing
	if model and was and input.UserInputType == Enum.UserInputType.Touch then
		local now = Vector2.new(input.Position.X, input.Position.Y)
		local by = (now - was) * (HEIGHT * 1.9 / (Workspace.CurrentCamera :: Camera).ViewportSize.Y) -- the spot keeps up with the finger, and a little more
		local at = base(model)
		aim += at.RightVector * by.X - at.LookVector * by.Y
		wasMouse = now
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		wasMouse = nil
	end
end)
player.CharacterRemoving:Connect(function()
	anchored = nil
	close()
end)
