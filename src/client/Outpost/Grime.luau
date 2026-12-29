--!strict
-- The dirty side of a fight: clods and stones a blast throws up, black oil that comes out of a machine you hit, the puddle it leaves, and
-- mud on your own glass when something goes off close by. The enemy are machines, so what they bleed is oil: no blood in this game.
-- Everything is each client's own, counted and thrown away; a phone gets half.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Debris = require(script.Parent:WaitForChild("Debris"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local curve = Sheets.curve

local V, C = Vector3.new, Color3.fromRGB
local OIL = C(15, 14, 12)
local PUDDLES, LASTS = 26, 30 -- lying about at once, and seconds each
local BLIND = 34 -- studs: a blast further off throws nothing on your glass
local player = Players.LocalPlayer

local Grime = {}

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }

local function share(): number
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1
end
local function some(n: number): number
	return math.max(1, math.floor(n * share()))
end

-- The colour of the ground here, as it looks when it flies.
function Grime.earth(material: Enum.Material): Color3
	local ok, color = pcall(Workspace.Terrain.GetMaterialColor, Workspace.Terrain, material)
	return if ok then color else C(92, 72, 54)
end

local function spot(at: CFrame): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "Grime", Vector3.one * 0.2, at, 1, true, false, false, false, false
	p.Parent = Workspace
	return p
end
local function facing(at: Vector3, up: Vector3): CFrame
	return CFrame.lookAlong(at, up:Cross(if math.abs(up.X) > 0.9 then Vector3.zAxis else Vector3.xAxis), up)
end

-- Drops of something wet, or clumps of something dry: they fly, stretch and fall. The caller emits.
function Grime.drops(parent: Instance, color: Color3, size: number, speed: number, wide: number): ParticleEmitter
	return Sheets.emitter(parent, "rbxasset://textures/particles/smoke_main.dds", {
		Lifetime = NumberRange.new(0.35, 0.95), Speed = NumberRange.new(speed * 0.35, speed), SpreadAngle = Vector2.new(wide, wide), Acceleration = V(0, -62, 0), Drag = 0.6, Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = curve({ 0, size, 0.7, size * 0.8, 1, size * 0.35 }), Squash = NumberSequence.new(1.1), Color = ColorSequence.new(color), LightInfluence = 1, LightEmission = 0, Transparency = curve({ 0, 0, 0.8, 0.05, 1, 1 }),
	})
end

local puddles: { BasePart } = {}
-- A stain on the ground under `at`. wide: studs across.
function Grime.puddle(at: Vector3, wide: number, color: Color3?)
	local hit = Workspace:Raycast(at + V(0, 1, 0), V(0, -14, 0), ground)
	if not hit then
		return
	end
	local p = spot(facing(hit.Position + hit.Normal * 0.08, hit.Normal))
	Sheets.emitter(p, Sheets.SPLAT, {
		Lifetime = NumberRange.new(LASTS), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Rotation = NumberRange.new(0, 360), Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Size = curve({ 0, wide * 0.55, 0.015, wide, 1, wide * 1.08 }), Color = ColorSequence.new(color or OIL), LightInfluence = 1, ZOffset = 0.5, Transparency = curve({ 0, 0.08, 0.85, 0.15, 1, 1 }),
	}):Emit(1)
	table.insert(puddles, p)
	if #puddles > PUDDLES * share() then
		table.remove(puddles, 1):Destroy()
	end
	task.delay(LASTS, function()
		local i = table.find(puddles, p)
		if i then
			table.remove(puddles, i)
			p:Destroy()
		end
	end)
end

-- A machine comes apart: it sprays, it keeps leaking where it lies, bits of it fly, and it leaves stains all round. big: 1 for a trooper.
function Grime.burst(part: BasePart, big: number)
	local spray, leak = Grime.drops(part, OIL, 0.42 * big, 30 * big ^ 0.5, 80), Grime.drops(part, OIL, 0.24 * big, 9, 35)
	spray:Emit(some(24))
	leak.Rate = 26 * share()
	task.delay(1.6, function()
		leak.Rate = 0
	end)
	local at = part.Position
	Grime.puddle(at, 5.5 * big)
	for _ = 1, some(3) do
		local a, far = math.random() * 2 * math.pi, big * (2.5 + 4 * math.random())
		task.delay(0.2 + 0.3 * math.random(), Grime.puddle, at + V(math.cos(a) * far, 1, math.sin(a) * far), big * (1.3 + 1.7 * math.random()))
	end
	for _ = 1, some(5) do
		local bit = Instance.new("WedgePart")
		bit.Size, bit.Material, bit.Color = V(0.08 + 0.17 * math.random(), 0.04 + 0.07 * math.random(), 0.16 + 0.31 * math.random()) * big, Enum.Material.CorrodedMetal, C(50, 46, 42)
		bit.Anchored, bit.CanCollide, bit.CanQuery, bit.CanTouch, bit.CastShadow = true, false, false, false, false
		bit.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		Debris.throw({ bit }, V(math.random() - 0.5, 0.45 + 0.5 * math.random(), math.random() - 0.5) * 38, V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 34, 7 + 4 * math.random())
	end
