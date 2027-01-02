--!strict
-- Nearly down: your heart, faster the worse it is, and the edges beat with it.
-- Hit: a red arc around the crosshair points at whoever shot you, and the edges of the screen flash. They come from every side.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RunRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("RunRules"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local FIRST, BEAT = 0.1, 0.9375 -- seconds: the first beat in the heart's clip, and from one to the next (GetWaveformAsync)
local RED = Color3.fromRGB(255, 52, 36)
local STAYS = 1.3 -- seconds
local RADIUS = 0.17 -- of the screen's height

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder = "HurtScreen", false, Enum.ScreenInsets.None, 3
gui.Parent = player:WaitForChild("PlayerGui")

local edges: { Frame } = {}
for i = 0, 3 do
	local f, g = Instance.new("Frame"), Instance.new("UIGradient")
	local side = i % 2 == 0
	f.Size = if side then UDim2.fromScale(0.13, 1) else UDim2.fromScale(1, 0.16)
	f.AnchorPoint = Vector2.new(if i == 2 then 1 else 0, if i == 3 then 1 else 0)
	f.Position = UDim2.fromScale(f.AnchorPoint.X, f.AnchorPoint.Y)
	f.BackgroundColor3, f.BorderSizePixel, f.Visible, f.Parent = RED, 0, false, gui
	g.Rotation, g.Transparency, g.Parent = i * 90, NumberSequence.new(0, 1), f
	edges[i + 1] = f
end

type Mark = { ring: Frame, bits: { Frame }, from: Vector3, at: number }
local marks: { Mark } = {}
for i = 1, 4 do -- four shooters at once is plenty to read
	local ring, bits = Instance.new("Frame"), {}
	ring.Size, ring.SizeConstraint, ring.AnchorPoint, ring.Position = UDim2.fromScale(RADIUS * 2, RADIUS * 2), Enum.SizeConstraint.RelativeYY, Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency, ring.Visible, ring.Parent = 1, false, gui
	for k = -3, 3 do -- an arc out of short straight pieces
		local a, bit = math.rad(k * 7), Instance.new("Frame")
		bit.Size, bit.AnchorPoint = UDim2.fromScale(0.068, 0.045 - 0.008 * math.abs(k)), Vector2.one / 2
		bit.Position, bit.Rotation = UDim2.fromScale(0.5 + 0.5 * math.sin(a), 0.5 - 0.5 * math.cos(a)), math.deg(a)
		bit.BackgroundColor3, bit.BorderSizePixel, bit.Parent = RED, 0, ring
		table.insert(bits, bit)
	end
	marks[i] = { ring = ring, bits = bits, from = Vector3.zero, at = -math.huge }
end
local hurt = 0

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Hurt").OnClientEvent:Connect(function(from: Vector3)
	hurt = 1
	SoundRecipes.play("Struck")
	local camera = Workspace.CurrentCamera
	if camera then
		jolt(0.5, camera.CFrame.Position)
	end
	local pick = marks[1]
	for _, m in marks do
		if (m.from - from).Magnitude < 6 then -- the same one again
			pick = m
			break
		elseif m.at < pick.at then
			pick = m
		end
	end
	pick.from, pick.at = from, os.clock()
end)

local heart: SoundRecipes.Handle? = nil
-- How red the edges are from your own state, 0 to 1.
local function pulse(): number
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local fighting = player:GetAttribute("Aboard") == false and not (player:GetAttribute("Downed") or player:GetAttribute("Dropping") or player:GetAttribute("Riding"))
	local danger = if humanoid and fighting then RunRules.danger(humanoid.Health / humanoid.MaxHealth) else 0
	if danger <= 0 then
		SoundRecipes.fade(heart, 0.8)
		heart = nil
		return 0
	end
	if not heart then
		player:SetAttribute("Vitals", os.clock()) -- the radio warns you (OutpostUI)
	end
	local h = heart or SoundRecipes.play("LowHealth", nil, 1, 0.4)
	heart = h
	local p, since = h.players[1], 0.5
	if p then
		p.PlaybackSpeed = 1 + 0.35 * danger
		since = ((p.TimePosition - FIRST) % BEAT) / BEAT
	end
	return (0.35 + 0.35 * danger) * (0.35 + 0.65 * (1 - since) ^ 3)
end

RunService.RenderStepped:Connect(function(dt)
	hurt = math.max(0, hurt - dt * 2.5)
	local red = math.max(hurt, pulse())
	for _, f in edges do
		f.Visible, f.BackgroundTransparency = red > 0, 1 - 0.34 * red -- you still have to see who it was
	end
	local camera = Workspace.CurrentCamera
	for _, m in marks do
		local left = 1 - (os.clock() - m.at) / STAYS
		m.ring.Visible = left > 0 and camera ~= nil
		if left > 0 and camera then
			local to = camera.CFrame:PointToObjectSpace(m.from)
			m.ring.Rotation = math.deg(math.atan2(to.X, -to.Z))
			for i, bit in m.bits do
				bit.BackgroundTransparency = 1 - math.min(1, left * 2) * (0.95 - 0.13 * math.abs(i - 4))
			end
		end
	end
end)
