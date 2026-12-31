--!strict
-- The hologram screen behind drop pods 3 and 4 (owner, 2026-12-24): whoever fights on the planet, live, over their shoulder. It shows
-- them one after another. E at the rail puts you right there: the real beach, the same view, from one to the next, and back.
-- With nobody down there it is a model of the beachhead.
-- The picture on the screen is LiveView's; both views are ChaseCam's. Local attributes: Watching keeps your own gun and HUD away,
-- LiveSpot is where the screen looks, so that Troopers poses the enemies there.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Arsenal = require(Shared.Config:WaitForChild("Arsenal"))
local ShopRules = require(Shared:WaitForChild("Rules"):WaitForChild("ShopRules"))
local ArmorRules = require(Shared.Rules:WaitForChild("ArmorRules"))
local ClassRules = require(Shared.Rules:WaitForChild("ClassRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local ChaseCam = require(script.Parent:WaitForChild("ChaseCam"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local LiveView = require(script.Parent:WaitForChild("LiveView"))
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local state = ReplicatedStorage:WaitForChild("GameState")
local V = Vector3.new
local CYAN, PALE, MUTED, RED, GREEN, DARK, GOLD = Color3.fromRGB(70, 225, 255), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 195, 210), Color3.fromRGB(255, 72, 56), Color3.fromRGB(120, 230, 165), Color3.fromRGB(6, 14, 24), Color3.fromRGB(255, 190, 72)
local WIDE, TALL = 19.5, 10.95 -- studs
local PIXELS = 56 -- to a stud
local EACH = 14 -- seconds with one of them before it is the next one's turn
local NEAR = 75 -- studs from the screen: further off, or looking away, the picture stands still

playerGui:WaitForChild("OutpostHUD") -- its style sheet comes first
local ship = Workspace:WaitForChild("LongWatch", 60) :: Model
if not ship then
	return
end
local home = CFrame.new(ship:GetPivot().Position) -- the deck, in the middle of the room; the after end is +Z
local FACE = home * CFrame.new(0, 9.6, 45.5) -- the picture's middle, right on the after wall (its door starts at 46.6); its front looks into the room

-- ===== who there is to see
type Target = { model: Model, who: Player? }
local function targets(): { Target }
	local list = {}
	for _, who in Players:GetPlayers() do
		if who ~= player and who:GetAttribute("Haul") ~= nil and who:GetAttribute("Aboard") == false and not who:GetAttribute("Riding") and not who:GetAttribute("Dropping") and who.Character then
			table.insert(list, { model = who.Character, who = who })
		end
	end
	if state:GetAttribute("QA_Watch") then -- QA only, alone in Studio: a trooper stands in
		local robots = Workspace:FindFirstChild("ActiveRobots")
		for _, robot in if robots then robots:GetChildren() else {} do
			table.insert(list, { model = robot :: Model, who = nil })
		end
	end
	return list
end
local list: { Target } = {}
local shown: Target? = nil
local since = 0
local function turn(by: number)
	local at = 0
	for i, t in list do
		if shown and t.model == shown.model then
			at = i
		end
	end
	shown = if #list > 0 then list[(at - 1 + by) % #list + 1] else nil
	since = 0
end

-- ===== the projector
local room = Instance.new("Folder")
room.Name, room.Parent = "HoloScreen", ship
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("FieldKit")
local function piece(name: string, at: CFrame, scale: number): { BasePart }
	local parts = {}
	for _, src in kit:GetChildren() do
		if src:IsA("BasePart") and src.Name:find("^" .. name .. "_%a+$") then
			local p, seat = src:Clone(), src.PivotOffset:Inverse()
			p.Size *= scale
			p.PivotOffset, p.CFrame, p.Parent = CFrame.identity, at * (seat.Rotation + seat.Position * scale), room
			table.insert(parts, p)
		end
	end
	return parts
end
local FOOT = home * CFrame.new(0, 0, 44.8)
piece("Holo_Base", FOOT, 1.29)
for _, side in { -1, 1 } do
	piece("Holo_Post", FOOT * CFrame.new(side * 10.7, 0, 0), 1.35)
end
local function sheet(name: string, size: Vector3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = name, size, at, 1, true, false, false, false, false, room
	return p
end
local screen = sheet("Screen", V(WIDE, TALL, 0.05), FACE)
local glow = Instance.new("SurfaceLight")
glow.Face, glow.Angle, glow.Range, glow.Color, glow.Brightness, glow.Shadows, glow.Parent = Enum.NormalId.Front, 130, 32, CYAN, 1.1, false, screen
-- the light it is made of: a fan from the projector up to the picture's lower edge
local fan = {}
for i = -3, 3 do
	local low, high, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	low.Parent, high.Parent = screen, screen
	low.WorldPosition, high.WorldPosition = (FOOT * CFrame.new(i * 2.58, 1.05, 0)).Position, (FACE * CFrame.new(i * WIDE / 7, -TALL / 2, 0)).Position
	beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.LightEmission, beam.LightInfluence = low, high, 0.75, WIDE / 7, true, 1, 0
	beam.Color, beam.Transparency, beam.Parent = ColorSequence.new(CYAN), NumberSequence.new(0.72, 0.95), screen
	table.insert(fan, beam)
end

-- ===== the picture
local gui = Instance.new("SurfaceGui")
gui.Name, gui.Adornee, gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Brightness = "HoloScreenGui", screen, Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, PIXELS, 0, 1.25
gui.ClipsDescendants, gui.ResetOnSpawn, gui.Active, gui.MaxDistance, gui.Parent = true, false, false, 120, playerGui
local function box(parent: Instance, name: string, at: UDim2, size: UDim2, color: Color3, clear: number): Frame
	local f = Instance.new("Frame")
	f.Name, f.Position, f.Size, f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.Parent = name, at, size, color, clear, 0, parent
	return f
end
local function text(parent: Instance, name: string, font: Font, size: number, color: Color3, at: UDim2, anchor: Vector2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.TextStrokeColor3, t.TextStrokeTransparency = name, font, size, color, 1, DARK, 0.4
	t.AutomaticSize, t.AnchorPoint, t.Position, t.Size, t.Parent = Enum.AutomaticSize.XY, anchor, at, UDim2.new(), parent
	return t
end
local live = box(gui, "Live", UDim2.new(), UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 0.04)
local sky = Instance.new("UIGradient") -- the dusty evening over the beach, behind the copy of it
sky.Rotation, sky.Color, sky.Parent = 90, ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(88, 74, 52)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(150, 128, 92)), ColorSequenceKeypoint.new(0.52, Color3.fromRGB(206, 180, 132)), ColorSequenceKeypoint.new(1, Color3.fromRGB(112, 88, 62)) }), live
local view = Instance.new("ViewportFrame")
view.Name, view.Size, view.BackgroundTransparency, view.Parent = "Picture", UDim2.fromScale(1, 1), 1, live
local low = ShipLight.lowQuality()
local copyOf = LiveView.new(view, low)

