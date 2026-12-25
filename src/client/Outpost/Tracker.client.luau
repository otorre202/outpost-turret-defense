--!strict
-- The motion tracker on your visor: ahead is up, and the ticks round it turn like a compass. A pulse runs out from you; what it passes
-- lights up and fades until the next one. Red: troopers within RANGE, bigger for an elite. Red triangle: an enemy ship; red diamond: a tank. Cyan: your
-- partner and your turrets. White diamond: where your ride home lands. Partner, ship, tank and diamond stay on the rim when they are further away.
-- Beside it, only when there are any: how many are near and how close the nearest is (not on a phone).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Marker = require(Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local DropshipRules = require(Shared.Rules:WaitForChild("DropshipRules"))
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local Holo = require(script.Parent:WaitForChild("Holo"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local RANGE = 90 -- studs: they open fire at 60
local RADIUS = 58 -- HUD units
local PULSE, RUN = 2.2, 0.9 -- seconds from one to the next, and how long it takes to the rim
local RED, CYAN, WHITE, DARK, MUTED = Color3.fromRGB(255, 70, 52), Color3.fromRGB(70, 225, 255), Color3.fromRGB(239, 245, 249), Color3.fromRGB(8, 17, 29), Color3.fromRGB(172, 195, 210)
local DISPLAY = Fonts.display()
local BODY = Fonts.body()

local float = player:WaitForChild("PlayerGui"):WaitForChild("OutpostHUD"):WaitForChild("Root"):WaitForChild("Float") :: Frame
local panel = Instance.new("Frame")
panel.Name, panel.Size, panel.BackgroundTransparency, panel.Visible, panel.Parent = "Tracker", UDim2.fromOffset(276, 142), 1, false, float
local scale = Instance.new("UIScale")
scale.Parent = panel

-- ===== the dial
local middle = Vector2.one / 2
local function circle(parent: Instance, size: UDim2, thick: number, clear: number): (Frame, UIStroke)
	local f, corner, line = Instance.new("Frame"), Instance.new("UICorner"), Instance.new("UIStroke")
	f.AnchorPoint, f.Position, f.Size, f.BackgroundTransparency, f.Parent = middle, UDim2.fromScale(0.5, 0.5), size, 1, parent
	corner.CornerRadius, corner.Parent = UDim.new(1, 0), f
	line.Color, line.Thickness, line.Transparency, line.Parent = CYAN, thick, clear, f
	return f, line
end
local dial = Instance.new("Frame")
dial.Name, dial.AnchorPoint, dial.Position, dial.Size, dial.BackgroundTransparency, dial.Parent = "Dial", middle, UDim2.fromOffset(78, 72), UDim2.fromOffset(RADIUS * 2, RADIUS * 2), 1, panel
for name, it in { haze = { DARK, 0.3, 2.1, -3 }, dial = { CYAN, 0.12, 74 / 58, -2 } } :: { [string]: { any } } do -- the picture is 74 out where its rim is 58; its rings stand at 60 studs, inside which they shoot, and at 30
	local l = HudIcons.new(name, dial, it[1], it[2])
	l.AnchorPoint, l.Position, l.Size, l.ZIndex = middle, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(it[3], it[3]), it[4]
end
local cone = HudIcons.new("cone", dial, CYAN, 0.45)
cone.Size = UDim2.fromScale(1, 1)
local pulse, pulseLine = circle(dial, UDim2.new(), 2, 1)
local rose = Instance.new("Frame") -- turns with your heading
rose.AnchorPoint, rose.Position, rose.Size, rose.BackgroundTransparency, rose.Parent = middle, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1, dial
for i = 0, 35 do
	local tick, a, long = Instance.new("Frame"), math.rad(i * 10), i % 9 == 0
	tick.AnchorPoint, tick.BorderSizePixel, tick.BackgroundColor3 = middle, 0, if i == 0 then WHITE else CYAN
	tick.Size, tick.BackgroundTransparency, tick.Rotation = UDim2.fromOffset(if long then 2 else 1, if long then 7 elseif i % 3 == 0 then 5 else 3), if long then 0 else 0.45, i * 10
	tick.Position, tick.Parent = UDim2.fromOffset(RADIUS + math.sin(a) * (RADIUS + 3.5), RADIUS - math.cos(a) * (RADIUS + 3.5)), rose
end
local north = Instance.new("TextLabel")
north.Text, north.FontFace, north.TextSize, north.TextColor3, north.BackgroundTransparency = "N", DISPLAY, 11, WHITE, 1
north.AnchorPoint, north.Position, north.Size, north.Parent = middle, UDim2.fromOffset(RADIUS, -14), UDim2.fromOffset(14, 14), rose
local me = HudIcons.new("arrow", dial, WHITE, 0)
me.AnchorPoint, me.Position, me.Size, me.ZIndex = middle, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(15, 15), 4

-- ===== the readings
local readings = Instance.new("Frame")
readings.Name, readings.Size, readings.BackgroundTransparency, readings.Parent = "Readings", UDim2.fromScale(1, 1), 1, panel
local function reading(y: number, word: string): TextLabel
	local small, big = Instance.new("TextLabel"), Instance.new("TextLabel")
	for t, it in { [small] = { BODY, 13, MUTED, y }, [big] = { DISPLAY, 21, WHITE, y + 13 } } :: { [TextLabel]: { any } } do
		t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.TextXAlignment = it[1], it[2], it[3], 1, Enum.TextXAlignment.Left
		t.TextStrokeColor3, t.TextStrokeTransparency = DARK, 0.6
		t.Position, t.Size, t.Parent = UDim2.fromOffset(162, it[4]), UDim2.fromOffset(110, it[2] + 3), readings
	end
	small.Text = word
	Holo.glow(big, nil, 0.55)
	return big
end
local contacts, nearest = reading(32, "CONTACTS"), reading(76, "NEAREST")

-- bottom left; on touch the thumbstick is there, so the dial alone hangs under the turret slots
local function fit()
	local s = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	scale.Scale = s * (if touch then 0.8 else 1)
	panel.Rotation = if touch then 0 else 2 -- the glass curves away
	if touch then
		panel.AnchorPoint, panel.Position = Vector2.zero, UDim2.fromOffset(6, 182)
	else
		panel.AnchorPoint, panel.Position = Vector2.new(0, 1), UDim2.new(0, 20, 1, -54 * s)
	end
end
(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
fit()

local dots: { ImageLabel } = {}
local used = 0
local beat = 0 -- seconds into this pulse
-- steady: it doesn't wait for the pulse
local function dot(at: Vector2, color: Color3, size: number, shape: string, clear: number, steady: boolean?)
	used += 1
	local d = dots[used]
	if not d then
		d = HudIcons.new(shape, dial, color, 0)
		d.AnchorPoint, d.ZIndex = middle, 3
		dots[used] = d
	end
	local since = (beat - at.Magnitude * RUN) % PULSE -- since the pulse passed it
	local fresh = if steady then 0 else math.exp(-since * 2.4)
	HudIcons.show(d, shape)
	d.Position, d.Size = UDim2.fromScale(0.5 + at.X / 2, 0.5 + at.Y / 2), UDim2.fromOffset(size * (1 + 0.35 * fresh), size * (1 + 0.35 * fresh))
	d.ImageColor3, d.ImageTransparency, d.Visible = color:Lerp(WHITE, 0.5 * fresh), if steady then clear else 1 - (1 - clear) * (0.75 + 0.25 * fresh), true
end

RunService.RenderStepped:Connect(function()
	local camera, char = Workspace.CurrentCamera, player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	panel.Visible = player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Mortar") and camera ~= nil and root ~= nil
	if not panel.Visible or not (camera and root and root:IsA("BasePart")) then
		return
	end
	local look, here = camera.CFrame.LookVector, root.Position
	beat = os.clock() % PULSE
	local out = math.clamp(beat / RUN, 0, 1)
	pulse.Size, pulseLine.Transparency = UDim2.fromScale(out, out), 0.3 + 0.7 * out ^ 2
	local north = math.deg(math.atan2(look.X, -look.Z)) % 360 -- -Z is north
	rose.Rotation = -north

	used = 0
	local count, close = 0, math.huge
	local robots = Workspace:FindFirstChild("ActiveRobots")
	for _, robot in if robots then robots:GetChildren() else {} do
		local body, humanoid = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChildOfClass("Humanoid")
		if body and body:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			local at, near = Marker.track(look, body.Position - here, RANGE)
			if near then
				count += 1
				close = math.min(close, (body.Position - here).Magnitude)
				dot(at, RED, if body.Size.Y > 2.2 then 30 else 23, "dot", 0.45 * at.Magnitude ^ 3) -- fades in at the rim
			end
		end
	end
	local armor = Workspace:FindFirstChild("EnemyArmor")
	for _, tank in if armor then armor:GetChildren() else {} do
		local body = tank:FindFirstChild("Body")
		if body and body:IsA("BasePart") and not tank:GetAttribute("Dead") then
			local off = body.Position - here
			count += 1
			close = math.min(close, off.Magnitude)
			dot((Marker.track(look, off, RANGE)), RED, 20, "diamond", if os.clock() % 0.8 < 0.4 then 0 else 0.35, true)
		end
	end
	readings.Visible = count > 0 and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch
	if count > 0 then
		contacts.Text, contacts.TextColor3 = tostring(count), RED
		nearest.Text, nearest.TextColor3 = `{math.floor(close)} m`, if close < 30 then RED else WHITE
	end
	local air = Workspace:FindFirstChild("EnemyAir")
	for _, ship in if air then air:GetChildren() else {} do
		local field, flight, born = DropshipRules.read(ship)
		if field and not ship:GetAttribute("Down") then
			local place = (field * DropshipRules.at(Workspace:GetServerTimeNow() - born, flight)).Position
			dot((Marker.track(look, place - here, RANGE)), RED, 17, "arrow", if os.clock() % 0.5 < 0.25 then 0 else 0.4, true)
		end
	end
	local ours = Workspace:FindFirstChild("FriendlyAir")
	for _, craft in if ours then ours:GetChildren() else {} do
		local heart = craft:FindFirstChild("Heart", true)
		if heart and heart:IsA("BasePart") then
			dot((Marker.track(look, heart.Position - here, RANGE)), CYAN, 17, "arrow", 0.1, true)
		end
	end
	for _, turret in CollectionService:GetTagged("Turret") do
		if turret:IsA("Model") then
			local at, near = Marker.track(look, turret:GetPivot().Position - here, RANGE)
			if near then
				dot(at, CYAN, 12, "diamond", 0.1, true)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local body = other ~= player and other:GetAttribute("Aboard") == false and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if body and body:IsA("BasePart") then
			dot((Marker.track(look, body.Position - here, RANGE)), CYAN, 22, "dot", 0, true)
		end
	end
	local zone = state:GetAttribute("PickupAt")
	if typeof(zone) == "Vector3" then
		dot((Marker.track(look, zone - here, RANGE)), WHITE, 14, "diamond", 0, true)
	end
	for i = used + 1, #dots do
		dots[i].Visible = false
	end
end)
