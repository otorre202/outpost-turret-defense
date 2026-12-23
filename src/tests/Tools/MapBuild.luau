--!strict
-- Shapes the beachhead's land and puts its cover up, from MapLayout. Run in Studio Edit, then save the place:
--   require(game.ServerStorage.Tests.Tools.MapBuild:Clone()).build()
-- The cover is what the first landing left: its own pods, hull panels, crates and beams. It is made of the Long Watch's meshes and
-- the drop capsule, so it costs no new assets. What you bump into and shoot at is a plain unseen box around each.
-- It owns all the terrain and Workspace.OutpostArena.Cover, .Edge and .PortalSpots; it moves the first node of each attack route.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Layout = require(script.Parent and script.Parent:FindFirstChild("MapLayout") or game:GetService("ServerStorage").Tests.Tools.MapLayout) :: any

local Build = {}

local M = Enum.Material
local CELL, LOW, HIGH = 4, -28, 72
local FAR = 1024 -- the edge of the world
local LIFT = 2 -- solid ground is drawn, and stood on, this much above what is written; water isn't
local TINT = { Sand = Color3.fromRGB(108, 92, 80), Ground = Color3.fromRGB(96, 82, 70), Basalt = Color3.fromRGB(58, 52, 52), Rock = Color3.fromRGB(80, 69, 64), Mud = Color3.fromRGB(72, 61, 54), Limestone = Color3.fromRGB(74, 64, 57) }

local function materialAt(x: number, y: number, z: number, h: number, inland: number): Enum.Material
	local slope = math.max(math.abs(Layout.height(x + 2, z) - Layout.height(x - 2, z)), math.abs(Layout.height(x, z + 2) - Layout.height(x, z - 2))) / 4
	local spot = math.noise(x / 19, 21, z / 19)
	if h < 8.5 and Layout.shortcut(x, z) then
		return M.Limestone -- paths go by what the ground is made of; a PathfindingModifier does nothing on terrain
	end
	if slope > 0.55 or h > 8 then
		return if math.noise(x / 40, y / 5, z / 40) > 0 then M.Basalt else M.Rock -- bands, like strata
	elseif inland < 15 + 8 * spot then
		return M.Sand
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
	terrain:Clear()
	local function sea(x0: number, x1: number, z0: number, z1: number)
		slab(x0, x1, z0, z1, LOW, Layout.SEA_BED, M.Sand)
		slab(x0, x1, z0, z1, Layout.SEA_BED, 0, M.Water)
		task.wait()
	end
	sea(-FAR, S.x0, -FAR, FAR)
	sea(S.x0, FAR, S.z1, FAR)
	sea(S.x0, -116, -FAR, S.z0)
	slab(-116, FAR, -FAR, S.z0, LOW, 2 - LIFT, M.Ground)
	slab(S.x1, FAR, S.z0, 64, LOW, 2 - LIFT, M.Ground)
	sea(S.x1, FAR, 64, S.z1)
	-- the shaped part, in strips
	local nx, ny = (S.x1 - S.x0) / CELL, (HIGH - LOW) / CELL
	for z0 = S.z0, S.z1 - 40, 40 do
		local solid, amount, water = {}, {}, {}
		for ix = 1, nx do
			solid[ix], amount[ix], water[ix] = {}, {}, {}
			for iy = 1, ny do
				solid[ix][iy], amount[ix][iy], water[ix][iy] = {}, {}, {}
			end
			for iz = 1, 10 do
				local x, z = S.x0 + (ix - 0.5) * CELL, z0 + (iz - 0.5) * CELL
				local h, inland = Layout.height(x, z), Layout.inland(x, z)
				for iy = 1, ny do
					local y = LOW + (iy - 1) * CELL
					local full = math.clamp((h - LIFT - y) / CELL, 0, 1)
					solid[ix][iy][iz] = if full > 0 then materialAt(x, y, z, h, inland) else M.Air
					amount[ix][iy][iz] = full
					water[ix][iy][iz] = if inland < 12 then math.clamp((0 - y) / CELL, 0, 1) * (1 - full) else 0
				end
			end
		end
		terrain:WriteVoxelChannels(Region3.new(Vector3.new(S.x0, LOW, z0), Vector3.new(S.x1, HIGH, z0 + 40)), CELL, { SolidMaterial = solid, SolidOccupancy = amount, LiquidOccupancy = water })
		task.wait()
	end
end

local function ground(x: number, z: number): Vector3
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -200, 0), params)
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
local DUST = Color3.fromRGB(122, 104, 90)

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
		model.Parent = into
	end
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

-- Where the portal may open (tag PortalSpot, PhaseService), and what troopers would rather go round (RobotSpawner's path costs).
local function marks(arena: Instance)
	local spots = folder(arena, "PortalSpots")
	for _, at in Layout.PORTALS do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position, p.Transparency = "PortalSpot", Vector3.one, ground(at.X, at.Z), 1
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p:AddTag("PortalSpot")
		p.Parent = spots
	end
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
	marks(arena)
	return `{#Layout.PLACED} pieces`
end

return Build
