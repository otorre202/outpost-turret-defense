--!strict
-- Shapes the beachhead's land and puts its cover up, from MapLayout. Run in Studio Edit, then save the place:
--   require(game.ServerStorage.Tests.Tools.MapBuild:Clone()).build()
-- The cover is what the first landing left: its own pods, hull panels, crates and beams. It is made of the Long Watch's meshes and
-- the drop capsule, so it costs no new assets. What you bump into and shoot at is a plain unseen box around each.
-- The dead are the two armies' own models, laid down; the wrecks are ReplicatedStorage.Assets.HoverTank and
-- .CarrierWreck (TurretBuild): what isn't there yet is left out.
-- It owns all the terrain and Workspace.OutpostArena.Cover, .Edge, .PortalSpots, .LandingFields, .Fallen, .Carrier and .Dressing; it moves the first node of each attack route.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Layout = require(script.Parent and script.Parent:FindFirstChild("MapLayout") or game:GetService("ServerStorage").Tests.Tools.MapLayout) :: any

local Shots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shots"))
local Build = {}

local M = Enum.Material
local CELL, LOW, HIGH = 4, -28, 172
local FAR = 1024 -- the edge of the world
local LIFT = 2 -- solid ground is drawn, and stood on, this much above what is written; water isn't
local TINT = {
	-- a used-up war world: ash road, rust earth, basalt, dead olive grass; the one odd colour is acid green (crystals). Ours is cyan, theirs is red,
	-- points are gold: none of that here. No purple (owner, 2026-12-26)
	Sand = Color3.fromRGB(142, 133, 118), Ground = Color3.fromRGB(92, 70, 52), Mud = Color3.fromRGB(48, 41, 34), Basalt = Color3.fromRGB(46, 44, 43), Rock = Color3.fromRGB(94, 82, 69),
	Sandstone = Color3.fromRGB(146, 108, 74), Limestone = Color3.fromRGB(124, 112, 95), Grass = Color3.fromRGB(70, 63, 46),
}

local function materialAt(x: number, y: number, z: number, h: number, inland: number): Enum.Material
	local slope = math.max(math.abs(Layout.height(x + 2, z) - Layout.height(x - 2, z)), math.abs(Layout.height(x, z + 2) - Layout.height(x, z - 2))) / 4
	local spot = math.noise(x / 19, 21, z / 19)
	if h < 8.5 and Layout.shortcut(x, z) then
		return M.Limestone -- paths go by what the ground is made of; a PathfindingModifier does nothing on terrain
	end
	local _, hole = Layout.crater(x, z)
	if hole > 0.05 and h < 9 then
		return if hole > 0.45 + 0.5 * math.noise(x / 6, 31, z / 6) then M.Basalt else M.Mud -- burnt black inside, thrown earth round it
	end
	if slope > 0.55 or h > 8 then
		if slope < 0.4 and h > 12 then
			return if spot > 0 then M.Grass else M.Ground -- ledges hold earth
		end
		local band = math.noise(y / 11 + 0.5 * math.noise(x / 60, 3, z / 60), 7.7, x / 160) -- layers, pale and dark
		return if band > 0.14 then M.Basalt elseif band < -0.2 then M.Sandstone else M.Rock
	elseif inland < 15 + 8 * spot then
		return M.Sand
	end
	local way = Layout.fromWay(x, z) + 7 * math.noise(x / 8, 41, z / 8)
	if way < -4 then
		return M.Sandstone -- worn by tanks and ships: a pale track you can follow
	end
	local home = math.sqrt((x - Layout.HOME.X) ^ 2 + (z - Layout.HOME.Z) ^ 2)
	if way > 3 and home > 34 and inland > 22 and slope < 0.4 and math.noise(x / 37, 51, z / 37) + 0.5 * math.noise(x / 11, 52, z / 11) > 0.04 then
		return M.Grass
	end
	return if spot > 0.22 then M.Mud else M.Ground
end

local function land()
	local terrain, S = Workspace.Terrain, Layout.STAGE
	for name, color in TINT do
		terrain:SetMaterialColor((M :: any)[name], color)
	end
	local function slab(x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, material: Enum.Material)
		terrain:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3.new(x1 - x0, y1 - y0, z1 - z0), material)
	end
	terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = Color3.fromRGB(40, 52, 36), 0.25, 0.8
	terrain:Clear()
	local function sea(x0: number, x1: number, z0: number, z1: number)
		slab(x0, x1, z0, z1, LOW, Layout.SEA_BED, M.Sand)
		slab(x0, x1, z0, z1, Layout.SEA_BED, 0, M.Water)
		task.wait()
	end
	sea(-FAR, S.x0, -FAR, FAR)
	sea(S.x0, FAR, S.z1, FAR)
	local west, south = Layout.COAST.west, Layout.COAST.south
	sea(S.x0, west, -FAR, S.z0)
	slab(west, FAR, -FAR, S.z0, LOW, 2 - LIFT, M.Ground)
	slab(S.x1, FAR, S.z0, south, LOW, 2 - LIFT, M.Ground)
	sea(S.x1, FAR, south, S.z1)
	-- the shaped part, in strips
	local function shape(B: typeof(S), height: (number, number) -> number, inlandAt: (number, number) -> number)
		local nx, ny = (B.x1 - B.x0) / CELL, (HIGH - LOW) / CELL
		for z0 = B.z0, B.z1 - 40, 40 do
			local solid, amount, water = {}, {}, {}
			for ix = 1, nx do
				solid[ix], amount[ix], water[ix] = {}, {}, {}
				for iy = 1, ny do
					solid[ix][iy], amount[ix][iy], water[ix][iy] = {}, {}, {}
				end
				for iz = 1, 10 do
					local x, z = B.x0 + (ix - 0.5) * CELL, z0 + (iz - 0.5) * CELL
					local h, inland = height(x, z), inlandAt(x, z)
					for iy = 1, ny do
						local y = LOW + (iy - 1) * CELL
						local full = math.clamp((h - LIFT - y) / CELL, 0, 1)
						solid[ix][iy][iz] = if full > 0 then materialAt(x, y, z, h, inland) else M.Air
						amount[ix][iy][iz] = full
						water[ix][iy][iz] = if inland < 12 then math.clamp((0 - y) / CELL, 0, 1) * (1 - full) else 0
					end
				end
			end
			terrain:WriteVoxelChannels(Region3.new(Vector3.new(B.x0, LOW, z0), Vector3.new(B.x1, HIGH, z0 + 40)), CELL, { SolidMaterial = solid, SolidOccupancy = amount, LiquidOccupancy = water })
			task.wait()
		end
	end
	shape(S, Layout.height, Layout.inland)
	-- the arch over the pass
	local arch, rng = Layout.ARCH, Random.new(5)
	for i = 0, 40 do
		local u = i / 20 - 1
		local at = arch.mid + Vector3.new(3 * math.sin(u * 4), 2 + (arch.top - 2) * (1 - math.abs(u) ^ 2.6), u * arch.half + rng:NextNumber(-1, 1))
		terrain:FillBall(at, arch.thick * (1 + 0.35 * math.abs(u)) + rng:NextNumber(-1, 1), if at.Y > 19 then M.Sandstone elseif at.Y > 10 then M.Rock else M.Basalt)
	end
	shape(Layout.SHOAL, Layout.shoal, function() -- a beach all over
		return 4
	end)