end

-- Reuse the arena silhouettes. Cache only mesh templates, never parent or move an artist's stone.
local rocks: { MeshPart } = {}
local scanAfter = 0
local function rock(): BasePart
	if #rocks < 3 and os.clock() >= scanAfter then
		scanAfter = os.clock() + 5
		local arena = Workspace:FindFirstChild("OutpostArena")
		local dressing = arena and arena:FindFirstChild("Dressing")
		if dressing then
			local seen: { [string]: boolean } = {}
			for _, p in rocks do seen[p.MeshId] = true end
			for _, p in dressing:GetChildren() do
				if p.Name == "Stone" and p:IsA("MeshPart") and p.Archivable and not seen[p.MeshId] and #p:GetChildren() == 0 then
					seen[p.MeshId] = true
					table.insert(rocks, p:Clone())
					if #rocks == 3 then break end
				end
			end
		end
	end
	if #rocks > 0 then return rocks[math.random(#rocks)]:Clone() end
	local pebble = Instance.new("Part")
	pebble.Shape = Enum.PartType.Ball
	return pebble
end

-- What a blast throws out of the ground: a fountain of earth, and stones that land. at: on the ground.
function Grime.crater(at: Vector3, normal: Vector3, radius: number, material: Enum.Material)
	local color = Grime.earth(material)
	local p = spot(facing(at + normal * 0.3, normal))
	Grime.drops(p, color:Lerp(OIL, 0.35), 0.35 + radius * 0.035, 22 + radius * 3.4, 42):Emit(some(16 + radius * 1.6))
	Grime.drops(p, color, 0.22, 18 + radius * 2.2, 70):Emit(some(12 + radius))
	task.delay(1.2, p.Destroy, p)
	for _ = 1, some(math.clamp(radius * 0.45, 2, 7)) do
		local stone = rock()
		local size = math.min(0.64, 0.13 + math.random() ^ 2 * (0.2 + radius * 0.026))
		stone.Name = "BlastStone"
		stone.Size = V(size, size * (0.42 + math.random() * 0.42), size * (0.7 + math.random() * 0.53))
		stone.Material, stone.Color = Enum.Material.Slate, color:Lerp(Color3.new(), 0.12 + math.random() * 0.3)
		stone.Anchored, stone.CanCollide, stone.CanQuery, stone.CanTouch, stone.CastShadow = true, false, false, false, false
		local angle = math.random() * math.pi * 2
		local tangent = facing(at, normal)
		local outward = tangent.RightVector * math.cos(angle) + tangent.LookVector * math.sin(angle)
		stone.CFrame = CFrame.new(at + normal * 0.38 + outward * (math.random() * radius * 0.27)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		local speed = math.min(43, 17 + radius * 1.55) * (1.15 - size * 0.68)
		local velocity = (normal * (0.38 + math.random() * 0.57) + outward * (0.29 + math.random() * 0.56)) * speed
		Debris.throw({ stone }, velocity, V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (35 - 25 * size), 2.1 + math.random() * 1.7)
	end
	Grime.glass(at, radius, color)
end

-- ===== your own glass =====
type Speck = { image: ImageLabel, at: Vector2, slides: number, born: number, clear: number }
local specks: { Speck } = {}
local screen: ScreenGui? = nil
local MOST, STAYS = 9, 5.5

-- Mud on the visor, never in the middle: that is where you aim. Goes with the same switch as its scratches (LookMarks).
function Grime.glass(from: Vector3, radius: number, color: Color3)
	local camera = Workspace.CurrentCamera
	if not camera or player:GetAttribute("LookMarks") == false or player:GetAttribute("Aboard") ~= false or player:GetAttribute("Dropping") or player:GetAttribute("Mortar") or player:GetAttribute("Shoulder") then
		return
	end
	local near = 1 - (camera.CFrame.Position - from).Magnitude / (BLIND * math.clamp(radius / 12, 0.5, 1.4))
	if near <= 0 or camera.CFrame.LookVector:Dot((from - camera.CFrame.Position).Unit) < -0.3 then -- it hit the back of your head
		return
	end
	local gui = screen
	if not gui then
		gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder, gui.Parent = "VisorMud", false, Enum.ScreenInsets.None, -4, player:WaitForChild("PlayerGui")
		screen = gui
	end
	for _ = 1, math.ceil(5 * near * share()) do
		if #specks >= MOST then
			table.remove(specks, 1).image:Destroy()
		end
		local a, out = math.random() * 2 * math.pi, 0.31 + 0.2 * math.random()
		local size = 0.13 + 0.3 * math.random() * near
		local image = Instance.new("ImageLabel")
		image.Image, image.ImageRectSize, image.ImageRectOffset = Sheets.SPLAT, Vector2.new(512, 512), Vector2.new(math.random(0, 1), math.random(0, 1)) * 512
		image.BackgroundTransparency, image.ImageColor3, image.AnchorPoint, image.SizeConstraint = 1, color:Lerp(OIL, 0.55), Vector2.one / 2, Enum.SizeConstraint.RelativeYY
		image.Size, image.Rotation, image.Parent = UDim2.fromScale(size, size), math.random(0, 359), gui
		local at = Vector2.new(0.5 + out * math.cos(a), 0.5 + out * math.sin(a))
		image.Position = UDim2.fromScale(at.X, at.Y)
		table.insert(specks, { image = image, at = at, slides = 0.012 * math.random(), born = os.clock(), clear = 0.08 + 0.2 * math.random() })
	end
end
RunService.PreRender:Connect(function()
	for i = #specks, 1, -1 do
		local s = specks[i]
		local u = (os.clock() - s.born) / STAYS
		if u >= 1 or player:GetAttribute("Aboard") ~= false then
			s.image:Destroy()
			table.remove(specks, i)
		else
			s.image.ImageTransparency = s.clear + (1 - s.clear) * u ^ 3
			s.image.Position = UDim2.fromScale(s.at.X, s.at.Y + s.slides * u * STAYS)
		end
	end
end)

-- ===== what hangs in the air down there =====
-- Ash that drifts past your eyes and dust that runs along the ground, wherever you are.
task.spawn(function()
	local air = spot(CFrame.identity)
	air.Name, air.Size = "Ash", V(70, 22, 70)
	local box = { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, WindAffectsDrag = true, Drag = 0.5 }
	local ash, gust = table.clone(box) :: any, table.clone(box) :: any
	ash.Lifetime, ash.Speed, ash.SpreadAngle, ash.Acceleration, ash.RotSpeed = NumberRange.new(4, 7), NumberRange.new(0.5, 2), Vector2.new(180, 180), V(1.2, -0.5, 0.6), NumberRange.new(-90, 90)
	ash.Size, ash.Color, ash.LightInfluence, ash.Transparency = NumberSequence.new(0.09), ColorSequence.new(C(196, 184, 164), C(66, 60, 52)), 1, curve({ 0, 1, 0.2, 0.25, 0.8, 0.25, 1, 1 })
	local flakes = Sheets.emitter(air, "rbxasset://textures/particles/smoke_main.dds", ash)
	local low = spot(CFrame.identity)
	low.Name, low.Size = "Gust", V(110, 1, 110)
	gust.Lifetime, gust.Speed, gust.SpreadAngle, gust.Acceleration, gust.Rotation, gust.RotSpeed = NumberRange.new(3, 5), NumberRange.new(1, 3), Vector2.new(80, 80), V(3.2, 0.1, 1.8), NumberRange.new(0, 360), NumberRange.new(-14, 14)
	gust.Size, gust.Color, gust.LightInfluence, gust.Transparency = curve({ 0, 3, 1, 11 }), ColorSequence.new(C(166, 142, 110)), 1, curve({ 0, 1, 0.3, 0.9, 0.6, 0.92, 1, 1 })
	local dust = Sheets.emitter(low, "rbxasset://textures/particles/smoke_main.dds", gust)
	while true do
		task.wait(0.2)
		local camera = Workspace.CurrentCamera
		local down = camera ~= nil and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping")
		flakes.Rate, dust.Rate = if down then 26 * share() else 0, if down then 7 * share() else 0
		if down and camera then
			local eye = camera.CFrame.Position
			air.Position = eye + camera.CFrame.LookVector * 18
			local hit = Workspace:Raycast(eye, V(0, -40, 0), ground)
			low.Position = if hit then hit.Position else eye - V(0, 5, 0)
		end
	end
end)

return Grime
