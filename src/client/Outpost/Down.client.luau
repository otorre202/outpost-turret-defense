--!strict
-- Going down, as you see it: soldiers on their knees, your own view when it happens to you, and a marker that leads you to a
-- partner who needs help. The server decides all of it (DownService: Downed, DownLeft, Helped).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Rules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules")
local RunRules = require(Rules:WaitForChild("RunRules"))
local Marker = require(Rules:WaitForChild("Marker"))
local Crew = require(Rules:WaitForChild("Crew"))
local DropActor = require(Rules:WaitForChild("DropActor"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local AMBER, CYAN, BLOOD = Color3.fromRGB(255, 185, 72), Color3.fromRGB(70, 225, 255), Color3.fromRGB(150, 14, 10)
local DISPLAY = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local BODY = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.SemiBold)

-- ===== the screen =====
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder = "DownScreen", false, Enum.ScreenInsets.None, 4 -- under the HUD
gui.Parent = player:WaitForChild("PlayerGui")

local function label(font: Font, size: number, color: Color3, parent: Instance): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.FontFace, l.TextSize, l.TextColor3, l.TextStrokeTransparency = 1, font, size, color, 0.5
	l.AnchorPoint, l.Size, l.Parent = Vector2.new(0.5, 0), UDim2.fromOffset(400, size + 6), parent
	return l
end

local red: { Frame } = {}
for _, side in { { 0, 0, 0.3, 1, 0 }, { 0.7, 0, 0.3, 1, 180 }, { 0, 0, 1, 0.3, 90 }, { 0, 0.7, 1, 0.3, 270 } } do -- in from each edge
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BackgroundColor3, f.BorderSizePixel, f.Visible = UDim2.fromScale(side[1], side[2]), UDim2.fromScale(side[3], side[4]), BLOOD, 0, false
	local g = Instance.new("UIGradient")
	g.Rotation, g.Transparency, g.Parent = side[5], NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(1, 1) }), f
	f.Parent = gui
	table.insert(red, f)
end
local box = Instance.new("Frame")
box.BackgroundTransparency, box.AnchorPoint, box.Position, box.Size, box.Visible, box.Parent = 1, Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.56), UDim2.fromOffset(400, 120), false, gui
local scale = Instance.new("UIScale")
scale.Parent = box
local title, clock, line = label(DISPLAY, 26, Color3.fromRGB(239, 245, 249), box), label(DISPLAY, 44, AMBER, box), label(BODY, 17, Color3.fromRGB(200, 215, 226), box)
title.Text = "YOU'RE DOWN"
title.Position, clock.Position, line.Position = UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, 0, 0, 28), UDim2.new(0.5, 0, 0, 80)
local track, fill = Instance.new("Frame"), Instance.new("Frame")
track.AnchorPoint, track.Position, track.Size, track.BackgroundColor3, track.BackgroundTransparency, track.BorderSizePixel, track.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 108), UDim2.fromOffset(240, 5), Color3.fromRGB(60, 78, 94), 0.4, 0, box
fill.Size, fill.BackgroundColor3, fill.BorderSizePixel, fill.Parent = UDim2.fromScale(0, 1), CYAN, 0, track

local grade = Instance.new("ColorCorrectionEffect")
grade.Name, grade.Enabled = "DownGrade", false
grade.Parent = Workspace.CurrentCamera

local marker = label(DISPLAY, 18, AMBER, gui)
marker.AnchorPoint, marker.Visible = Vector2.new(0.5, 0.5), false

-- ===== who is down =====
type Body = { joints: { [string]: Motor6D }, root: BasePart, level: number, along: number }
local bodies: { [Player]: Body } = {}
local STANDING = DropActor.reach({})

local function bodyOf(who: Player): Body?
	local char = who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (char and root and root:IsA("BasePart")) then
		return nil
	end
	local joints = {}
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") and d.Parent and d.Parent.Parent == char then
			joints[d.Name] = d
		end
	end
	return { joints = joints, root = root, level = 0, along = 0 }
end

local bed: SoundRecipes.Handle? = nil
local progress: Tween? = nil
local function show()
	local down, helped = player:GetAttribute("Downed") == true, player:GetAttribute("Helped") == true
	box.Visible, track.Visible = down, helped
	clock.Text = tostring(player:GetAttribute("DownLeft") or "")
	clock.TextColor3 = if helped then CYAN else AMBER
	line.Text = if helped then "Hold on, they've got you" else "Your partner can get you up. You can still crawl."
