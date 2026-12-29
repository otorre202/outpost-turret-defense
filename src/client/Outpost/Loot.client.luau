--!strict
-- Loot (LootRules): glowing pieces jump out of the big ones, lie there a moment and fly to you, each a note higher than the last. The
-- server has already paid; this is only how it looks. And the golden trooper, who glitters so you can't miss it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("LootRules"))
local ChainRules = require(Shared.Rules:WaitForChild("ChainRules"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local GOLD, CYAN = Color3.fromRGB(255, 200, 80), Color3.fromRGB(70, 225, 255)
local MOST = 80 -- pieces at once
local NOTE = 0.045 -- seconds between two notes

type Bit = { part: BasePart, from: Vector3, rest: Vector3, t: number, spin: number }
local bits: { Bit } = {}
local notes, last = 0, 0

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Loot").OnClientEvent:Connect(function(at: any, pieces: any, _, xenite: any)
	if typeof(at) ~= "Vector3" or type(pieces) ~= "number" or type(xenite) ~= "number" then
		return
	end
	for i = 1, math.min(pieces + xenite, MOST - #bits) do
		local gem = i > pieces
		local part = Instance.new("Part")
		part.Name, part.Material, part.Color, part.Size = "Loot", Enum.Material.Neon, if gem then CYAN else GOLD, if gem then Vector3.new(0.9, 1.5, 0.9) else Vector3.new(0.65, 0.65, 0.2)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Position = true, false, false, false, false, at
		local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Position, b.Position, a.Parent, b.Parent = Vector3.new(0, 0.22, 0), Vector3.new(0, -0.22, 0), part, part
		trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera, trail.LightEmission, trail.LightInfluence = a, b, 0.18, true, 1, 0
		trail.Color, trail.Transparency, trail.Parent = ColorSequence.new(part.Color), NumberSequence.new(0.35, 1), part
		part.Parent = Workspace
		local way, far = math.random() * math.pi * 2, 3 + 7 * math.random()
		local out = at + Vector3.new(math.cos(way) * far, 0, math.sin(way) * far)
		local hit = Workspace:Raycast(out + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), ground)
		table.insert(bits, { part = part, from = at, rest = (if hit then hit.Position else out) + Vector3.new(0, 0.8, 0), t = -0.02 * i, spin = math.random() * 6 })
	end
end)

RunService.PreRender:Connect(function(dt)
	if not bits[1] then
		return
	end
	local camera = Workspace.CurrentCamera :: Camera
	local you = camera.CFrame * Vector3.new(0.6, -1.6, -1.5) -- into your belt
	for i = #bits, 1, -1 do
		local bit = bits[i]
		bit.t += dt
		local place, got = Rules.path(bit.from, bit.rest, you, math.max(0, bit.t))
		bit.part.CFrame = CFrame.new(place) * CFrame.Angles(0, os.clock() * 6 + bit.spin, 0.3)
		if got then
			bit.part:Destroy()
			table.remove(bits, i)
			local now = os.clock()
			if now - last > 0.6 then
				notes = 0
			end
			if now - last > NOTE then
				last = now
				notes += 1
				UiSound.play("Coin", ChainRules.pitch(notes))
			end
		end
	end
end)

-- ===== the golden trooper
local function gild(robot: Instance)
	if not robot:IsA("Model") then
		return
	end
	local done = false
	local function look()
		local root = robot.PrimaryPart or robot:WaitForChild("HumanoidRootPart", 5)
		if done or not robot:GetAttribute("Gold") or not root or not root:IsA("BasePart") then
			return
		end
		done = true
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Parent = GOLD, 18, 3, root
		Sheets.emitter(root, Sheets.SPARK, {
			Rate = 22, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(1, 5), SpreadAngle = Vector2.new(180, 180), Size = Sheets.curve({ 0, 0, 0.2, 0.7, 1, 0 }), Color = ColorSequence.new(GOLD), LightEmission = 1, LightInfluence = 0, Brightness = 3,
		})
		local glow = Instance.new("Highlight")
		glow.FillColor, glow.FillTransparency, glow.OutlineColor, glow.DepthMode, glow.Parent = GOLD, 0.65, GOLD, Enum.HighlightDepthMode.Occluded, robot
	end
	robot:GetAttributeChangedSignal("Gold"):Connect(look)
	look()
end
local robots = Workspace:WaitForChild("ActiveRobots")
robots.ChildAdded:Connect(gild)
for _, robot in robots:GetChildren() do
	task.spawn(gild, robot)
end