-- Name, class, health and armor of whoever it shows. On the screen, and larger on yours while you are there. fill(target).
local function card(parent: Instance, k: number): (Target?) -> ()
	local plate = box(parent, "Card", UDim2.new(0, 44 * k, 1, -44 * k), UDim2.fromOffset(430 * k, 112 * k), DARK, 0.35)
	plate.AnchorPoint = Vector2.new(0, 1)
	local edge = box(plate, "Edge", UDim2.new(), UDim2.new(0, 5 * k, 1, 0), CYAN, 0)
	local name = text(plate, "Name", Fonts.display(), 32 * k, PALE, UDim2.fromOffset(22 * k, 10 * k), Vector2.zero)
	local what = text(plate, "What", Fonts.body(), 21 * k, CYAN, UDim2.fromOffset(22 * k, 48 * k), Vector2.zero)
	local bars = {}
	for i, tint in { CYAN, GREEN } do
		local back = box(plate, "Bar" .. i, UDim2.fromOffset(22 * k, (64 + i * 15) * k), UDim2.fromOffset(386 * k, 9 * k), PALE, 0.85)
		bars[i] = box(back, "Fill", UDim2.new(), UDim2.fromScale(1, 1), tint, 0)
	end
	return function(t)
		plate.Visible = t ~= nil
		if not t then
			return
		end
		local humanoid = t.model:FindFirstChildOfClass("Humanoid")
		local who = t.who
		name.Text = if who then who.DisplayName else "STAND-IN"
		local class = if who then ShopRules.item((who:GetAttribute("Class") :: string?) or ClassRules.START).title else "TROOPER"
		local gun = Arsenal.GUNS[if who then (who:GetAttribute("Gun") :: string?) or "" else ""]
		what.Text = if who and who:GetAttribute("Downed") then "DOWN" else class .. (if gun then `   {gun.label}` else "")
		what.TextColor3 = if who and who:GetAttribute("Downed") then GOLD else CYAN
		local armor = if who then ((who:GetAttribute("SuitArmor") :: number?) or 0) / ArmorRules.most(who) else 0
		local health = if humanoid then humanoid.Health / math.max(1, humanoid.MaxHealth) else 0
		bars[1].Size, bars[2].Size = UDim2.fromScale(math.clamp(armor, 0, 1), 1), UDim2.fromScale(math.clamp(health, 0, 1), 1)
		bars[2].BackgroundColor3, edge.BackgroundColor3 = if health < 0.35 then RED else GREEN, if health < 0.35 then RED else CYAN
	end