end

local function ground(x: number, z: number): Vector3
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, Layout.height(x, z) + 6, z), Vector3.new(0, -60, 0), params) -- from under the arch
	return if hit then hit.Position else Vector3.new(x, 2, z)
end

local function folder(arena: Instance, name: string): Folder
	local old = arena:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, arena
	return f
end

type Shape = { { part: BasePart, at: CFrame, size: Vector3 } } -- meshes around the middle of their own box
local DUST = Color3.fromRGB(124, 108, 88)

local function centred(parts: { BasePart }): Shape
	local frame = parts[1].CFrame
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in parts do
		local at, half = frame:ToObjectSpace(p.CFrame), p.Size / 2
		for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
			local v = at * (half * c)
			lo, hi = lo:Min(v), hi:Max(v)
		end
	end
	local shape = {}
	for _, p in parts do
		table.insert(shape, { part = p, at = CFrame.new(-(lo + hi) / 2) * frame:ToObjectSpace(p.CFrame), size = hi - lo })
	end
	return shape
end

-- The Long Watch's meshes called name_Something: the first, and of every other kind the one nearest to it.
local function shipShape(name: string, only: string?): Shape
	local first: BasePart?, near = nil, {} :: { [string]: BasePart }
	for _, d in (Workspace :: any).LongWatch:GetDescendants() do
		if d:IsA("MeshPart") and d.Name:match("^" .. name .. "_") and (not only or d.Name:find(only)) then
			first = first or d
			local best, from = near[d.Name], (first :: BasePart).Position
			if d ~= first and d.Name ~= (first :: BasePart).Name and (d.Position - from).Magnitude < (if best then (best.Position - from).Magnitude else 12) then
				near[d.Name] = d
			end
		end
	end
	local parts = { first :: BasePart }
	for _, d in near do
		table.insert(parts, d)
	end
	return centred(parts)
end

local function podShape(): Shape
	local parts = {}
	for _, d in (ReplicatedStorage :: any).Assets.DropCapsule:GetChildren() do
		if d:IsA("BasePart") and d.Transparency == 0 and d.Material ~= M.Neon and d.Name ~= "Seat" then
			table.insert(parts, d)
		end
	end
	return centred(parts)
end

local function smoke(at: Vector3, parent: Instance, wide: number, tall: number, rate: number, dark: Color3)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency = "Smoke", Vector3.new(wide, 1, wide), at, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = "rbxasset://textures/particles/smoke_main.dds", rate
	local life = if tall > 100 then 20 else 6
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life * 0.8, life), NumberRange.new(tall / life * 0.85, tall / life * 1.1), Vector2.new(5, 5)
	e.Acceleration = Vector3.new(tall / life / life * 0.35, 0, tall / life / life * 0.12) -- the wind has it once it is up
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, wide * 0.9), NumberSequenceKeypoint.new(0.35, wide * 1.9), NumberSequenceKeypoint.new(1, wide * 4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.05, 0.15), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Color, e.LightInfluence, e.LightEmission = ColorSequence.new(dark, dark:Lerp(Color3.fromRGB(120, 104, 100), 0.5)), 0.7, 0
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-9, 9)
	e.Parent, p.Parent = p, parent
end

-- Fire you can see from the beach: a wide lick of flame, and the light it throws.
local function fire(at: Vector3, parent: Instance, wide: number)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency = "Fire", Vector3.new(wide, 1, wide), at, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = "rbxasset://textures/particles/fire_main.dds", 9
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(0.9, 1.7), NumberRange.new(wide * 0.6, wide * 1.1), Vector2.new(14, 14)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, wide * 0.55), NumberSequenceKeypoint.new(0.3, wide * 0.8), NumberSequenceKeypoint.new(1, wide * 0.15) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) })
	e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(Color3.fromRGB(255, 190, 96), Color3.fromRGB(226, 74, 20)), 1, 0
	e.Brightness, e.Rotation, e.RotSpeed = 3, NumberRange.new(-25, 25), NumberRange.new(-30, 30)
	e.Parent = p
	local glow = Instance.new("PointLight")
	glow.Color, glow.Brightness, glow.Range, glow.Shadows = Color3.fromRGB(255, 136, 50), 4, math.min(60, wide * 3), false
	glow.Parent, p.Parent = p, parent
