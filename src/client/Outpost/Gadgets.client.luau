--!strict
-- The class gadgets as you see them (server/Gadgets, ClassRules): the aid station and its circle, the sensor's sweep and the enemies it shows
-- through walls, sparks on a turret being mended, and the edge of your own visor while the stim works.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClassRules = require(Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local Cine = require(Shared.Rules:WaitForChild("Cine"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local V, smooth = Vector3.new, Cine.smooth
local CYAN, MINT, SPARK = Color3.fromRGB(70, 225, 255), Color3.fromRGB(120, 240, 180), Color3.fromRGB(255, 214, 140)
local SHOWN = 14 -- enemies it can show at once: the engine draws 31 outlines and the hits need some
local BOX = 0.62 -- the Armory's crate, smaller

local function base(spot: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Transparency, p.Size, p.CFrame = "Base", 1, Vector3.one, CFrame.new(spot)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = true, false, false, false, false, parent
	return p
end

type Show = (t: number, left: number, dt: number) -> () -- seconds since it began, and until it ends
local KINDS: { [string]: (model: Instance, floor: Part, info: any) -> Show } = {}

function KINDS.Aid(model, floor, info)
	local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("ArmoryKit")
	local yaw, parts = CFrame.Angles(0, math.rad(35), 0), {}
	for _, src in kit:GetChildren() do
		if src:IsA("BasePart") and (src.Name:find("^Arms_Crate_") or src.Name:find("^Arms_Lid_")) then
			local p = src:Clone()
			p.Size *= BOX
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Parent = true, false, false, false, model
			local back = src.PivotOffset:Inverse()
			table.insert(parts, { part = p, rel = (if src.Name:find("Lid") then CFrame.new(V(0, 1.25, -1.1) * BOX) else CFrame.identity) * (back.Rotation + back.Position * BOX) })
		end
	end
	local cross = {}
	for i, size in { V(0.24, 0.05, 0.86), V(0.86, 0.05, 0.24) } do
		local p = base(Vector3.zero, model)
		p.Size, p.Transparency, p.Material, p.Color = size, 0, Enum.Material.Neon, MINT
		cross[i] = p
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Shadows, lamp.Parent = MINT, 16, false, cross[1]
	local ring, pulse = Ring.new(floor, 0.35, MINT), Ring.new(floor, 0.35, MINT)
	ring.move(info.reach)
	SoundRecipes.play("BoxDown", floor)
	SoundRecipes.play("ShieldUp", floor)
	return function(t, left)
		local up, out = smooth(0, 0.35, t), math.min(1, left / 0.6)
		local at = floor.CFrame * CFrame.new(0, 1.4 * (1 - up) ^ 2, 0) * yaw
		for _, p in parts do
			p.part.CFrame = at * p.rel
		end
		for _, p in cross do
			p.CFrame = at * CFrame.new(0, 1.62 * BOX + 0.02, 0)
		end
		lamp.Brightness = (1.4 + 0.5 * math.sin(t * 4)) * out
		ring.fade(0.6 * up * out)
		local u = t % 1.6 / 1.6
		pulse.move(math.max(0.5, info.reach * u))
		pulse.fade(0.5 * (1 - u) * out)
	end
end

function KINDS.Sensor(_, floor, info)
	local sweep, marks = Ring.new(floor, 2.2, CYAN), {} :: { [Instance]: Highlight }
	local look = 0
	SoundRecipes.play("SamLock", floor)
	SoundRecipes.play("ShieldUp", floor)
	floor.Destroying:Once(function()
		for _, h in marks do
			h:Destroy()
		end
	end)
	return function(t, left, dt)
		local u = math.min(1, t / 1.1)
		sweep.move(math.max(1, info.reach * u))
		sweep.fade(0.8 * (1 - u))
		look -= dt
		if look <= 0 then
			look = 0.25
			local near, char = {}, player.Character
			local here = if char then char:GetPivot().Position else floor.Position
			local robots = Workspace:FindFirstChild("ActiveRobots")
			for _, robot in if robots then robots:GetChildren() else {} do
				local humanoid = robot:FindFirstChildOfClass("Humanoid")
				local at = (robot :: Model):GetPivot().Position
				if humanoid and humanoid.Health > 0 and (at - floor.Position).Magnitude <= info.reach * u then
					table.insert(near, { robot = robot, away = (at - here).Magnitude })
				end
			end
			table.sort(near, function(a, b)
				return a.away < b.away
			end)
			local keep = {}
			for i = 1, math.min(SHOWN, #near) do
				local robot = near[i].robot
				keep[robot] = true
				if not marks[robot] then
					local h = Instance.new("Highlight")
					h.Name, h.FillColor, h.OutlineColor, h.FillTransparency = "Sensed", Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 130, 105), 0.72
					h.DepthMode, h.Adornee, h.Parent = Enum.HighlightDepthMode.AlwaysOnTop, robot, floor
					marks[robot] = h
				end
			end
			for robot, h in marks do
				if not keep[robot] then
					h:Destroy()
					marks[robot] = nil
				end
			end
		end
		for _, h in marks do
			h.OutlineTransparency = 0.15 + 0.6 * (1 - math.min(1, left / 1.5))
		end
	end
end

function KINDS.Repair(_, floor)
	local at = Instance.new("Attachment")
	at.Position, at.Parent = V(0, 3, 0), floor
	local spark = Instance.new("ParticleEmitter")
	spark.Texture, spark.Rate, spark.Lifetime, spark.Speed, spark.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", 60, NumberRange.new(0.25, 0.6), NumberRange.new(8, 16), Vector2.new(180, 180)
	spark.Size, spark.Color, spark.LightEmission, spark.LightInfluence, spark.Acceleration, spark.Parent = NumberSequence.new(0.35, 0), ColorSequence.new(SPARK, CYAN), 1, 0, V(0, -26, 0), at
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Shadows, lamp.Parent = CYAN, 14, false, at
	local ring = Ring.new(floor, 0.5, CYAN)
	SoundRecipes.play("Weld", floor)
	SoundRecipes.play("Weld", floor, 1.2)
	SoundRecipes.play("Revived", floor)
	return function(t, left)
		spark.Enabled = left > 0.6
		lamp.Brightness = if left > 0.3 then 2 + 2 * math.noise(t * 14, 3) else 0
		ring.move(4.2 + 0.6 * math.sin(t * 6))
		ring.fade(0.7 * math.min(1, left))
	end
end

-- ===== yours: the stim on the edge of your visor
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder = "StimEdge", false, Enum.ScreenInsets.None, 2
gui.Parent = player:WaitForChild("PlayerGui")
local edges: { Frame } = {}
for i = 0, 1 do
	local f, g = Instance.new("Frame"), Instance.new("UIGradient")
	f.Size, f.AnchorPoint, f.Position = UDim2.fromScale(0.13, 1), Vector2.new(i, 0), UDim2.fromScale(i, 0)
	f.BackgroundColor3, f.BorderSizePixel, f.Visible, f.Parent = MINT, 0, false, gui
	g.Rotation, g.Transparency, g.Parent = i * 180, NumberSequence.new(0, 1), f
	edges[i + 1] = f
end
function KINDS.Stim(model, floor)
	local own = model:GetAttribute("Owner") == player.UserId
	SoundRecipes.play("Revived", if own then nil else floor)
	return function(t, left)
		for _, f in edges do
			f.Visible = own and left > 0.05
			f.BackgroundTransparency = 1 - (0.2 + 0.07 * math.sin(t * 7)) * math.min(1, left)
		end
	end
end

local state = ReplicatedStorage:WaitForChild("GameState")
local folder = Workspace:WaitForChild("Gadgets")
local function add(model: Instance)
	local kind, spot = model:GetAttribute("Kind"), model:GetAttribute("Spot")
	local info = ClassRules.GADGETS[(kind :: string?) or ""]
	if typeof(spot) ~= "Vector3" or not info then
		return
	end
	local floor = base(spot, model)
	local show, t = KINDS[kind :: string](model, floor, info), 0
	local step = RunService.PreRender:Connect(function(dt)
		if not state:GetAttribute("Paused") then
			t += dt
			show(t, math.max(0, info.lasts - t), dt)
		end
	end)
	model.Destroying:Once(function()
		step:Disconnect()
		if kind ~= "Repair" then
			SoundRecipes.play("GadgetEnds", if model:GetAttribute("Owner") == player.UserId and kind == "Stim" then nil else spot)
		end
		show(info.lasts, 0, 0)
	end)
end
folder.ChildAdded:Connect(add)
for _, model in folder:GetChildren() do
	task.spawn(add, model)
end