end
local fillWall = card(live, 1)
local sign = box(live, "Sign", UDim2.fromOffset(44, 42), UDim2.fromOffset(124, 44), DARK, 0.35)
local lamp = box(sign, "Lamp", UDim2.new(0, 14, 0.5, -8), UDim2.fromOffset(16, 16), RED, 0)
local round = Instance.new("UICorner")
round.CornerRadius, round.Parent = UDim.new(1, 0), lamp
text(sign, "Word", Fonts.display(), 24, PALE, UDim2.new(0, 42, 0.5, 0), Vector2.new(0, 0.5)).Text = "LIVE"
local mission = text(live, "Mission", Fonts.display(), 32, GOLD, UDim2.new(1, -46, 0, 48), Vector2.new(1, 0))
local how = text(live, "How", Fonts.body(), 30, PALE, UDim2.new(1, -46, 1, -46), Vector2.new(1, 1))

local idle = box(gui, "Idle", UDim2.new(), UDim2.fromScale(1, 1), DARK, 1)
text(idle, "Title", Fonts.display(), 52, CYAN, UDim2.new(0.5, 0, 0, 34), Vector2.new(0.5, 0)).Text = "THE BEACHHEAD"
text(idle, "Line", Fonts.body(), 36, PALE, UDim2.new(0.5, 0, 0, 100), Vector2.new(0.5, 0)).Text = "Nobody is down there. You can watch your squad here."
-- over both: the grain of the light, and its corners
local lines = box(gui, "Grain", UDim2.new(), UDim2.fromScale(1, 1), CYAN, 0.93)
lines.ZIndex = 5
local grain = Instance.new("UIGradient")
grain.Rotation, grain.TileMode, grain.Scale, grain.Parent = 90, Enum.GradientTileMode.Repeat, 7 / (TALL * PIXELS), lines
grain.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1) })
local rim = HudIcons.new("rim", gui, CYAN, 0.1)
rim.ScaleType, rim.SliceCenter, rim.SliceScale, rim.Size, rim.ZIndex = Enum.ScaleType.Slice, Rect.new(72, 72, 88, 88), 1.2, UDim2.fromScale(1, 1), 6

-- The model of the beach, for when there is nobody: its lines in light, turning slowly.
local BIG = V(1.35, 2.3, 1.35)
local relief: { { part: BasePart, seat: CFrame } } = {}
for _, src in { kit:WaitForChild("Relief_Land"), kit:WaitForChild("Relief_Lines") } :: { BasePart } do
	local p, seat = src:Clone(), src.PivotOffset:Inverse()
	p.Size *= BIG
	p.PivotOffset, p.Material = CFrame.identity, if src.Name == "Relief_Lines" then Enum.Material.Neon else Enum.Material.ForceField
	p.Color, p.Transparency, p.Parent = CYAN, if src.Name == "Relief_Lines" then 0.35 else 0.4, room
	table.insert(relief, { part = p, seat = seat.Rotation + seat.Position * BIG })
