--!nonstrict
-- Puts the new Long Watch (LongWatchData, FBX files of Blender_A02) in the place of the old one, in Edit. The old ship is kept as
-- ServerStorage.LongWatch_old (its tags as attribute OldTags), and this builds from it, so it can run again. What is in Workspace.LongWatch:
--   Shell: what never moves. Moving: bridges, clamps, hoists, crane. Pods: 1 to 4. Collision: invisible. Lamps: by room. Backdrop, Slide_Chute: the old ones.
-- What the clients copy for boxes and the drone goes to ReplicatedStorage.Assets.ShipKit.
-- Run: require(game.ServerStorage.Tests.Tools:Clone().LongWatchBuild)()
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local D = require(script.Parent.LongWatchData)
local V = Vector3.new
local FLIP = CFrame.Angles(0, math.pi, 0) -- FBX files come in turned half round
local FILES = { Deck = 121799283041602, Berths = 132199514093294, Armory = 125315457566655, Workshop = 119702167181766, Hall = 92044409331485, Moving = 108904503054903 } -- LongWatch_A02_*.fbx
local PEG, ROUGH = "rbxassetid://75921271080714", "rbxassetid://75148629389258"
local AFT = CFrame.new(0, 0, 16) * CFrame.Angles(0, math.pi, 0)
local TALL = 9 -- studs: how high the walls round the pits really stop you
local QUIET = { Warm = true, Cyan = true, Green = true, Red = true, Ready = true, Screen = true, Feed = true, Holo = true, Glass = true, Letter = true, Rubber = true, Peg = true }

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name, m.Parent = name, parent
	return m
end