end

local function cover(arena: Instance)
	local into = folder(arena, "Cover")
	local panel, crate, beam, pod = shipShape("Wall_Panel"), shipShape("Crate"), shipShape("Header_Beam", "Plate"), podShape()
	local rng = Random.new(7)
	local model: Model

	-- One shape, its middle at `at`, `scale` times as big.
	local function put(shape: Shape, at: CFrame, scale: number | Vector3)
		local by = if typeof(scale) == "number" then Vector3.one * scale else scale :: Vector3
		for _, s in shape do
			local p = s.part:Clone()
			for _, d in p:GetChildren() do
				if not d:IsA("SurfaceAppearance") then
					d:Destroy()
				end
			end
			for _, tag in p:GetTags() do
				p:RemoveTag(tag)
			end
			p.Size *= by
			p.CFrame = at * CFrame.new(s.at.Position * by) * s.at.Rotation
			p.Color = p.Color:Lerp(DUST, 0.3)
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, true
			p.Parent = model
		end
	end
	local function turn(x: number, y: number, z: number): CFrame
		return CFrame.fromEulerAnglesYXZ(math.rad(x), math.rad(y), math.rad(z))
	end
	local function loose(n: number): number -- a few degrees either way
		return rng:NextNumber(-n, n)
	end

	local function dugIn(at: CFrame, scale: number, high: number, tilt: number) -- two panels back to back round a solid core, sunk to `high`
		local deep = 0.99 * scale
		local mid = at * CFrame.new(0, high - 6 * scale, 0) * turn(tilt, 0, loose(2.5))
		put(panel, mid * CFrame.new(0, 0, deep * 0.9) * turn(0, 180, 0), scale)
		put(panel, mid * CFrame.new(0, 0, -deep * 0.9), scale)
		-- the panels were made to hang on a wall, open at the back: a thin core, and a steel frame round the edge
		for _, f in { { 13.4, 11.8, 0.3, 0, 0 }, { 0.4, 12.2, 3.7, 6.8, 0 }, { 0.4, 12.2, 3.7, -6.8, 0 }, { 14, 0.4, 3.7, 0, 6 } } do
			local bar = Instance.new("Part")
			bar.Name, bar.Size, bar.CFrame = "Frame", Vector3.new(f[1], f[2], f[3]) * scale, mid * CFrame.new(f[4] * scale, f[5] * scale, 0)
			bar.Material, bar.MaterialVariant, bar.Color = M.Metal, "LW_Steel", Color3.fromRGB(96, 88, 82)
			bar.Anchored, bar.CanCollide, bar.CanQuery, bar.CanTouch = true, false, false, false
			bar.Parent = model
		end
	end
	local tank = (ReplicatedStorage :: any).Assets:FindFirstChild("HoverTank")
	local function tankPart(name: string, at: CFrame) -- each is drawn around its own hinge
		for _, d in { name, name .. "Glow" } do
			local src = tank:FindFirstChild(d) :: BasePart?
			if src then
				local p = src:Clone()
				local skin = p:FindFirstChildOfClass("SurfaceAppearance")
				if skin then
					skin.Color = Color3.fromRGB(196, 172, 152) -- burnt and dusted: any darker and it is a hole in the picture
				else
					p.Material = M.SmoothPlastic
				end
				p.Color = Color3.fromRGB(30, 24, 23)
				p.CFrame = at * src.PivotOffset:Inverse()
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, true
				p.Parent = model
			end
		end
	end
	local make: { [string]: (CFrame) -> () } = {
		Barricade = function(at)
			dugIn(at, 0.6, 3.3, loose(4))
		end,
		Wall = function(at)
			dugIn(at, 0.74, 7.4, loose(3))
		end,
		Crate = function(at)
			local high = crate[1].size.Y * 1.3
			put(crate, at * CFrame.new(-0.1, high / 2, -1.55) * turn(0, loose(6), 0), 1.3)
			put(crate, at * CFrame.new(0.15, high / 2, 1.55) * turn(0, 180 + loose(6), 0), 1.3)
			put(crate, at * CFrame.new(0.2, high * 1.5, loose(0.6)) * turn(0, loose(25), 0), 1.3)
		end,
		Pod = function(at)
			put(pod, at * CFrame.new(0, 1.7, 0) * turn(loose(20), 0, 90 + loose(5)) * turn(0, 25, 0), 0.95)
		end,
		Upright = function(at)
			put(pod, at * CFrame.new(0, 3.1, 0) * turn(12, 0, 8 + loose(4)), 0.95)
		end,
		-- blown up: the engine torn off, a side plate gone, sunk on one side, and pieces of it all round
		Tank = function(at)
			if tank then
				local body = at * CFrame.new(0, -0.25, 0) * turn(0, 90, 0) * turn(loose(5), 0, 5 + loose(4))
				tankPart("Hull", body)
				-- where the turret sat: a black hole, and what still burns in it
				local hole = Instance.new("Part")
				hole.Name, hole.Shape, hole.Size = "Hole", Enum.PartType.Cylinder, Vector3.new(0.3, 5.3, 5.3)
				hole.CFrame = body * CFrame.new(0, 3.86, 0.55) * turn(0, 0, 90)
				hole.Material, hole.Color, hole.Anchored = M.Slate, Color3.fromRGB(12, 10, 10), true
				hole.CanCollide, hole.CanQuery, hole.CanTouch, hole.CastShadow = false, false, false, false
				hole.Parent = model
				fire((body * CFrame.new(0, 4, 0.55)).Position, model, 3)
				tankPart("Engine", body * CFrame.new(loose(0.7), -0.45, 1.7) * turn(-7, loose(9), loose(7)))
				tankPart("Plate", body * CFrame.new(-4.15, 0, 0.33) * turn(0, 0, 0))
				tankPart("Repulsor", body * CFrame.new(3.8, 0.3, -6.3) * turn(0, 0, 14))
				tankPart("Repulsor", body * CFrame.new(-3.8, 0.42, -3.7))
				for i, name in { "Plate", "Repulsor", "Pod", "Repulsor", "Gun", "Repulsor" } do
					local a, far = i * 1.1 + loose(20) / 40, rng:NextNumber(9, 19)
					local p = at * Vector3.new(math.cos(a) * far, 0, math.sin(a) * far)
					tankPart(name, CFrame.new(ground(p.X, p.Z) + Vector3.new(0, if name == "Pod" then 0.4 else 0.25, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.2), 0) * (if name == "Plate" then turn(0, 0, 78 + loose(8)) else turn(loose(16), 0, loose(24))))
				end
			end
		end,
		TankTurret = function(at)
			if tank then
				local body = at * CFrame.new(0, 0.55, 0) * turn(0, 70, 0) * turn(-9 + loose(5), 0, 13 + loose(6))
				tankPart("Turret", body)
				tankPart("Gun", body * CFrame.new(0.89, 1.3, -3.9))
				tankPart("Gun", body * CFrame.new(-0.89, 1.2, -3.8) * turn(-7, 9, 0))
				tankPart("Pod", body * CFrame.new(-3.95, 1.55, 1.75) * turn(24, 8, 0))
			end
		end,
		Trap = function(at)
			local yaw = loose(40)
			for i = 0, 2 do -- a hedgehog: three beams through one point
				put(beam, at * CFrame.new(0, 1.9, 0) * turn(0, yaw + i * 120, 0) * turn(0, 0, 38), Vector3.new(6.8 / 15, 0.42, 1.5))
			end
		end,
	}

	for i, spec in Layout.PLACED do
		local piece = Layout.PIECES[spec[1]]
		local size: Vector3 = piece.size
		local flat = CFrame.Angles(0, math.rad(spec[4]), 0)
		local foot = ground(spec[2], spec[3])
		local low = foot.Y -- stand on the lowest corner, so nothing hangs in the air
		for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			local at = flat * Vector3.new(size.X * 0.42 * c[1], 0, size.Z * 0.42 * c[2])
			low = math.min(low, ground(spec[2] + at.X, spec[3] + at.Z).Y)
		end
		low = if piece.rock or piece.mound then Layout.height(spec[2], spec[3], true) else math.max(low, foot.Y - 1.2)
		local at = CFrame.new(spec[2], low, spec[3]) * flat
		model = Instance.new("Model")
		model.Name = spec[1]
		local box = Instance.new("Part")
		box.Name, box.Size, box.Transparency = "Body", size, 1
		box.CFrame = at * CFrame.new(0, size.Y / 2, 0)
		box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.CastShadow = true, not piece.rock, not piece.rock, false, false
		if piece.cover then
			box:AddTag("Cover")
		end
		box:SetAttribute("Index", i)
		box.Parent = model
		model.PrimaryPart = box
		if make[spec[1]] then
			make[spec[1]](at)
		end
		if spec[1] == "Tank" then
			smoke((at * CFrame.new(0, 3.4, 0)).Position, model, 2.2, 34, 3, Color3.fromRGB(34, 30, 30))
		end
		model.Parent = into
	end