end

-- ===== E: down there with your eyes
local rail = sheet("Watch", Vector3.one, home * CFrame.new(0, 6.6, 34))
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled, prompt.Parent = "Watch", "Live from the planet", 0, 11, false, false, rail

local hud = H.screen("SpectateHUD", 8, Enum.ScreenInsets.DeviceSafeInsets)
hud.Enabled = false
local float = Instance.new("Frame")
float.Size, float.BackgroundTransparency, float.Parent = UDim2.fromScale(1, 1), 1, hud
local fillOwn = card(float, 0.8)
local scale = Instance.new("UIScale")
local plate = float:FindFirstChild("Card") :: Frame
scale.Parent = plate
plate.BackgroundTransparency = 1
Holo.plate(plate)
local top = text(float, "Top", Fonts.display(), 20, GOLD, UDim2.new(0.5, 0, 0, 74), Vector2.new(0.5, 0))
local row = H.new("Frame", "Buttons", float, "Layout", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), AutomaticSize = Enum.AutomaticSize.XY })
H.list(row, true, 10)
local leave: () -> ()
local before = H.button(row, "Before", { text = "", icon = "chevron-large-left", tag = "GlassButton", height = 52, order = 1, key = Enum.KeyCode.A, gamepad = Enum.KeyCode.ButtonL1, onPress = function()
	turn(-1)
end })
H.button(row, "Leave", { text = "Back to the ship", icon = "x", tag = "QuietButton", height = 52, order = 2, key = Enum.KeyCode.E, gamepad = Enum.KeyCode.ButtonB, onPress = function()
	leave()
end })
local after = H.button(row, "Next", { text = "", icon = "chevron-large-right", tag = "GlassButton", height = 52, order = 3, key = Enum.KeyCode.D, gamepad = Enum.KeyCode.ButtonR1, onPress = function()
	turn(1)
end })
local black = Instance.new("ScreenGui")
black.Name, black.IgnoreGuiInset, black.ResetOnSpawn, black.DisplayOrder, black.Parent = "SpectateFade", true, false, 40, playerGui
local curtain = box(black, "Black", UDim2.new(), UDim2.fromScale(1, 1), Color3.new(), 1)
local OTHERS = { "OutpostHUD", "TurretHUD" }

local watching, entered = false, 0
local held: BasePart? = nil
local hudWas: { [ScreenGui]: boolean } = {}
local ownCam = ChaseCam()
local lastCam: CFrame? = nil
function leave()
	if not watching then
		return
	end
	watching = false
	entered = os.clock()
	curtain.BackgroundTransparency = 0
	player:SetAttribute("Watching", nil)
	hud.Enabled = false
	GuiService.TouchControlsEnabled = true
	for other, was in hudWas do
		other.Enabled = was
	end
	table.clear(hudWas)
	if held then
		held.Anchored, held = false, nil
	end
	ShipLight.visit(false)
	local camera = Workspace.CurrentCamera :: Camera
	camera.CameraType = Enum.CameraType.Custom
	if lastCam then
		camera.CFrame = lastCam
	end
end
local function enter()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if watching or not shown or player:GetAttribute("Aboard") ~= true or player:GetAttribute("Dropping") or player:GetAttribute("Menu") or not (root and root:IsA("BasePart")) then
		return
	end
	watching, entered, lastCam = true, os.clock(), (Workspace.CurrentCamera :: Camera).CFrame
	curtain.BackgroundTransparency = 0
	root.Anchored, held = true, root -- your body waits at the rail
	player:SetAttribute("Watching", true)
	for _, name in OTHERS do
		local other = playerGui:FindFirstChild(name)
		if other and other:IsA("ScreenGui") then
			hudWas[other] = other.Enabled
			other.Enabled = false
		end
	end
	hud.Enabled = true
	GuiService.TouchControlsEnabled = false
	ShipLight.visit(true)
	SoundRecipes.play("ShieldUp")
end
prompt.Triggered:Connect(enter)
for _, name in { "Aboard", "Dropping" } do
	player:GetAttributeChangedSignal(name):Connect(leave)
