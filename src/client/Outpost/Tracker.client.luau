--!strict
-- The motion tracker on your visor: ahead is up. Red: troopers within RANGE, bigger for an elite. Cyan: your partner and your
-- turrets. White diamond: the portal. Partner and portal stay on the rim when they are further away.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Marker = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("Marker"))

local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local RANGE = 90 -- studs: they open fire at 60
local RADIUS = 58 -- pixels
local RED, CYAN, WHITE, DARK = Color3.fromRGB(255, 70, 52), Color3.fromRGB(70, 225, 255), Color3.fromRGB(239, 245, 249), Color3.fromRGB(8, 17, 29)

local float = player:WaitForChild("PlayerGui"):WaitForChild("OutpostHUD"):WaitForChild("Root"):WaitForChild("Float") :: Frame
local dial = Instance.new("Frame")
dial.Name, dial.Size, dial.BackgroundColor3, dial.BackgroundTransparency, dial.Visible = "Tracker", UDim2.fromOffset(RADIUS * 2, RADIUS * 2), DARK, 0.72, false
local function round(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(1, 0), parent
end
local function ringOf(parent: Instance, clear: number)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Transparency, s.Parent = CYAN, 1.5, clear, parent
end
round(dial)
ringOf(dial, 0.55)
local inner = Instance.new("Frame") -- 60 studs: inside this they shoot
inner.Size, inner.AnchorPoint, inner.Position, inner.BackgroundTransparency, inner.Parent = UDim2.fromScale(60 / RANGE, 60 / RANGE), Vector2.one / 2, UDim2.fromScale(0.5, 0.5), 1, dial
round(inner)
ringOf(inner, 0.82)
for _, side in { -1, 1 } do -- what you see: about 50 degrees each way
	local ray = Instance.new("Frame")
	ray.Size, ray.AnchorPoint, ray.BorderSizePixel = UDim2.fromOffset(1, RADIUS * 0.94), Vector2.one / 2, 0
	local a = math.rad(50) * side
	ray.Position, ray.Rotation = UDim2.fromOffset(RADIUS + math.sin(a) * RADIUS * 0.47, RADIUS - math.cos(a) * RADIUS * 0.47), math.deg(a)
	ray.BackgroundColor3, ray.BackgroundTransparency, ray.Parent = CYAN, 0.82, dial
end
local me = Instance.new("Frame")
me.Size, me.AnchorPoint, me.Position, me.BackgroundColor3, me.BorderSizePixel, me.Parent = UDim2.fromOffset(5, 5), Vector2.one / 2, UDim2.fromScale(0.5, 0.5), WHITE, 0, dial
round(me)
dial.Parent = float
local scale = Instance.new("UIScale")
scale.Parent = dial

-- bottom left; on touch the thumbstick is there, so it goes under the Turret button
local function fit()
	local s = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
	scale.Scale = s
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		dial.AnchorPoint, dial.Position = Vector2.zero, UDim2.fromOffset(16, 62 + 44 * s + 12)
	else
		dial.AnchorPoint, dial.Position = Vector2.new(0, 1), UDim2.new(0, 34, 1, -34)
	end
end
(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
fit()

local dots: { Frame } = {}
local used = 0
local function dot(at: Vector2, color: Color3, size: number, turned: boolean, clear: number)
	used += 1
	local d = dots[used]
	if not d then
		d = Instance.new("Frame")
		d.AnchorPoint, d.BorderSizePixel, d.Parent = Vector2.one / 2, 0, dial
		round(d)
		dots[used] = d
	end
	local corner = d:FindFirstChildOfClass("UICorner") :: UICorner
	corner.CornerRadius = UDim.new(if turned then 0 else 1, 0)
	d.Rotation = if turned then 45 else 0
	d.Position, d.Size, d.BackgroundColor3, d.BackgroundTransparency, d.Visible = UDim2.fromScale(0.5 + at.X / 2, 0.5 + at.Y / 2), UDim2.fromOffset(size, size), color, clear, true
end

RunService.RenderStepped:Connect(function()
	local camera, char = Workspace.CurrentCamera, player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	dial.Visible = player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Mortar") and camera ~= nil and root ~= nil
	if not dial.Visible or not (camera and root and root:IsA("BasePart")) then
		return
	end
	local look, here = camera.CFrame.LookVector, root.Position
	used = 0
	local robots = Workspace:FindFirstChild("ActiveRobots")
	for _, robot in if robots then robots:GetChildren() else {} do
		local body, humanoid = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChildOfClass("Humanoid")
		if body and body:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			local at, near = Marker.track(look, body.Position - here, RANGE)
			if near then
				dot(at, RED, if body.Size.Y > 2.2 then 10 else 7, false, 0.75 * at.Magnitude ^ 3) -- fades in at the rim
			end
		end
	end
	for _, turret in CollectionService:GetTagged("Turret") do
		if turret:IsA("Model") then
			local at, near = Marker.track(look, turret:GetPivot().Position - here, RANGE)
			if near then
				dot(at, CYAN, 6, true, 0.1)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local body = other ~= player and other:GetAttribute("Aboard") == false and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if body and body:IsA("BasePart") then
			dot((Marker.track(look, body.Position - here, RANGE)), CYAN, 8, false, 0)
		end
	end
	local portal = state:GetAttribute("PortalAt")
	if typeof(portal) == "Vector3" then
		dot((Marker.track(look, portal - here, RANGE)), WHITE, 7, true, 0)
	end
	for i = used + 1, #dots do
		dots[i].Visible = false
	end
end)