end
player:GetAttributeChangedSignal("DownLeft"):Connect(show)
player:GetAttributeChangedSignal("Helped"):Connect(function()
	if progress then
		progress:Cancel()
	end
	fill.Size = UDim2.fromScale(0, 1)
	if player:GetAttribute("Helped") then
		local t = TweenService:Create(fill, TweenInfo.new(RunRules.REVIVE_HOLD, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		progress = t
		t:Play()
	end
	show()
end)

local function changed(who: Player)
	local down, own = who:GetAttribute("Downed") == true, who == player
	if down then
		local body = bodyOf(who)
		bodies[who] = body
		SoundRecipes.play("Knocked", if own or not body then nil else body.root)
		if own then
			bed = SoundRecipes.play("DownBed", nil, 1, 0.6)
			local at = body and body.root:WaitForChild("ReviveAt", 5)
			local prompt = at and at:WaitForChild("RevivePrompt", 5)
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = false -- yours is for your partner
			end
		end
	else
		if own then
			SoundRecipes.fade(bed, 0.8)
		end
		local body = bodies[who]
		local char = who.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if body and humanoid and humanoid.Health > 1 and who:GetAttribute("Aboard") == false then
			SoundRecipes.play("Revived", if own then nil else body.root)
		end
	end
	if own then
		show()
	end
end
local function watch(who: Player)
	who:GetAttributeChangedSignal("Downed"):Connect(function()
		changed(who)
	end)
	if who:GetAttribute("Downed") then
		task.spawn(changed, who)
	end
end
Players.PlayerAdded:Connect(watch)
for _, who in Players:GetPlayers() do
	watch(who)
end
Players.PlayerRemoving:Connect(function(who)
	bodies[who] = nil
end)

-- The body: after the animations, blended in and out. Joints don't replicate, so every client poses everyone.
RunService.PreSimulation:Connect(function(dt)
	for who, b in bodies do
		local down = who:GetAttribute("Downed") == true
		b.level = math.clamp(b.level + (if down then dt / 0.35 else -dt / 0.5), 0, 1)
		if b.level == 0 or not b.root.Parent or who:GetAttribute("Aboard") then
			if not down then
				bodies[who] = nil
			end
			continue
		end
		b.along += (b.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude * dt
		local pose, k = Crew.downed(os.clock(), b.along), b.level * b.level * (3 - 2 * b.level)
		for name, joint in b.joints do
			if name == "Root" then
				joint.Transform = joint.Transform:Lerp(CFrame.new(0, DropActor.reach(pose) - STANDING, 0), k)
			else
				local v = pose[name] or Vector3.zero
				joint.Transform = joint.Transform:Lerp(CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)), k)
			end
		end
	end
end)

-- Your own eyes, and the way to a partner. The camera script starts each frame from where the camera last looked: lean and
-- lower it, but never pitch or turn it, or that adds up frame after frame.
RunService:BindToRenderStep("DownView", Enum.RenderPriority.Camera.Value + 2, function()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local mine = bodies[player]
	local k = if mine and player:GetAttribute("Aboard") == false then mine.level else 0
	grade.Enabled = k > 0
	for _, f in red do
		f.Visible = k > 0
	end
	if k > 0 then
		local beat = math.max(0, math.sin(os.clock() * 5.2)) ^ 3
		grade.Parent, grade.Saturation, grade.Contrast, grade.Brightness = camera, -0.7 * k, 0.12 * k, -0.04 * k
		for _, f in red do
			f.BackgroundTransparency = 1 - k * (0.36 + 0.16 * beat)
		end
		camera.CFrame = (camera.CFrame - Vector3.new(0, 1.5 * k, 0)) * CFrame.Angles(0, 0, math.rad((6 + 1.2 * math.sin(os.clock() * 1.7)) * k))
		scale.Scale = Marker.scale(camera.ViewportSize)
	end
	marker.Visible = false
	if player:GetAttribute("Aboard") ~= false or player:GetAttribute("Dropping") then
		return
	end
	for who, b in bodies do
		if who ~= player and who:GetAttribute("Downed") and b.root.Parent then
			local away = (camera.CFrame.Position - b.root.Position).Magnitude
			if away > RunRules.REVIVE_RANGE + 2 then -- closer than that the prompt takes over
				local at = Marker.place(camera:WorldToViewportPoint(b.root.Position + Vector3.new(0, 4.5, 0)), camera.ViewportSize, Vector2.new(130, 80))
				marker.Position, marker.Visible = UDim2.fromOffset(at.X, at.Y), true
				marker.Text = string.format("%s IS DOWN  %d s  %d m", who.DisplayName:upper(), who:GetAttribute("DownLeft") :: number? or 0, math.floor(away * 0.28 + 0.5)) -- a stud is 0.28 m
			end
		end
	end
end)