end
player.CharacterRemoving:Connect(leave)

RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Camera.Value + 3, function(dt)
	curtain.BackgroundTransparency = if os.clock() - entered < 0.15 then 0 else math.min(1, curtain.BackgroundTransparency + dt * 2.4)
	if not watching then
		return
	end
	local t = shown
	local camera = Workspace.CurrentCamera :: Camera
	local at = if t and t.model.Parent then ownCam(t.model, dt) else nil
	if #list == 0 then
		leave()
	elseif at and t then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame, camera.Focus = at, CFrame.new((t.model :: Model):GetPivot().Position)
	end
end)

-- ===== the screen itself
local wallCam = ChaseCam()
local wait, tick, spin = 0, 0, 0
local wasLive: boolean? = nil
RunService.PreRender:Connect(function(dt)
	if player:GetAttribute("Aboard") ~= true and not watching then
		if wasLive then
			copyOf.clear()
			wasLive = nil
			player:SetAttribute("LiveSpot", nil)
		end
		return
	end
	tick -= dt
	since += dt
	if tick <= 0 then
		tick = 0.25
		list = targets()
		local still = false
		for _, t in list do
			still = still or (shown ~= nil and t.model == shown.model)
		end
		if not still or (since > EACH and not watching and #list > 1) then
			turn(1)
		end
		prompt.Enabled = #list > 0 and not watching
		local seconds = (state:GetAttribute("RunTime") :: number?) or 0
		local words = string.format("THREAT %d    %d:%02d", (state:GetAttribute("Threat") :: number?) or 1, seconds // 60, seconds % 60)
		mission.Text, top.Text = words, words
		how.Text = if H.inputMode() == "Touch" then "Step up to the rail and tap to watch" elseif H.inputMode() == "Gamepad" then "Step up to the rail to watch" else "E  AT THE RAIL TO WATCH"
		before.Visible, after.Visible = #list > 1, #list > 1
		scale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize) * 1.1
		if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then -- the buttons take the bottom of a phone
			plate.AnchorPoint, plate.Position, top.Position = Vector2.zero, UDim2.fromOffset(24, 58), UDim2.new(0.5, 0, 0, 36)
			scale.Scale *= 0.75
		end
		fillWall(shown)
		fillOwn(shown)
	end
	player:SetAttribute("LiveSpot", if shown and not watching then shown.model:GetPivot().Position else nil)
	if watching then
		return -- nobody sees the wall
	end
	local on = shown ~= nil
	if on ~= wasLive then
		wasLive = on
		live.Visible, idle.Visible = on, not on
		for _, it in relief do
			it.part.Parent = if on then nil else room
		end
		if not on then
			copyOf.clear()
		end
	end
	local now = os.clock()
	lamp.BackgroundTransparency = if now % 1.2 < 0.7 then 0 else 0.7
	grain.Offset = Vector2.new(0, (now * 0.02) % 1)
	for i, beam in fan do
		beam.Width1 = WIDE / 7 * (1 + 0.12 * math.sin(now * 2.3 + i * 1.7))
	end
	glow.Brightness = 1.1 + 0.12 * math.noise(now * 3, 7)
	if not on then
		spin += dt * 0.25
		local at = FACE * CFrame.new(0, -1.1, -2.4) * CFrame.Angles(math.rad(-55), 0, 0) * CFrame.Angles(0, spin, 0) -- tipped up like a map on the wall: it stays close to it
		for _, it in relief do
			it.part.CFrame = at * it.seat
		end
		return
	end
	-- as often as it takes to look alive, and only for somebody who looks at it
	wait -= dt
	local camera = Workspace.CurrentCamera :: Camera
	local to = FACE.Position - camera.CFrame.Position
	if wait > 0 or to.Magnitude > NEAR or camera.CFrame.LookVector:Dot(to.Unit) < 0.2 then
		return
	end
	local step = 1 / (if low then 15 else 30)
	wait = step
	local t = shown :: Target
	local at = wallCam(t.model, step)
	if at then
		copyOf.step(at, t.model:GetPivot().Position, step)
	end
end)