return function(): string
	local bring = Instance.new("Folder")
	for name, id in FILES do
		local m = InsertService:LoadAsset(id)
		m.Name, m.Parent = name, bring
	end
	local old = ServerStorage:FindFirstChild("LongWatch_old")
	if not old then
		old = Workspace.LongWatch
		old.Name, old.Parent = "LongWatch_old", ServerStorage
	end
	for _, d in old:GetDescendants() do -- or the game finds them in there
		local tags = d:GetTags()
		if tags[1] then
			d:SetAttribute("OldTags", table.concat(tags, ","))
			for _, tag in tags do
				d:RemoveTag(tag)
			end
		end
	end
	if Workspace:FindFirstChild("LongWatch") then
		Workspace.LongWatch:Destroy()
	end
	local ship = old:Clone() :: Model
	ship.Name, ship.Parent = "LongWatch", Workspace
	for _, d in ship:GetDescendants() do
		local tags = d:GetAttribute("OldTags")
		if tags then
			d:SetAttribute("OldTags", nil)
			for _, tag in tags:split(",") do
				d:AddTag(tag)
			end
		end
	end
	local O = ship:GetPivot()

	if not MaterialService:FindFirstChild("LW_DeckPolished") then -- its own copy: the old floor keeps its shine
		local v = (MaterialService :: any).LW_Deck:Clone()
		v.Name, v.RoughnessMap, v.Parent = "LW_DeckPolished", ROUGH, MaterialService
	end

	-- what the clients copy
	if ReplicatedStorage.Assets:FindFirstChild("ShipKit") then
		ReplicatedStorage.Assets.ShipKit:Destroy()
	end
	local kit = group(ReplicatedStorage.Assets, "ShipKit")
	local function keep(src: BasePart, base: CFrame) -- Seat: from there to the part
		local p = src:Clone()
		p:SetAttribute("Seat", base:ToObjectSpace(src.CFrame))
		p.Anchored, p.CanCollide, p.Parent = true, false, kit
	end
	for _, p in ship.Launch_Pits:GetChildren() do
		if p.Name == "Release_Collar_Hull" and O:PointToObjectSpace(p.Position).X < 0 then
			keep(p, p.CFrame)
		end
	end
	keep(ship.Emissive_Trim.Emissive_Collar_Cyan, ship.Emissive_Trim.Emissive_Collar_Cyan.CFrame)
	local crateAt = O * CFrame.new(-34.3, 0, 12.4)
	for _, p in ship.Props:GetChildren() do
		if (p.Position - crateAt.Position).Magnitude < 2.2 then
			keep(p, crateAt)
		end
	end

	-- clear out
	local weld, steam = ship.Lights.Weld, {}
	for _, p in ship.Lights:GetChildren() do
		if p.Name == "Steam" or p.Name == "Light" and O:PointToObjectSpace(p.Position).Y < 0 then
			table.insert(steam, p)
		end
	end
	local lamps = group(ship, "Lamps")
	weld.Parent = lamps
	for _, p in steam do
		p.Parent = lamps
	end
	for _, name in { "Bay_Walls", "Bay_Shell_Structure", "Launch_Pits", "Bay_Viewport_BackWall", "Weaponsmith_Bench_Right", "Gun_Locker_Left", "Props", "Emissive_Trim", "Collision", "OuterShell", "Lights", "Bay_Doors", "RoomLights" } do
		ship[name]:Destroy()
	end
	for _, p in ship.Slide_Chute:GetChildren() do
		if p.Name:match("^Trench_Funnel") then
			p:Destroy()
		end
	end

	-- the meshes
	local sources = {}
	local function dress(p: MeshPart)
		local kind = p.Name:match("_(%a+)$")
		local look = D.LOOK[kind]
		assert(look, p.Name)
		p.Material, p.MaterialVariant, p.Color, p.Transparency = look[1], look[2], look[3], look[4]
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, not QUIET[kind]
		p.TextureID = if kind == "Peg" then PEG else ""
		p.PivotOffset = CFrame.identity
		if kind == "Steel" or kind == "Brass" or kind == "Gold" then
			p.Reflectance = 0.08
		end
	end
	local shell = group(ship, "Shell")
	for _, model in bring:GetChildren() do
		local to = group(shell, model.Name)
		for _, src in model:GetDescendants() do
			if not src:IsA("MeshPart") then
				continue
			end
			dress(src)
			if src.Name:match("_Ready$") or src.Name:match("^LW_Number") then
				continue -- BayDressing writes those
			end
			local at = FLIP * src.CFrame
			if model.Name == "Moving" then
				local what = src.Name:match("^LW_(.+)_%a+$")
				sources[what] = sources[what] or {}
				table.insert(sources[what], { src, at })
			else
				local p = src:Clone()
				p.CFrame, p.Parent = O * at, to
			end
		end
		if model.Name == "Moving" then
			to:Destroy()
		end
	end
	for _, end_ in { CFrame.identity, AFT } do
		for _, l in D.LEDGES do
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = l[1], l[2], O * end_ * l[3], true, false, false, false
			p.Material, p.MaterialVariant, p.Color, p.Parent = D.LOOK.Dark[1], D.LOOK.Dark[2], D.LOOK.Dark[3], shell.Berths
		end
	end
	local moving = group(ship, "Moving")
	local bridges = { ["Bridge_0_-1"] = "Bridge1", ["Bridge_0_1"] = "Bridge2", ["Bridge_1_-1"] = "Bridge3", ["Bridge_1_1"] = "Bridge4" }
	for _, m in D.MOVING do
		local what, name, at = m[1], m[2], m[3]
		local to = group(moving, bridges[name] or name)
		to.WorldPivot = O * at
		for _, s in sources[what] or {} do
			local p = s[1]:Clone()
			p.CFrame, p.Parent = O * at * s[2], to
		end
	end

	-- the pods: where they hang, their hatches to the bridges
	local pods = ship.Pods
	local seats = {}
	for _, m in D.MOVING do
		local index = m[2]:match("^Hatch(%d)_Number")
		if index then
			seats[tonumber(index)] = m[3]
		end
	end
	for index = 3, 4 do
		local pod = pods["Pod" .. index - 2]:Clone()
		pod.Name, pod.Parent = "Pod" .. index, pods
	end
	for index, at in seats do
		pods["Pod" .. index]:PivotTo(O * at)
		moving["Hatch" .. index .. "_Number"]:Destroy()
	end
	for _, name in { "Slide_Chute" } do
		for _, p in ship[name]:GetChildren() do
			local q = p:Clone()
			q.CFrame, q.Parent = O * AFT * O:Inverse() * p.CFrame, ship[name]
		end
	end
	for _, p in lamps:GetChildren() do
		if p ~= weld then
			local q = p:Clone()
			q.CFrame, q.Parent = O * AFT * O:Inverse() * p.CFrame, lamps
		end
	end

	-- what you bump into
	local solids = group(ship, "Collision")
	local function solid(name: string, size: Vector3, at: CFrame, stone: boolean?, round: boolean?)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Material = name, size, O * at, if stone then Enum.Material.Marble else Enum.Material.Metal
		p.Anchored, p.CanTouch, p.Transparency, p.CastShadow = true, false, 1, false
		if round then
			p.Shape, p.Size, p.CFrame = Enum.PartType.Cylinder, V(size.Y, size.X, size.Z), O * at * CFrame.Angles(0, 0, math.pi / 2)
		end
		p.Parent = solids
	end
	for _, s in D.SOLID do
		local name, size, at = s[1], s[2], s[3]
		if name:match("^Rail_") or name:match("^Kerb_") or name == "WindowRail" then
			at += V(0, (TALL - size.Y) / 2, 0)
			size = V(size.X, TALL, size.Z)
		end
		solid(name, size, at, name:match("^Hall") ~= nil)
	end
	for _, f in {
		{ "Floor", -30, 30, -32, 48 }, { "Floor", -60, -30, -7, 23 }, { "Floor", 30, 60, -7, 22 }, { "HallWay", 30, 64, 22, 33 }, { "HallFloor", 64, 106, 6, 48 },
	} do
		solid(f[1], V(f[3] - f[2], 2, f[5] - f[4]), CFrame.new((f[2] + f[3]) / 2, -1, (f[4] + f[5]) / 2), f[1]:match("^Hall") ~= nil)
	end
	for index, at in seats do -- the pod itself, and the sides of its bridge
		solid("PodBody", V(7.4, 13, 7.4), at * CFrame.new(0, 9.5, 0))
		local turn, side = if index > 2 then AFT else CFrame.identity, if index % 2 == 1 then -1 else 1
		for _, z in { -19.1, -13.9 } do
			solid("BridgeSide", V(3, TALL, 0.3), turn * CFrame.new(side * 8.2, 3.2 + TALL / 2, z))
		end
	end
	for i, d in { { 7.2, 13 }, { 5.8, 11.4 }, { 4.4, 9.8 } } do -- the steps before the last suit
		solid("HallStep", V(d[1], 0.45 * i, d[2]), CFrame.new(84.5 + 20.3 - d[1] / 2, 0.225 * i, 27), true)
	end
	for _, at in { V(-26.6, 0, 24.6), V(-26.6, 0, 29.4), V(-57, 0, 15.6) } do -- what the loader sets his boxes on (Rules/Loader)
		local crate = CFrame.new(at) * CFrame.Angles(0, math.pi / 2, 0)
		solid("Crate", V(3.8, 2, 2.4), crate * CFrame.new(0, 1, 0))
		for _, src in kit:GetChildren() do
			if src.Name:match("^Crate_") then
				local p = src:Clone()
				p.CFrame, p.Parent = O * crate * src:GetAttribute("Seat"), shell
				p:SetAttribute("Seat", nil)
			end
		end
	end

	-- lamps, by room
	for _, l in D.LIGHTS do
		local name, place, at, range, angle, bright, color, shadow = table.unpack(l)
		local to = lamps:FindFirstChild(place) or group(lamps, place)
		local p, light = Instance.new("Part"), Instance.new(if angle == 0 then "PointLight" else "SpotLight") :: any
		p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, V(0.2, 0.2, 0.2), O * at, 1, true, false, false, false, false
		light.Range, light.Brightness, light.Color, light.Shadows, light.Parent = range, bright, color, shadow, p
		if angle > 0 then
			light.Angle, light.Face = angle, Enum.NormalId.Front
		end
		p.Parent = to
	end

	-- stations and where you wake up
	local function station(name: string, at: Vector3, from: string?, words: string?)
		local p = if from then ship[from]:Clone() else ship[name]
		p.Name, p.CFrame, p.Parent = name, O * CFrame.new(at), ship
		local prompt = p:FindFirstChildOfClass("ProximityPrompt")
		if prompt and words then
			prompt.ActionText = words
		end
	end
	station("Armory", V(-34, 4.5, 8), "WeaponsLocker", "Open Armory")
	station("ArmoryBench", V(-55, 4.5, 8), "WeaponsLocker", "Upgrade Weapons")
	station("TurretWorkshop", V(35, 4.5, 8))
	station("WeaponsLocker", V(-25, 4.5, -8))
	station("Gunsmith", V(25, 4.5, -8))
	for index, s in { { -10, 0, 0 }, { 10, 0, 0 }, { 10, 16, math.pi }, { -10, 16, math.pi } } do
		local name = "ShipSpot" .. index
		local p = ship:FindFirstChild(name) or ship.ShipSpot1:Clone()
		p.Name, p.Parent = name, ship
		p.CFrame = O * CFrame.new(s[1], 0.03, s[2]) * CFrame.Angles(0, s[3], 0)
		p:SetAttribute("Index", index)
	end
	ship.WorldPivot = O
	ship:SetAttribute("Layout", "A02")
	local parts = 0
	for _, p in ship:GetDescendants() do
		parts += if p:IsA("BasePart") then 1 else 0
	end
	local aside = ServerStorage:FindFirstChild("LongWatch_old_assets") or Instance.new("Folder") -- only the old rooms used these
	aside.Name, aside.Parent = "LongWatch_old_assets", ServerStorage
	for _, name in { "HallKit", "TurretHolos" } do
		local a = ReplicatedStorage.Assets:FindFirstChild(name)
		if a then
			a.Parent = aside
		end
	end
	return `built: {parts} parts`
end
