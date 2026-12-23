--!strict
-- The extraction portal as you see it: a ring on the ground, a column of light you can find from anywhere, and a marker
-- with the distance that waits on the edge of the screen when the portal is not in view. The server decides where it is and how far it has charged (GameState PortalAt, PortalCharge).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules")
local RunRules = require(Rules:WaitForChild("RunRules"))
local Marker = require(Rules:WaitForChild("Marker"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local state = ReplicatedStorage:WaitForChild("GameState")
local player = Players.LocalPlayer
local CYAN = Color3.fromRGB(70, 225, 255)
local RADIUS = RunRules.PORTAL_RADIUS

local base = Instance.new("Part")
base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency, base.Size = "ExtractionPortal", true, false, false, false, 1, Vector3.one

local function attachment(cf: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.CFrame, a.Parent = cf, base
	return a
end
local function beam(from: Attachment, to: Attachment, width: number, color: Color3): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.FaceCamera, b.LightEmission, b.LightInfluence = from, to, true, 1, 0
	b.Width0, b.Width1, b.Color, b.Parent = width, width, ColorSequence.new(color), base
	return b
end

-- a circle from four curved beams
local function ring(width: number): { move: (radius: number) -> (), beams: { Beam } }
	local points, beams = {}, {}
	for i = 0, 3 do
		points[i] = attachment(CFrame.identity)
	end
	for i = 0, 3 do
		local b = beam(points[i], points[(i + 1) % 4], width, CYAN)
		b.Segments = 16
		table.insert(beams, b)
	end
	return {
		beams = beams,
		move = function(radius: number)
			for i = 0, 3 do
				local a = i * math.pi / 2
				local out = Vector3.new(math.cos(a), 0, math.sin(a))
				points[i].Position = out * radius + Vector3.new(0, 0.35, 0)
				points[i].Axis = Vector3.new(-math.sin(a), 0, math.cos(a)) -- along the circle
			end
			for _, b in beams do
				b.CurveSize0, b.CurveSize1 = radius * 0.5523, radius * 0.5523 -- a quarter circle as a Bezier curve
			end
		end,
	}
end

local edge, filling = ring(0.7), ring(0.35)
edge.move(RADIUS)
local ground, sky = attachment(CFrame.new(0, 0, 0)), attachment(CFrame.new(0, 220, 0))
-- The column: strips inside each other, each one faint, so it has no hard edge (the heat wake's trick).
local column = {}
for i = 0, 23 do
	local u = i / 23 -- 0 = the core, 1 = the rim
	table.insert(column, beam(ground, sky, 0.6 + 9.9 * u, Color3.fromRGB(225, 250, 255):Lerp(CYAN, math.min(1, u * 2))))
end
local glow = Instance.new("PointLight")
glow.Color, glow.Range, glow.Brightness, glow.Shadows = CYAN, 34, 0, false
glow.Parent = attachment(CFrame.new(0, 5, 0))
local motes = Instance.new("ParticleEmitter")
motes.Texture, motes.Color, motes.LightEmission, motes.LightInfluence = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(CYAN), 1, 0
motes.Shape, motes.ShapeStyle, motes.ShapeInOut = Enum.ParticleEmitterShape.Cylinder, Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Outward
motes.EmissionDirection, motes.Speed, motes.Lifetime = Enum.NormalId.Top, NumberRange.new(5, 11), NumberRange.new(1, 2)
motes.Size, motes.Transparency, motes.Rate = NumberSequence.new(0.35, 0), NumberSequence.new(0.2, 1), 0
local floor = Instance.new("Part")
floor.Name, floor.Anchored, floor.CanCollide, floor.CanQuery, floor.CanTouch, floor.Transparency = "Motes", true, false, false, false, 1
floor.Size = Vector3.new(RADIUS * 2, 0.5, RADIUS * 2)
floor.Parent, motes.Parent = base, floor

local sign = Instance.new("ScreenGui")
sign.Name, sign.ResetOnSpawn, sign.ScreenInsets, sign.Enabled = "PortalSign", false, Enum.ScreenInsets.None, false
sign.Parent = player:WaitForChild("PlayerGui")
local words = Instance.new("TextLabel")
words.BackgroundTransparency, words.Size, words.TextSize, words.TextColor3, words.TextStrokeTransparency = 1, UDim2.fromOffset(160, 24), 18, CYAN, 0.4
words.FontFace = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
words.AnchorPoint, words.Parent = Vector2.new(0.5, 0.5), sign

-- Opens over a second and closes over a second: `level` chases the server's answer, nothing is switched.
local level, charge = 0, 0
local hum: SoundRecipes.Handle? = nil
local conn: RBXScriptConnection? = nil

local function draw(dt: number)
	local at = state:GetAttribute("PortalAt")
	local open = typeof(at) == "Vector3"
	level = math.clamp(level + (if open then dt else -dt), 0, 1)
	if level == 0 and not open then
		base.Parent = nil
		sign.Enabled = false
		if conn then
			conn:Disconnect()
			conn = nil
		end
		return
	end
	local target = (state:GetAttribute("PortalCharge") :: number? or 0) / RunRules.PORTAL_HOLD
	charge += (target - charge) * math.min(1, dt * 4)
	local pulse = 1 + 0.12 * math.sin(os.clock() * (3 + 9 * charge))
	local alpha = level * level * pulse
	filling.move(math.max(0.5, RADIUS * charge))
	for _, b in edge.beams do
		b.Transparency = NumberSequence.new(math.clamp(1 - 0.85 * alpha, 0, 1))
	end
	for _, b in filling.beams do
		b.Transparency = NumberSequence.new(math.clamp(1 - 0.7 * alpha * math.min(1, charge * 8), 0, 1))
	end
	for _, b in column do
		b.Transparency = NumberSequence.new(math.clamp(1 - (0.035 + 0.045 * charge) * alpha, 0, 1), 1)
	end
	glow.Brightness = (1 + 1.5 * charge) * alpha
	motes.Rate = (14 + 50 * charge) * level
	local camera = Workspace.CurrentCamera
	sign.Enabled = open and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping")
	if camera and sign.Enabled then
		local at2d = Marker.place(camera:WorldToViewportPoint(base.Position + Vector3.new(0, 12, 0)), camera.ViewportSize, Vector2.new(100, 70))
		words.Position = UDim2.fromOffset(at2d.X, at2d.Y)
		words.Text = string.format("PORTAL  %d m", math.floor((camera.CFrame.Position - base.Position).Magnitude * 0.28 + 0.5)) -- a stud is 0.28 m
	end
end

local function sync()
	local at = state:GetAttribute("PortalAt")
	if typeof(at) == "Vector3" then
		charge = 0
		base.CFrame = CFrame.new(at)
		floor.CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0))
		base.Parent = Workspace
		if player:GetAttribute("Aboard") == false then
			SoundRecipes.play("PortalOpen")
		end
		hum = SoundRecipes.play("PortalHum", base, 1, 1.5)
		if not conn then
			conn = RunService.Heartbeat:Connect(draw)
		end
	else
		SoundRecipes.fade(hum, 1.2)
	end
end
state:GetAttributeChangedSignal("PortalAt"):Connect(sync)
sync()