end

-- ===== the dead =====
type Limb = { mesh: BasePart, limb: string, at: CFrame }
type Figure = { joints: { { name: string, from: string, to: string, c0: CFrame, c1: CFrame } }, meshes: { Limb }, gun: { { mesh: BasePart, at: CFrame } } }

-- What a character model is made of, so it can be laid down without its joints.
local function figure(source: Model): Figure
	local f: Figure = { joints = {}, meshes = {}, gun = {} }
	local limbs: { [BasePart]: boolean } = {}
	for _, d in source:GetDescendants() do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and d.Part0 and d.Part1 and d.Part1.Parent == source then
			limbs[d.Part0], limbs[d.Part1] = true, true
			table.insert(f.joints, { name = d.Name, from = d.Part0.Name, to = d.Part1.Name, c0 = d.C0, c1 = d.C1 })
		end
	end
	local rifle = source:FindFirstChild("Rifle")
	for _, d in source:GetDescendants() do
		if not d:IsA("MeshPart") or d.Transparency > 0.9 then
			continue
		elseif rifle and d:IsDescendantOf(rifle) then
			table.insert(f.gun, { mesh = d, at = (rifle :: any).MainReceiver.CFrame:ToObjectSpace(d.CFrame) })
		else
			local best, near = nil :: BasePart?, math.huge -- the limb it covers: named after it, or the closest
			for limb in limbs do
				local far = if limb ~= d and d.Name:find(limb.Name) then -1 / #limb.Name else (limb.Position - d.Position).Magnitude
				if limb ~= d and far < near then
					best, near = limb, far
				end
			end
			if best then
				table.insert(f.meshes, { mesh = d, limb = best.Name, at = best.CFrame:ToObjectSpace(d.CFrame) })
			end
		end
	end
	return f
end

