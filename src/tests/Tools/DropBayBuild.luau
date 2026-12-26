--!strict
-- Assembles the Long Watch drop bay from the imported kit (Assets/Vanguard_DropBay/*.fbx) and replaces
-- Workspace.LongWatch. Run in Studio Edit:
--   require(game.ServerStorage.Tests.Tools.DropBayBuild:Clone()).build(kitFolder)
-- The kit's meshes are never edited; each is cloned as often as DropBayLayout says. Meshes have no collision:
-- players walk on a few invisible blocks. Keeps what DropService needs: the model name LongWatch and the
-- ShipSpot tags (Index 1, 2) with -Z toward the pods.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(script.Parent and script.Parent:FindFirstChild("DropBayLayout") or game:GetService("ServerStorage").Tests.Tools.DropBayLayout) :: any

local Build = {}
Build.ORIGIN = CFrame.new(0, 1000, 700) -- far above the map, out of every gameplay sightline
local HATCH = 24 -- degrees the pod turns on its carriage so its hatch faces the platform

-- paint: { color, texture set }. "Painted" is see-through where the paint is whole, so the part color shows.
local PAINT: { [string]: any } = {
	Hull = { Color3.fromRGB(50, 54, 61), "Painted" }, Plate = { Color3.fromRGB(76, 82, 91), "Painted" }, Pale = { Color3.fromRGB(150, 152, 148), "Painted" },
	Deck = { Color3.fromRGB(56, 60, 67), "Painted" }, Dark = { Color3.fromRGB(28, 30, 33), "Painted" }, Olive = { Color3.fromRGB(76, 84, 52), "Painted" },
	Yellow = { Color3.fromRGB(206, 142, 26), "Painted" }, Steel = { Color3.fromRGB(140, 143, 146), "Bare" }, Hazard = { Color3.fromRGB(206, 142, 26), "Hazard" },
	Paint = { Color3.fromRGB(199, 196, 184) },
}
local NEON = { Cyan = Color3.fromRGB(105, 190, 225), Warm = Color3.fromRGB(226, 112, 34), Lamp = Color3.fromRGB(232, 224, 210) }

type Fit = { turn: CFrame, scale: number }
-- How the importer placed this kit: its turn about Y and its scale, read from two pieces far apart.
local function fitOf(kit: { [string]: BasePart }): Fit
	local names = {}
	for name in kit do
		if Layout.meshes[name] then
			table.insert(names, name)
		end
	end
	table.sort(names)
	local ratios = {}
	for _, n in names do
		local m = Layout.meshes[n]
		table.insert(ratios, Vector3.new(m[6], m[7], m[8]).Magnitude / kit[n].Size.Magnitude)
	end
	table.sort(ratios)
	local scale = ratios[math.ceil(#ratios / 2)] or 1
	-- every file is exported about the same origin, so centre offsets inside one file show the turn
	local best, bestErr = CFrame.identity, math.huge
	for q = 0, 3 do
		local turn = CFrame.Angles(0, q * math.pi / 2, 0)
		local err, count = 0, 0
		for i = 2, #names do
			local a, b = names[i - 1], names[i]
			if kit[a].Parent == kit[b].Parent then
				local ma, mb = Layout.meshes[a], Layout.meshes[b]
				local want = turn:VectorToWorldSpace(Vector3.new(mb[3] - ma[3], mb[4] - ma[4], mb[5] - ma[5]))
				err += ((kit[b].Position - kit[a].Position) * scale - want).Magnitude
				count += 1
			end
		end
		if count > 0 and err / count < bestErr then
			best, bestErr = turn, err / count
		end
	end
	return { turn = best, scale = scale }
end

-- uploaded 2026-12-22 from Assets/Vanguard_DropBay/textures
local MAPS: { [string]: string } = {
	Painted = "rbxassetid://99632340692125", -- v02, a third of the grime (2026-12-22)
	Bare = "rbxassetid://111646220440377",
	Hazard = "rbxassetid://92090184244418",
}

-- Color map only: with normal, metal and roughness maps Roblox packs the four together, and those packs stopped loading,
-- which left the whole ship white (BUG-047). The full sets are kept in ServerStorage.ShipTextures_FullSets.
local function maps(set: string): SurfaceAppearance
	local sa = Instance.new("SurfaceAppearance") :: any
	sa.ColorMap, sa.AlphaMode = MAPS[set], Enum.AlphaMode.Overlay
	if set == "Bare" then
		sa.Color = Color3.fromRGB(128, 134, 142) -- bare steel reads as white without its metal map
	end
	return sa
end

function Build.frame(side: string, s: number): CFrame
	local rows = Layout.slide[side]
	local i = math.clamp(math.floor((s - rows[1][1]) / 2) + 1, 1, #rows - 1)
	local a, b = rows[i], rows[i + 1]
	return CFrame.new(unpack(a, 2, 13)):Lerp(CFrame.new(unpack(b, 2, 13)), math.clamp((s - a[1]) / 2, 0, 1))
end

-- Where a row of Layout.place stands: the middle of its mesh.
local function middle(row: { any }): CFrame
	local m = Layout.meshes[row[1]]
	return Build.ORIGIN * CFrame.new(unpack(row, 2, 13)) * CFrame.new(m[3], m[4], m[5])
end

local function group(ship: Instance, name: string): Model
	local g = ship:FindFirstChild(name)
	if not g then
		g = Instance.new("Model")
		g.Name, g.Parent = name, ship
	end
	return g :: Model
end

-- Brings the standing ship in line with DropBayLayout: takes out what the layout no longer has and puts in what is new, from this
-- import or from a piece the ship already has. Then run ShipSurfaces.apply. Returns how many came out and went in.
function Build.sync(kitRoot: Instance): (number, number)
	local ship = workspace:FindFirstChild("LongWatch") :: Model
	local kit: { [string]: BasePart } = {}
	for _, d in kitRoot:GetDescendants() do
		local name = d.Name:gsub("%.%d+$", "") -- as in build
		if d:IsA("BasePart") and Layout.meshes[name] then
			kit[name] = d
		end
	end
	local fit = fitOf(kit)
	local standing: { [string]: { BasePart } }, looks: { [string]: BasePart } = {}, {}
	local owned = {} -- the groups the layout fills; the rest (pods, backdrop, crew) is left alone
	for _, m in Layout.meshes do
		owned[m[1]] = true
	end
	for _, d in ship:GetDescendants() do
		if d:IsA("MeshPart") and d.Parent and owned[d.Parent.Name] then
			d.Name = d.Name:gsub("%.%d+$", "") -- the chutes were put in under the importer's numbered names
			standing[d.Name] = standing[d.Name] or {}
			table.insert(standing[d.Name], d)
			looks[d.Name:match("_(%a+)$") or ""] = d
		end
	end
	local keep: { [BasePart]: boolean }, put = {}, 0
	local new = {}
	for _, row in Layout.place do
		local at, found = middle(row).Position, false
		for _, p in standing[row[1]] or {} do
			if not keep[p] and (p.Position - at).Magnitude < 0.15 then
				keep[p], found = true, true
				break
			end
		end
		if not found then
			table.insert(new, row)
		end
	end
	for _, row in new do
		local m, src, own = Layout.meshes[row[1]], kit[row[1]], standing[row[1]]
		local p: BasePart
		if src then
			local look = looks[m[2]]
			p = src:Clone()
			p:ClearAllChildren()
			p.Size = src.Size * fit.scale
			p.Material, p.MaterialVariant, p.Color = look.Material, look.MaterialVariant, look.Color
			for _, c in look:GetChildren() do
				c:Clone().Parent = p
			end
			p.CFrame = middle(row) * fit.turn:Inverse() * src.CFrame.Rotation
		else
			local copy: BasePart? = nil
			for _, other in Layout.place do -- a piece that stands where the layout has it, so its turn is known
				for _, o in if other[1] == row[1] then own or {} else {} do
					if not copy and keep[o] and (middle(other).Position - o.Position).Magnitude < 0.15 then
						copy = o:Clone();
						(copy :: BasePart).CFrame = middle(row) * middle(other):ToObjectSpace(o.CFrame)
					end
				end
			end
			assert(copy, "neither in the import nor in the ship: " .. row[1])
			p = copy
		end
		p.Name = row[1]
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.CastShadow = p.Size.Magnitude > 6 and not NEON[m[2]]
		p.Parent = group(ship, m[1])
		put += 1
	end
	local out = 0
	for _, list in standing do
		for _, p in list do
			if not keep[p] then
				p:Destroy()
				out += 1
			end
		end
	end
	return out, put
end

-- The hologram silhouettes for the turret bay, true to size, each with its pivot where the drawing had it (Outpost/TurretBay).
function Build.holos(kitRoot: Instance): number
	local kit: { [string]: BasePart } = {}
	for _, d in kitRoot:GetDescendants() do
		local name = d.Name:gsub("%.%d+$", "")
		if d:IsA("BasePart") and Layout.meshes[name] then
			kit[name] = d
		end
	end
	local fit = fitOf(kit)
	local home = ReplicatedStorage.Assets
	local old = home:FindFirstChild("TurretHolos")
	if old then
		old:Destroy()
	end
	local folder, n = Instance.new("Folder"), 0
	for name, src in kit do
		local m = Layout.meshes[name]
		if m[1] == "Holo" then
			local p = src:Clone()
			p:ClearAllChildren()
			p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, src.Size * fit.scale, true, false, false, false, false
			p.PivotOffset = (CFrame.new(m[3], m[4], m[5]) * fit.turn:Inverse() * src.CFrame.Rotation):Inverse()
			p.Parent = folder
			n += 1
		end
	end
	folder.Name, folder.Parent = "TurretHolos", home
	return n
end

-- A kit of props true to size, each with its pivot where the drawing had it, in the ship's own surfaces, as Assets.<kitName>. Its plan is the
-- module of that name beside this one; one and other are two of its meshes, far apart.
local function props(import: Instance, kitName: string, one: string, other: string): number
	local plan, surfaces = (require :: any)(script.Parent[kitName]) :: any, require(script.Parent.ShipSurfaces) :: any
	local home = ReplicatedStorage.Assets
	local old = home:FindFirstChild(kitName)
	if old then
		old:Destroy()
	end
	local kit: { [string]: BasePart } = {}
	for _, d in import:GetDescendants() do
		local name = d.Name:gsub("%.%d+$", "")
		if d:IsA("BasePart") and plan[name] then
			kit[name] = d
		end
	end
	-- every mesh was drawn about one origin, so where two of them are shows the scale and the turn
	local a, b = kit[one], kit[other]
	local ma, mb = plan[one], plan[other]
	local scale = Vector3.new(ma[4], ma[5], ma[6]).Magnitude / a.Size.Magnitude
	local best, off = CFrame.identity, math.huge
	for q = 0, 3 do
		local turn = a.CFrame.Rotation * CFrame.Angles(0, q * math.pi / 2, 0) -- Studio drops an import facing the camera
		local miss = ((b.Position - a.Position) * scale - turn:VectorToWorldSpace(Vector3.new(mb[1] - ma[1], mb[2] - ma[2], mb[3] - ma[3]))).Magnitude
		if miss < off then
			best, off = turn, miss
		end
	end
	assert(off < 0.05, `the import does not match the drawing: {off}`)
	local folder, n = Instance.new("Folder"), 0
	for name, src in kit do
		local m, p = plan[name], src:Clone()
		p:ClearAllChildren()
		p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, src.Size * scale, true, false, false, false, false
		p.PivotOffset = (CFrame.new(m[1], m[2], m[3]) * best:Inverse() * src.CFrame.Rotation):Inverse()
		local kind = name:match("_(%a+)$")
		local look = surfaces.PAINT[kind]
		if kind == "Dark" and not name:match("^Arms_Plinth") then
			look = { "MAT_Polymer", Color3.fromRGB(34, 35, 37) } -- foam, rubber, grips
		end
		if look then
			p.Material, p.MaterialVariant, p.Color = Enum.Material.Metal, look[1], look[2]
		else
			p.Material = if kind == "Paint" then Enum.Material.SmoothPlastic else Enum.Material.Neon
			p.Color = if kind == "Cyan" or kind == "Edge" or kind == "Lines" then Color3.fromRGB(70, 225, 255) elseif kind == "Violet" then Color3.fromRGB(150, 110, 255) elseif kind == "Lamp" then Color3.fromRGB(255, 236, 205) else Color3.fromRGB(196, 194, 184)
		end
		p.Parent = folder
		n += 1
	end
	folder.Name, folder.Parent = kitName, home
	return n
end
function Build.armory(import: Instance): number -- Armory_Kit_v01.fbx: Outpost/ArmoryHall
	return props(import, "ArmoryKit", "Ammo_Shelf_Yellow", "Arms_Lid_Olive")
end
function Build.field(import: Instance): number -- Field_Kit_v01.fbx: grenades, knife, the lobby's holo projector and the beachhead it shows
	local n = props(import, "FieldKit", "Holo_Base_Steel", "Knife_Edge") -- one that isn't in the middle, or half a turn looks the same
	for _, p in (ReplicatedStorage :: any).Assets.FieldKit:GetChildren() do -- small things in your hand: the ship's plates are far too coarse on them
		local thing, kind = p.Name:match("^(%a+)_(%a+)$")
		if kind == "Land" then
			p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(116, 96, 74)
		elseif thing ~= "Plasma" and thing ~= "Emp" and thing ~= "Knife" then
			continue
		elseif kind == "Dark" or kind == "Hull" then
			p.MaterialVariant, p.Color = "MAT_Polymer", if kind == "Hull" then Color3.fromRGB(58, 60, 66) else Color3.fromRGB(34, 35, 38)
		elseif kind == "Steel" then
			p.MaterialVariant, p.Color = "", if thing == "Knife" then Color3.fromRGB(70, 73, 79) else Color3.fromRGB(104, 108, 114)
		elseif kind == "Olive" or kind == "Yellow" then
			p.MaterialVariant, p.Material = "", Enum.Material.SmoothPlastic
		end
	end
	return n
end

-- What players stand on and bump into: { x, y, z (centre), size x, y, z }.
function Build.solids(ship: Instance)
	local old = ship:FindFirstChild("Collision")
	if old then
		old:Destroy()
	end
	local solid = group(ship, "Collision")
	local function block(name: string, at: CFrame, size: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency, p.Size, p.CFrame, p.CastShadow = name, true, 1, size, Build.ORIGIN * at, false
		p.Material = Enum.Material.DiamondPlate -- metal footsteps
		p.Parent = solid
	end
	local function box(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number)
		block(name, CFrame.new(x, y, z), Vector3.new(sx, sy, sz))
	end
	box("Deck", 0, -1, 0, 60, 2, 64) -- solid over the trenches too: nobody may fall down the chute (owner, 2026-12-22)
	for _, s in { -1, 1 } do
		box("TrenchFence", s * 12, 6, -8.8, 13.6, 12, 0.6)
		box("TrenchFence", s * 12, 6, -23.4, 13.6, 12, 0.6)
		box("TrenchFence", s * 18.8, 6, -16, 0.6, 12, 14.4)
		block("Slant", CFrame.new(s * 24.9, 16.2, 0) * CFrame.Angles(0, 0, s * math.pi / 4), Vector3.new(2, 14, 64))
		for _, z in { 32, 16, 0, -16, -30.4 } do
			box("Rib", s * 27.4, 6, z, 2.4, 12, 3.2)
		end
		box("Console", s * 26.6, 2, -23.6, 3.6, 4, 8.6)
		box("StairRail", s * 3.4, 3, -5.6, 0.4, 8, 6.2)
		box("PlatformRail", s * 4.6, 5, -9.4, 2.6, 8, 0.6)
		-- the platform's open side, either side of the hatch bridge, and the pod itself
		box("PlatformRail", s * 5.9, 5, -10.8, 0.5, 8, 2)
		box("BridgeRail", s * 7.6, 6, -12.0, 4, 8, 0.4)
		box("BridgeRail", s * 7.6, 6, -17.6, 4, 8, 0.4)
		box("Bridge", s * 7.3, 2.9, -14.8, 4.4, 0.6, 5.2)
		box("Pod", s * 12.4, 7, -16.4, 5.6, 14, 8) -- the bridge ends at the hatch
	end
	box("Wall", -29.4, 6, 0, 2, 12, 64) -- solid behind the loader's door too: crew only
	-- the right wall, open at the turret bay (z 4.8 to 11.2), and the bay
	box("Wall", 29.4, 6, -13.6, 2, 12, 36.8)
	box("Wall", 29.4, 6, 21.6, 2, 12, 20.8)
	box("Lintel", 29.4, 10.6, 8, 2, 2.8, 6.4)
	box("BayDeck", 40, -1, 8, 22, 2, 30)
	box("BayWall", 50.8, 6, 8, 2, 12, 30)
	box("BayWall", 40, 6, -6, 22, 12, 2)
	box("BayWall", 40, 6, 22, 22, 12, 2)
	box("BayCeiling", 40, 13, 8, 22, 2, 30)
	for _, z in { 0, 8, 16 } do
		box("Stand", 45, 4, z, 5.6, 8, 5.6)
	end
	box("Aft", 0, 10, 33, 60, 20, 2)
	box("Viewport", 0, 10, -33, 60, 20, 2)
	box("WindowRail", 0, 3, -28.6, 48, 6, 0.6)
	box("Ceiling", 0, 21.4, 0, 60, 2, 64)
	box("Locker", -28.3, 6, -8, 2.2, 12, 13.6)
	box("Bench", 27.7, 2, -8, 3.4, 4, 13.4)
	box("Platform", 0, 1.6, -12.4, 11.4, 3.2, 7.8)
	box("PlatformRail", 0, 6, -16.1, 11, 8, 0.4)
	block("Stairs", CFrame.new(0, 1.15, -5.45) * CFrame.Angles(math.rad(28.2), 0, 0), Vector3.new(6.4, 0.6, 7.2)) -- a ramp under the steps
end

-- A dark box around it all, so no sky shows through the seams between panels.
function Build.shell(ship: Instance)
	local old = ship:FindFirstChild("OuterShell")
	if old then
		old:Destroy()
	end
	local shell = group(ship, "OuterShell")
	local function dark(x: number, y: number, z: number, sx: number, sy: number, sz: number)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Material, p.Color = "Dark", true, false, false, false, Enum.Material.SmoothPlastic, Color3.fromRGB(10, 11, 14)
		p.Size, p.CFrame, p.Parent = Vector3.new(sx, sy, sz), Build.ORIGIN * CFrame.new(x, y, z), shell
	end
	dark(0, 48, 0.5, 78, 1, 73)
	dark(0, 23, 37, 78, 51, 1)
	dark(0, 34.5, -35.8, 78, 27, 1) -- above the window
	dark(0, -2.6, 14, 78, 1, 46) -- under the deck, open over the trenches
	dark(0, -2.6, -29.6, 78, 1, 13)
	dark(0, -2.6, -16, 11, 1, 14.4)
	for _, s in { -1, 1 } do
		dark(s * 28.4, -2.6, -16, 19, 1, 14.4)
	end
	dark(-38.5, 23, 0.5, 1, 51, 73)
	dark(38, 31, 0.5, 1, 35, 73) -- over the turret bay
	dark(38, 5, -21.4, 1, 17, 29.4)
	dark(38, 5, 29.8, 1, 17, 14.4)
	dark(52, 5.5, 8, 1, 18, 32)
	dark(45, 14.2, 8, 15, 1, 32)
	dark(41, -1.6, 8, 23, 1, 32)
	for _, z in { -7.2, 23.2 } do
		dark(45, 5.5, z, 15, 18, 1)
	end
end

-- The lamps of the turret bay and of the storeroom behind the loader's door.
function Build.roomLights(ship: Instance)
	local old = ship:FindFirstChild("RoomLights")
	if old then
		old:Destroy()
	end
	local lights = group(ship, "RoomLights")
	local function lamp(kind: string, at: CFrame, color: Color3, range: number, brightness: number, angle: number?)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = "Light", true, false, false, false, 1, Vector3.one * 0.4
		p.CFrame, p.Parent = Build.ORIGIN * at, lights
		local l = Instance.new(kind) :: any
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
		if angle then
			l.Angle, l.Face = angle, Enum.NormalId.Front
		end
		l.Parent = p
	end
	for _, z in { 0, 8, 16 } do
		lamp("SpotLight", CFrame.lookAt(Vector3.new(38, 10.8, z), Vector3.new(45, 2.5, z)), Color3.fromRGB(226, 236, 250), 20, 5, 80)
		lamp("PointLight", CFrame.new(48.6, 7, z + 4), Color3.fromRGB(255, 176, 104), 11, 1.6) -- warm on the back wall
	end
	lamp("PointLight", CFrame.new(-33.5, 9, 8), Color3.fromRGB(255, 190, 120), 15, 2)
end

function Build.build(kitRoot: Instance): (Model, string)
	local kit: { [string]: BasePart } = {}
	for _, d in kitRoot:GetDescendants() do
		local name = d.Name:gsub("%.%d+$", "") -- Blender numbers its copies: Rib_Hull.001
		if d:IsA("BasePart") and Layout.meshes[name] and Layout.meshes[name][1] ~= "Holo" and not kit[name] then
			kit[name] = d
		end
	end
	local missing = {}
	for name in Layout.meshes do
		if not kit[name] and Layout.meshes[name][1] ~= "Holo" then -- those are Build.holos'
			table.insert(missing, name)
		end
	end
	table.sort(missing)
	local fit = fitOf(kit)

	local ship = Instance.new("Model")
	ship.Name = "LongWatch"
	ship:SetAttribute("OwnLight", true) -- lit by its own lamps: client ShipLight turns the sun off aboard
	ship.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- players teleport in; it must already be there
	local O = Build.ORIGIN
	local groups: { [string]: Model } = {}
	local function group(name: string): Model
		if not groups[name] then
			local m = Instance.new("Model")
			m.Name, m.Parent = name, ship
			groups[name] = m
		end
		return groups[name]
	end

	-- the meshes
	local ready: { [string]: BasePart } = {}
	for name, src in kit do
		local m = Layout.meshes[name]
		local p = src:Clone()
		for _, c in p:GetChildren() do
			c:Destroy()
		end
		p.Size = src.Size * fit.scale
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.CastShadow = p.Size.Magnitude > 6 and m[2] ~= "Glass" and not NEON[m[2]]
		local paint = PAINT[m[2]]
		if NEON[m[2]] then
			p.Material, p.Color = Enum.Material.Neon, NEON[m[2]]
		elseif m[2] == "Glass" then
			p.Material, p.Color, p.Transparency = Enum.Material.SmoothPlastic, Color3.fromRGB(150, 200, 230), 0.94 -- Glass would hide the stars (a SurfaceGui) behind it
		elseif m[2] == "Screen" then
			p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(30, 84, 104)
		else
			p.Material, p.Color = if m[2] == "Paint" then Enum.Material.SmoothPlastic else Enum.Material.Metal, paint[1]
			if paint[2] and p:IsA("MeshPart") then -- the tests use plain blocks
				maps(paint[2]).Parent = p
			end
		end
		ready[name] = p
	end
	local placed = 0
	for _, row in Layout.place do
		local src = ready[row[1]]
		if src then
			local m = Layout.meshes[row[1]]
			local p = src:Clone()
			p.Name = row[1]
			p.CFrame = O * CFrame.new(unpack(row, 2, 13)) * CFrame.new(m[3], m[4], m[5]) * fit.turn:Inverse() * kit[row[1]].CFrame.Rotation
			p.Parent = group(m[1])
			placed += 1
		end
	end

	Build.solids(ship)
	Build.shell(ship)

	-- arrival spots (DropService): face the pods
	for i, x in { -5, 5 } do
		local spot = Instance.new("Part")
		spot.Name, spot.Anchored, spot.CanCollide, spot.CanQuery, spot.Transparency = "ShipSpot" .. i, true, false, false, 1
		spot.Size, spot.CFrame = Vector3.new(4, 0.05, 4), O * CFrame.new(x, 0.03, 26)
		spot:SetAttribute("Index", i)
		CollectionService:AddTag(spot, "ShipSpot")
		spot.Parent = ship
	end

	-- the pods, parked on their rails
	local pods = group("Pods")
	local template = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("DropCapsule")
	if template and template:IsA("Model") then
		for i, side in { "left", "right" } do
			local pod = template:Clone()
			pod.Name = "Pod" .. i
			for _, d in pod:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
				elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
					d.Enabled = false
				elseif d:IsA("LuaSourceContainer") then
					d:Destroy()
				end
			end
			pod:PivotTo(CFrame.identity)
			local cf, size = pod:GetBoundingBox()
			local tip = CFrame.new(0, cf.Position.Y - size.Y / 2, 0) -- the pivot isn't at the shield's tip
			pod:PivotTo(O * Build.frame(side, 0) * CFrame.Angles(0, math.pi + math.rad(if side == "left" then HATCH else -HATCH), 0) * tip:Inverse())
			pod.Parent = pods
		end
	end

	-- lights: overhead whites, amber at the feet of the ribs, cyan up the slants, the glow of the chutes
	local lights = group("Lights")
	local function light(kind: string, at: CFrame, color: Color3, range: number, brightness: number, angle: number?, shadows: boolean?)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = "Light", true, false, false, false, 1, Vector3.new(0.4, 0.4, 0.4)
		p.CFrame, p.Parent = O * at, lights
		local l = Instance.new(kind) :: any
		l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, shadows == true
		if angle then
			l.Angle, l.Face = angle, Enum.NormalId.Front
		end
		l.Parent = p
	end
	local down = CFrame.Angles(-math.pi / 2, 0, 0)
	local WHITE, AMBER, CYAN = Color3.fromRGB(255, 240, 222), Color3.fromRGB(255, 138, 40), Color3.fromRGB(70, 200, 255)
	for _, z in { 24, 8, -8 } do
		light("SpotLight", CFrame.new(0, 18.4, z) * down, Color3.fromRGB(200, 222, 255), 52, 0.8, 150, z == 8)
	end
	for _, s in { -1, 1 } do
		light("SpotLight", CFrame.lookAt(Vector3.new(s * 6.5, 17, -1), Vector3.new(s * 11.5, 5, -17)), Color3.fromRGB(255, 222, 180), 34, 1.7, 62, true) -- the pods are the heroes
		light("SpotLight", CFrame.lookAt(Vector3.new(s * 19.5, 14.5, -8), Vector3.new(s * 29, 5.5, -8)), WHITE, 26, 1.4, 100)
		light("PointLight", CFrame.new(s * 27.6, 8.3, -8), WHITE, 11, 0.9) -- under the cabinets
		light("PointLight", CFrame.new(s * 11.5, -4.5, -15), CYAN, 16, 2.2)
		light("PointLight", CFrame.new(s * 13, 26, -22), Color3.fromRGB(215, 236, 255), 22, 2.5)
		for _, z in { 16, 0, -16 } do
			light("PointLight", CFrame.new(s * 25.2, 4.4, z), AMBER, 12, 2.4)
			light("PointLight", CFrame.new(s * 22.6, 14, z), CYAN, 17, 1.6)
		end
	end
	light("SpotLight", CFrame.lookAt(Vector3.new(0, 14.5, 12), Vector3.new(0, 18.4, 0)), WHITE, 20, 5, 95) -- the ship's name
	light("PointLight", CFrame.new(26, 5.6, -3.8), Color3.fromRGB(255, 170, 90), 8, 1.6) -- the bench lamp

	Build.roomLights(ship)

	-- cold steam off the collars, a slow weld on the bench
	local function emit(name: string, at: CFrame, size: Vector3, props: { [string]: any })
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size, p.CFrame = name, true, false, false, false, 1, size, O * at
		p.Parent = groups.Lights
		local e = Instance.new("ParticleEmitter") :: any
		for k, v in props do
			e[k] = v
		end
		e.Parent = p
	end
	local SOFT = "rbxasset://textures/particles/smoke_main.dds"
	for _, s in { -1, 1 } do
		emit("Steam", CFrame.new(s * 12, -2.5, -16), Vector3.new(9, 0.5, 11), { Texture = SOFT, Rate = 7, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.8, 1.8), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12),
			Color = ColorSequence.new(Color3.fromRGB(205, 220, 232)), LightInfluence = 1, Size = NumberSequence.new(2, 6), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(1, 1) }) })
	end
	emit("Weld", CFrame.new(27.2, 3.8, -10.4), Vector3.new(0.2, 0.2, 0.2), { Rate = 0, Lifetime = NumberRange.new(0.25, 0.6), Speed = NumberRange.new(5, 12), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -26, 0), Texture = SOFT,
		Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 120, 30)), LightEmission = 1, Brightness = 5, Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-2.4), Size = NumberSequence.new(0.12, 0) })

	-- stations: one prompt each; the client decides what opens
	for _, st in { { "WeaponsLocker", "Open Gun Locker", -26.6, -8 }, { "Gunsmith", "Upgrade Weapon", 25.6, -8 }, { "TurretWorkshop", "Turret Workshop", 36, 8 } } do
		local a = Instance.new("Part")
		a.Name, a.Anchored, a.CanCollide, a.CanQuery, a.CanTouch, a.Transparency, a.Size = st[1] :: string, true, false, false, false, 1, Vector3.one
		a.CFrame = O * CFrame.new(st[3] :: number, 4.5, st[4] :: number)
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText, pr.ObjectText, pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = st[2] :: string, "Long Watch", 0, 10, false
		pr.Parent, a.Parent = a, ship
		CollectionService:AddTag(a, "ShipStation")
	end

	-- outside the viewport: a painted backdrop close by, like a miniature set, so the map's own sky never shows
	local out = group("Backdrop")
	local function drop(name: string, at: CFrame, size: Vector3): Part
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Material, p.Color, p.Size, p.CFrame = name, true, false, false, false, false, Enum.Material.Neon, Color3.fromRGB(2, 3, 5), size, O * at
		p.Parent = out
		return p
	end
	local space = drop("Space", CFrame.new(0, 10, -190), Vector3.new(420, 300, 2))
	for _, s in { -1, 1 } do
		drop("Space", CFrame.new(s * 210, 10, -112), Vector3.new(2, 300, 156))
	end
	drop("Space", CFrame.new(0, 160, -112), Vector3.new(420, 2, 156))
	drop("Space", CFrame.new(0, -140, -112), Vector3.new(420, 2, 156))
	local stars = Instance.new("SurfaceGui")
	stars.Face, stars.LightInfluence, stars.SizingMode, stars.PixelsPerStud, stars.MaxDistance = Enum.NormalId.Back, 0, Enum.SurfaceGuiSizingMode.PixelsPerStud, 4, 1000
	local rng = Random.new(12)
	for _ = 1, 150 do
		local f = Instance.new("Frame")
		local d = if rng:NextNumber() < 0.12 then 3 else 2
		f.BorderSizePixel, f.Size, f.Position = 0, UDim2.fromOffset(d, d), UDim2.fromScale(rng:NextNumber(), rng:NextNumber())
		f.BackgroundColor3, f.BackgroundTransparency = Color3.fromHSV(0.58, rng:NextNumber(0, 0.25), 1), rng:NextNumber(0, 0.6)
		f.Parent = stars
	end
	stars.Parent = space
	local planetSrc = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Planet")
	if planetSrc and planetSrc:IsA("BasePart") then
		local planet = planetSrc:Clone()
		planet.Name, planet.Anchored, planet.CanCollide, planet.CanQuery, planet.CanTouch, planet.CastShadow = "Planet", true, false, false, false, false
		planet.Size, planet.CFrame, planet.Parent = Vector3.one * 210, O * CFrame.new(26, -72, -150) * CFrame.lookAt(Vector3.zero, Vector3.new(-0.15, 0.66, 0.74)) * CFrame.lookAt(Vector3.zero, require(ReplicatedStorage.Shared.Config.CinematicAssets).planetFace):Inverse(), out
		local sun = drop("PlanetSun", CFrame.lookAt(Vector3.new(-45, 30, -75), Vector3.new(20, 10, -90)), Vector3.one)
		local ray = Instance.new("SpotLight")
		ray.Range, ray.Angle, ray.Brightness, ray.Color, sun.Transparency, ray.Parent = 60, 120, 2.5, Color3.fromRGB(255, 236, 210), 1, sun
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(120, 180, 255), 30, 2
		local gp = drop("PlanetShine", CFrame.new(0, 9, -37), Vector3.one)
		gp.Transparency, glow.Parent = 1, gp
	end

	ship.WorldPivot = O
	return ship, `placed {placed} of {#Layout.place} pieces, scale {math.round(fit.scale * 1000) / 1000}, turn {math.round(math.deg(select(2, fit.turn:ToOrientation())))}, missing {#missing}: {table.concat(missing, ", ", 1, math.min(6, #missing))}`
end

return Build