local function deg(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end
-- How they lie: which way up, and what is bent. A joint's own X swings a limb forward.
local LIES: { { up: number, bend: { [string]: CFrame } } } = {
	{ up = 90, bend = { LeftShoulder = deg(20, 0, -62), RightShoulder = deg(150, 0, 30), RightElbow = deg(35), LeftElbow = deg(20), LeftHip = deg(12, 0, -14), RightHip = deg(48, 0, 12), RightKnee = deg(-70), Neck = deg(-8, 38, 0) } }, -- on the back, one knee up
	{ up = -90, bend = { LeftShoulder = deg(165, 0, -24), RightShoulder = deg(-6, 0, 24), LeftElbow = deg(30), LeftHip = deg(4, 0, -16), RightHip = deg(26, 0, 14), RightKnee = deg(-48), Neck = deg(0, -52, 0), Waist = deg(0, 10, 0) } }, -- face down, reaching
	{ up = 96, bend = { LeftShoulder = deg(70, 0, -14), RightShoulder = deg(24, 0, 70), LeftElbow = deg(74), RightElbow = deg(12), LeftHip = deg(-4, 0, -10), RightHip = deg(6, 0, 20), Waist = deg(10, -14, 0), Neck = deg(-10, -30, 0) } }, -- on the back, a hand on the chest
}

local function fallen(arena: Instance)
	local into = folder(arena, "Fallen")
	local kinds = { Soldier = figure((game:GetService("StarterPlayer") :: any).StarterCharacter), Trooper = figure((game:GetService("ServerStorage") :: any).EnemyTrooper) }
	local rng = Random.new(3)
	for i, spec in Layout.FALLEN do
		local f, lie = kinds[spec[1]], LIES[(i - 1) % #LIES + 1]
		local place = { HumanoidRootPart = CFrame.identity } :: { [string]: CFrame }
		for _ = 1, #f.joints do -- from the root outwards, whatever order they are listed in
			for _, j in f.joints do
				if place[j.from] and not place[j.to] then
					place[j.to] = place[j.from] * j.c0 * (lie.bend[j.name] or CFrame.identity) * j.c1:Inverse()
				end
			end
		end
		local lost = if spec[1] == "Trooper" and i % 3 == 0 then "RightLowerArm" else nil -- some machines came apart
		local model = Instance.new("Model")
		model.Name = spec[1]
		local spot = ground(spec[2], spec[3])
		local east, north = ground(spec[2] + 2, spec[3]) - ground(spec[2] - 2, spec[3]), ground(spec[2], spec[3] - 2) - ground(spec[2], spec[3] + 2)
		local flat = CFrame.fromMatrix(spot, east.Unit, east:Cross(north).Unit) * CFrame.Angles(0, math.rad(spec[4]), 0)
		local function lay(src: BasePart, at: CFrame): BasePart
			local p = src:Clone()
			for _, d in p:GetChildren() do
				if d:IsA("SurfaceAppearance") then
					d.Color = d.Color:Lerp(DUST, 0.45)
				else
					d:Destroy()
				end
			end
			if p.Material == M.Neon or p.Name:find("Glow") then -- its light is out
				p.Material, p.Color = M.SmoothPlastic, Color3.fromRGB(26, 18, 18)
			else
				p.Color = p.Color:Lerp(DUST, 0.3)
			end
			p.CFrame = at
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = true, false, false, false, true, false
			p.Parent = model
			return p
		end
		local laid, low = {}, math.huge
		for _, m in f.meshes do
			local limb = place[m.limb]
			if limb and not (lost and (m.limb == lost or m.limb == "RightHand")) then
				local at = deg(lie.up) * limb * m.at
				local reach = math.abs(at.RightVector.Y) * m.mesh.Size.X + math.abs(at.UpVector.Y) * m.mesh.Size.Y + math.abs(at.LookVector.Y) * m.mesh.Size.Z
				if not m.limb:find("Lower") and not m.limb:find("Hand") and not m.limb:find("Foot") then
					low = math.min(low, at.Y - reach / 2) -- they lie on the body; a hand may sink in
				end
				table.insert(laid, { mesh = m.mesh, at = at })
			end
		end
		for _, l in laid do
			lay(l.mesh, flat * CFrame.new(0, -low - 0.18, 0) * l.at)
		end
		local drop = flat * CFrame.new(rng:NextNumber(1.8, 2.6) * (if rng:NextNumber() < 0.5 then -1 else 1), 0.2, rng:NextNumber(-1.5, 1.5)) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(90))
		for _, g in f.gun do
			lay(g.mesh, drop * g.at)
		end
		model.Parent = into
	end
end

-- ===== the carrier =====
local function carrier(arena: Instance)
	local old = arena:FindFirstChild("Carrier")
	if old then
		old:Destroy()
	end
	local source = (ReplicatedStorage :: any).Assets:FindFirstChild("CarrierWreck")
	if not source then
		return
	end
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = "Carrier", Enum.ModelStreamingMode.Persistent -- far off, and always in sight
	local lies = {}
	for i, w in Layout.WRECK do
		local at = CFrame.new(w[2]) * CFrame.fromOrientation(math.rad(w[3]), math.rad(w[4]), math.rad(w[5]))
		lies[i] = at
		for _, d in source:GetChildren() do
			if d.Name:match("^%a+") == w[1] then
				local p = d:Clone()
				p.CFrame = at * d.PivotOffset:Inverse()
				p.CastShadow = d.Name:find("Armor") ~= nil or d.Name:find("Burnt") ~= nil
				p.Parent = model
			end
		end
	end
	-- it still burns: at the break of both halves, in the holes along the back, and in the engine that came off
	local stern, bow, bell = lies[1], lies[2], lies[3]
	for _, f in { { stern, -26, -8, -4, 34 }, { stern, 14, 4, -2, 40 }, { stern, 40, -6, 2, 24 }, { stern, -30, 34, 30, 20 }, { stern, 18, 40, 62, 22 }, { bow, -20, -6, -4, 38 }, { bow, 16, 2, -8, 32 }, { bow, 2, 32, -84, 18 }, { bell, 0, 0, 20, 15 } } do
		fire(f[1] * Vector3.new(f[2], f[3], f[4]), model, f[5])
	end
	smoke(stern * Vector3.new(4, 30, 10), model, 25, 340, 3.4, Color3.fromRGB(26, 23, 24)) -- the tall one, out of the break
	smoke(stern * Vector3.new(14, 40, 66), model, 14, 230, 2.4, Color3.fromRGB(40, 35, 35))
	smoke(bow * Vector3.new(0, 26, -20), model, 17, 260, 2.6, Color3.fromRGB(32, 28, 28))
	model.Parent = arena
end

-- ===== what makes the place: none of it stands where anyone walks, so none of it is solid =====
local function dress(arena: Instance)
	local into = folder(arena, "Dressing")
	local rng = Random.new(11)
	-- broken stone at the foot of everything steep, big ones close in
	local rocks = (ReplicatedStorage :: any).Assets.DropRocks:GetChildren()
	local kit = (game:GetService("ServerStorage") :: any).AlienKit -- our own models: blender/alien_kit.py, the vault's Alien Kit note has their ids
	local boulders, crystals = { kit.RockA, kit.RockB, kit.RockC }, { kit.CrystalA, kit.CrystalB }
	-- One of the kit, its foot in the ground. scale: 1 as it was modelled.
	local function plant(src: MeshPart, at: Vector3, scale: number, yaw: number, lean: number, sink: number): MeshPart
		local p = src:Clone()
		p.Size *= scale
		p.CFrame = CFrame.new(at) * CFrame.fromEulerAnglesYXZ(rng:NextNumber(-lean, lean), yaw, rng:NextNumber(-lean, lean)) * CFrame.new(0, p.Size.Y / 2 - sink * p.Size.Y, 0)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Parent = true, false, false, false, into
		return p
	end
	local laid = 0
	for _ = 1, 9000 do
		if laid >= 420 then
			break
		end
		local x, z = rng:NextNumber(Layout.PLAY.x0 + 14, Layout.PLAY.x1 + 6), rng:NextNumber(Layout.PLAY.z0 + 4, Layout.PLAY.z1 - 14)
		local here, up = Layout.height(x, z), 0
		if here > 7 or here < 0.8 or Layout.fromWay(x, z) < 1 or (Vector3.new(x, 0, z) - Layout.HOME * Vector3.new(1, 0, 1)).Magnitude < 40 then
			continue
		end
		for a = 0, 315, 45 do
			up = math.max(up, Layout.height(x + 6 * math.cos(math.rad(a)), z + 6 * math.sin(math.rad(a))) - here)
		end
		local pebble = up < 4
		if pebble and rng:NextNumber() > 0.05 then
			continue
		end
		laid += 1
		local size = if pebble then rng:NextNumber(0.5, 1.3) else 1.2 + 4 * rng:NextNumber() ^ 2.2
		local spot = ground(x, z)
		if size > 2.5 then -- big enough to hide behind: a real one, solid, and well off the ways, where everybody walks
			if Layout.fromWay(x, z) < 6 then
				continue
			end
			local stone = plant(boulders[rng:NextInteger(1, 3)], spot, size * 0.19, rng:NextNumber(0, 6.2), 0.35, 0.22)
			stone.Name, stone.CanCollide, stone.CanQuery = "Boulder", true, true
			if up > 6 and rng:NextNumber() < 0.3 then -- crystal grows where the rock has split
				for i = 1, rng:NextInteger(2, 4) do
					local a = rng:NextNumber(0, 6.28)
					local by = ground(x + math.cos(a) * i * 1.3, z + math.sin(a) * i * 1.3)
					local c = plant(crystals[rng:NextInteger(1, 2)], by, (if i == 1 then rng:NextNumber(0.6, 0.95) else rng:NextNumber(0.2, 0.45)), a, 0.45, 0.1)
					c.Name, c.CastShadow, c.CanCollide, c.CanQuery = "Crystal", i == 1, i == 1, i == 1
					if i == 1 then
						local glow = Instance.new("PointLight")
						glow.Color, glow.Brightness, glow.Range, glow.Shadows, glow.Parent = Color3.fromRGB(190, 230, 70), 0.9, 9, false, c
					end
				end
			end
			continue
		end
		local p = rocks[rng:NextInteger(1, #rocks)]:Clone() :: MeshPart
		p.Size *= size * Vector3.new(rng:NextNumber(0.8, 1.3), rng:NextNumber(0.8, 1.4), rng:NextNumber(0.8, 1.3))
		p.CFrame = CFrame.new(spot + Vector3.new(0, p.Size.Y * 0.12, 0)) * CFrame.fromEulerAnglesYXZ(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.2), rng:NextNumber(-0.4, 0.4))
		p.Material, p.Color = M.Slate, TINT.Rock:Lerp(if rng:NextNumber() < 0.5 then TINT.Basalt else TINT.Sandstone, rng:NextNumber(0, 0.7))
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, size > 1.6
		p.Name, p.Parent = "Stone", into
	end
	-- what grows here: bells on stalks, in families, out of the grass and never on a road
	local stems = 0
	local growing = RaycastParams.new()
	growing.FilterType, growing.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
	for _ = 1, 4000 do
		if stems >= 90 then
			break
		end
		local x, z = rng:NextNumber(Layout.PLAY.x0 + 20, Layout.PLAY.x1 - 6), rng:NextNumber(Layout.PLAY.z0 + 10, Layout.PLAY.z1 - 26)
		if Layout.fromWay(x, z) < 5 or (Vector3.new(x, 0, z) - Layout.HOME * Vector3.new(1, 0, 1)).Magnitude < 42 then
			continue
		end
		local spot = Workspace:Raycast(Vector3.new(x, Layout.height(x, z) + 6, z), Vector3.new(0, -60, 0), growing)
		if not spot or spot.Material ~= M.Grass then
			continue
		end
		for i = 1, rng:NextInteger(2, 5) do
			local a, far = rng:NextNumber(0, 6.28), (i - 1) * rng:NextNumber(0.9, 1.7)
			local foot = ground(x + math.cos(a) * far, z + math.sin(a) * far)
			local p = plant(if i == 1 then kit.PlantA else kit.PlantB, foot, if i == 1 then rng:NextNumber(0.55, 1.05) else rng:NextNumber(0.5, 1.15), a, 0.16, 0.03)
			p.Name, p.CastShadow = "Bell", i == 1
			stems += 1
		end
	end
	for i, s in Layout.PILLARS do
		local foot = ground(s[1], s[2])
		plant(if i % 2 == 0 then kit.PillarB else kit.PillarA, foot, s[4], math.rad(s[3]), 0.05, 0.1).Name = "Pillar"
	end
	-- the carrier's bones in the surf, and its skin against the rock walls
	local function lay(src: BasePart, at: CFrame, scale: number)
		local p = src:Clone()
		for _, d in p:GetChildren() do
			if not d:IsA("SurfaceAppearance") then
				d:Destroy()
			end
		end
		for _, tag in p:GetTags() do
			p:RemoveTag(tag)
		end
		p.Size *= scale
		p.CFrame, p.Color = at, p.Color:Lerp(DUST, 0.35)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, true
		p.Parent = into
	end
	local rib = shipShape("Rib")
	for _, b in Layout.BONES do
		local at = CFrame.new(b[1]) * CFrame.fromOrientation(math.rad(b[2]), math.rad(b[3]), math.rad(b[4]))
		for _, s in rib do
			if s.part.Material ~= M.Neon then
				lay(s.part, at * CFrame.new(s.at.Position * b[5]) * s.at.Rotation, b[5])
			end
		end
	end
	for _, d in (ReplicatedStorage :: any).Assets.CarrierWreck:GetChildren() do
		if d.Name:match("^Slab") then
			for _, s in Layout.SKIN do
				lay(d, CFrame.new(s[1]) * CFrame.fromOrientation(math.rad(s[2]), math.rad(s[3]), math.rad(s[4])) * d.PivotOffset:Inverse(), 1)
			end
		end
	end
	-- what was torn off lies round the cover: flat things, nothing you trip over
	local litter = { shipShape("Deck_Plate"), shipShape("Header_Beam", "Plate"), shipShape("Deck_Grate") }
	for _, spec in Layout.PLACED do
		local piece = Layout.PIECES[spec[1]]
		if piece.rock or spec[1] == "Trap" or spec[1] == "Tank" then
			continue
		end
		for _ = 1, rng:NextInteger(1, 3) do
			local a, far = rng:NextNumber(0, 6.28), piece.size.X / 2 + rng:NextNumber(0.5, 5)
			local x, z = spec[2] + math.cos(a) * far, spec[3] + math.sin(a) * far
			if Layout.fromWay(x, z) < 0 then
				continue
			end
			local kind = rng:NextInteger(1, #litter)
			local scale = ({ 0.55, 0.3, 0.5 })[kind]
			local at = CFrame.new(ground(x, z) + Vector3.new(0, 0.1, 0)) * CFrame.fromEulerAnglesYXZ(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
			for _, s in litter[kind] do
				if s.part.Material ~= M.Neon then
					lay(s.part, at * CFrame.new(s.at.Position * scale) * s.at.Rotation, scale)
				end
			end
		end
	end
	-- lights the first landing set round its landing zone; they still burn
	for a = 15, 345, 30 do
		local at = Layout.HOME + Vector3.new(38 * math.cos(math.rad(a)), 0, 27 * math.sin(math.rad(a)))
		local stick = Instance.new("Part")
		stick.Name, stick.Size, stick.Material, stick.Color = "Flare", Vector3.new(0.22, 0.22, 1.1), M.Neon, Color3.fromRGB(70, 225, 255)
		stick.CFrame = CFrame.new(ground(at.X, at.Z) + Vector3.new(0, 0.2, 0)) * CFrame.Angles(rng:NextNumber(0.1, 0.5), rng:NextNumber(0, 6.28), 0)
		stick.Anchored, stick.CanCollide, stick.CanTouch, stick.CanQuery, stick.CastShadow = true, false, false, false, false
		local glow = Instance.new("PointLight")
		glow.Color, glow.Brightness, glow.Range, glow.Shadows, glow.Parent = stick.Color, 1.6, 7, false, stick
		stick.Parent = into
	end
	-- their spire: grown, not built, round a red heart
	local spire = Instance.new("Model")
	spire.Name, spire.ModelStreamingMode = "Spire", Enum.ModelStreamingMode.Persistent
	local foot = ground(Layout.SPIRE.X, Layout.SPIRE.Z)
	local body, heart = kit.Spire:Clone() :: MeshPart, kit.Spire_Glow:Clone() :: MeshPart
	local down = CFrame.new(foot - Vector3.new(0, body:GetAttribute("Foot") + 5, 0)) -- both keep their place from the file; its roots go into the rock
	body.CFrame, heart.CFrame = down * body.CFrame, down * heart.CFrame
	body.CastShadow, heart.CastShadow, heart.Material, heart.Color = true, false, M.Neon, Color3.fromRGB(255, 44, 26)
	body.Parent, heart.Parent, spire.PrimaryPart = spire, spire, body
	local RED = heart.Color
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows, lamp.Parent = RED, 6, 60, false, heart
	local ray = Instance.new("Part")
	ray.Shape, ray.Size, ray.CFrame, ray.Color, ray.Material, ray.Transparency = Enum.PartType.Cylinder, Vector3.new(420, 1.6, 1.6), CFrame.new(foot + Vector3.new(0, 270, 0)) * CFrame.Angles(0, 0, math.rad(90)), RED, M.Neon, 0.86
	ray.Anchored, ray.CanCollide, ray.CanTouch, ray.CanQuery, ray.CastShadow, ray.Parent = true, false, false, false, false, spire
	spire.Parent = into
	-- somebody else's war, behind the mountains
	smoke(Vector3.new(-150, 60, -440), into, 20, 260, 1.6, Color3.fromRGB(44, 38, 40))
	smoke(Vector3.new(300, 60, -230), into, 16, 220, 1.4, Color3.fromRGB(40, 36, 38))
end

-- Low sun over the sea, from the side: long shadows, lit ground. The sky is painted for this sun (blender/alien_sky.py): a ringed giant over
-- the cliffs, two moons. Move the clock and their lit sides are wrong.
function Build.light()
	local L = game:GetService("Lighting")
	L.ClockTime, L.GeographicLatitude, L.Brightness, L.ExposureCompensation = 17.05, 0, 3.4, 0.25
	L.ColorShift_Top, L.ColorShift_Bottom = Color3.fromRGB(255, 202, 154), Color3.fromRGB(46, 50, 46)
	L.Ambient, L.OutdoorAmbient = Color3.fromRGB(62, 62, 60), Color3.fromRGB(110, 110, 102)
	local air = L:FindFirstChildOfClass("Atmosphere") :: Atmosphere
	air.Density, air.Offset, air.Haze, air.Glare = 0.38, 0.05, 2.1, 0.35
	air.Color, air.Decay = Color3.fromRGB(186, 164, 130), Color3.fromRGB(94, 88, 70)
	local sky = L:FindFirstChildOfClass("Sky") :: Sky
	for face, id in { Ft = 123443788763324, Bk = 92072514342441, Lf = 113583589970759, Rt = 79570664255603, Up = 91437965591589, Dn = 109933128232412 } do
		(sky :: any)["Skybox" .. face] = "rbxassetid://" .. id
	end
	sky.SunAngularSize, sky.MoonAngularSize, sky.StarCount = 8, 0, 0 -- the stars are in the picture, or they'd shine through the giant
	Workspace.GlobalWind = Vector3.new(7, 0, 4); -- the grass moves
	(Workspace.Terrain :: any).GrassLength = 0.3 -- knee high: it must not hide them
end

local function edge(arena: Instance)
	local into, P = folder(arena, "Edge"), Layout.PLAY
	local cx, cz, w, d = (P.x0 + P.x1) / 2, (P.z0 + P.z1) / 2, P.x1 - P.x0, P.z1 - P.z0
	for _, s in { { P.x0, cz, 2, d }, { P.x1, cz, 2, d }, { cx, P.z0, w, 2 }, { cx, P.z1, w, 2 } } do
		local wall = Instance.new("Part")
		wall.Name, wall.Size, wall.CFrame, wall.Transparency = "Edge", Vector3.new(s[3], 80, s[4]), CFrame.new(s[1], 26, s[2]), 1
		wall.Anchored, wall.CanQuery, wall.CanTouch, wall.CastShadow = true, false, false, false
		wall.Parent = into
	end
end

-- Where the enemy's dropship sets down (tag LandingField, Dropships), where the portal may open (tag PortalSpot, PhaseService), and what troopers would rather go round (RobotSpawner's path costs).
local function marks(arena: Instance)
	local spots = folder(arena, "PortalSpots")
	for _, at in Layout.PORTALS do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position, p.Transparency = "PortalSpot", Vector3.one, ground(at.X, at.Z), 1
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p:AddTag("PortalSpot")
		p.Parent = spots
	end
	local fields = folder(arena, "LandingFields")
	for i, at in Layout.FIELDS do
		local p = spots:GetChildren()[1]:Clone()
		p:RemoveTag("PortalSpot")
		p:AddTag("LandingField")
		p.Name, p.Position = "LandingField", ground(at.X, at.Z)
		p:SetAttribute("Lane", ({ "the Beach", "the Crash", "the Gully" })[i])
		p.Parent = fields
	end
	for _, flank in Layout.FLANKS do
		local p = fields:GetChildren()[1]:Clone()
		p.CFrame = CFrame.new(ground(flank[1].X, flank[1].Z)) * CFrame.Angles(0, math.rad(flank[2]), 0)
		p:SetAttribute("Lane", flank[3])
		p:SetAttribute("Flank", true)
		p.Parent = fields
	end
end

-- Bolts meet what you see, feet meet a simple box (Shots). What asks for something solid sets RespectCanCollide.
function Build.hittable(arena: Instance): string
	local shapes, boxes = 0, 0
	for _, p in arena:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		elseif p.Transparency >= 1 then
			p.CanQuery, p.CollisionGroup = false, Shots.BOXES
			boxes += 1
		elseif p:IsDescendantOf((arena :: any).Cover) then
			p.CanQuery = true
			if p:IsA("MeshPart") then
				(p :: any).CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
			end
			shapes += 1
		end
	end
	return `{shapes} shapes stop bolts, {boxes} boxes no longer do`
end

function Build.build(coverOnly: boolean?): string
	local arena = Workspace:FindFirstChild("OutpostArena") :: Model
	if not coverOnly then
		land()
		local home = Layout.HOME
		local off = math.abs(ground(home.X, home.Z).Y - home.Y)
		assert(off < 0.1, `the ground is {off} studs off the plan`)
		for _, route in (arena :: any).AttackRoutes:GetChildren() do
			local at = Layout.SPAWNS[route:GetAttribute("EntryIndex")]
			for _, node in route:GetChildren() do
				if at and node:GetAttribute("RouteIndex") == 1 then
					node.Position = ground(at.X, at.Z)
				end
			end
		end
		edge(arena)
	end
	cover(arena)
	Build.hittable(arena)
	marks(arena)
	fallen(arena)
	carrier(arena)
	dress(arena)
	return `{#Layout.PLACED} pieces`
end

return Build
