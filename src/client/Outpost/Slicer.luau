--!strict
-- An enemy cut in two where the blade went through it (server/Sword leaves the place and the way on it). Every client does its own: the
-- plates the cut misses stay whole and go with their side, the ones it goes through are cut along it (EditableMesh) and glow there until
-- they cool. What is left is Scrap: limbs that fall and lie there, and the sword goes through those again (Slicer.slash), as often as you
-- like, until they are too small. Where a mesh may not be read, that plate goes whole to one side.
-- How a plate is cut: a copy keeps its corners on one side; the others are drawn in, to where their edges cross the cut or to its middle, so
-- the shell closes itself. Nothing is built anew: a client has room for only seven empty EditableMeshes, but for plenty of such copies.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("SwordRules"))
local Grime = require(script.Parent:WaitForChild("Grime"))
local Scrap = require(script.Parent:WaitForChild("Scrap"))
local SliceFx = require(script.Parent:WaitForChild("SliceFx"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local jolt = require(script.Parent:WaitForChild("Jolt"))

local Slicer = {}
local V = Vector3.new
local HOT, WARM, COLD = Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 96, 24), Color3.fromRGB(46, 20, 18)
local AGAIN = 3 -- lumps one swing goes through; the others near it only get a knock
local SMALL = 0.8 -- studs: anything smaller is only knocked away
local SMOKES = 4 -- of the faces of one cut, the biggest: each has its smoke and sparks
local BUDGET = 0.004 -- seconds of cutting a frame
local FULL = 2 -- seconds until it tries again when the device has no room for more cut plates
local full = -math.huge

-- ===== the shapes, read once and ahead of time: reading one takes a while
type Shape = { mesh: EditableMesh, size: Vector3, ids: { number }, at: { Vector3 }, spot: { number }, faces: { number } } -- spot: the same number for corners in one place. faces: three of ids each
local shapes: { [string]: Shape | false } = {}
local queue: { MeshPart } = {}
local reading = false

local spent = os.clock()
local function breathe()
	if os.clock() - spent > BUDGET then
		task.wait()
		spent = os.clock()
	end
end

local function read(part: MeshPart): Shape
	local mesh = AssetService:CreateEditableMeshAsync(part.MeshContent, { FixedSize = true })
	local ids = mesh:GetVertices()
	local at, spot, faces = table.create(#ids), table.create(#ids), {}
	local index: { [number]: number }, spots: { [string]: number } = {}, {}
	for i, id in ids do
		local v = mesh:GetPosition(id)
		index[id], at[i] = i, v
		local key = string.format("%.3f %.3f %.3f", v.X, v.Y, v.Z)
		spots[key] = spots[key] or i
		spot[i] = spots[key]
	end
	for _, face in mesh:GetFaces() do
		for _, id in mesh:GetFaceVertices(face) do
			table.insert(faces, index[id])
		end
		breathe()
	end
	return { mesh = mesh, size = part.MeshSize, ids = ids, at = at, spot = spot, faces = faces }
end

function Slicer.learn(robot: Instance)
	for _, p in robot:GetChildren() do
		if p:IsA("MeshPart") and p.Name:find("^Armor_") and shapes[p.MeshId] == nil then
			shapes[p.MeshId] = false
			table.insert(queue, p:Clone())
		end
	end
	if not reading and queue[1] then
		reading = true
		task.spawn(function()
			while queue[1] do
				local part = table.remove(queue, 1) :: MeshPart
				local ok, shape = pcall(read, part)
				if ok then
					shapes[part.MeshId] = shape
				end
				task.wait(0.1)
			end
			reading = false
		end)
	end
end

-- ===== one plate, one side of the cut
-- The corners once everything under the plane has been drawn in to it, and the hot face alone; nil when nothing is left on that side, and
-- no face when nothing had to go.
local function clip(shape: Shape, at: { Vector3 }, normal: Vector3, off: number): ({ Vector3 }?, { Vector3 }?)
	local n = #at
	local deep = table.create(n)
	local keeps, goes = false, false
	for i, v in at do
		local d = v:Dot(normal) - off
		deep[i] = d
		keeps, goes = keeps or d > 1e-3, goes or d < -1e-3
	end
	if not keeps then
		return nil, nil
	elseif not goes then
		return at, nil
	end
	local sum: { [number]: Vector3 }, count: { [number]: number } = {}, {}
	local middle, all = Vector3.zero, 0
	local faces, spot = shape.faces, shape.spot
	for f = 1, #faces, 3 do
		for k = 0, 2 do
			local a, b = faces[f + k], faces[f + (k + 1) % 3]
			local da, db = deep[a], deep[b]
			if (da >= 0) ~= (db >= 0) then
				local cross = at[a]:Lerp(at[b], da / (da - db))
				local key = spot[if da < 0 then a else b]
				sum[key], count[key] = (sum[key] or Vector3.zero) + cross, (count[key] or 0) + 1
				middle += cross
				all += 1
			end
		end
	end
	if all == 0 then
		return nil, nil
	end
	middle /= all
	local kept, hot = table.create(n), table.create(n)
	for i, v in at do
		if deep[i] >= 0 then
			kept[i], hot[i] = v, middle
		else
			local key = spot[i]
			local to = if count[key] then sum[key] / count[key] else middle
			kept[i], hot[i] = to, to
		end
	end
	return kept, hot
end

-- One side of a plate as a part of its own, and where it is from the plate.
local function build(shape: Shape, at: { Vector3 }, from: Scrap.Plate, cap: boolean): Scrap.Plate?
	local low, high = at[1], at[1]
	for _, v in at do
		low, high = low:Min(v), high:Max(v)
	end
	local middle = (low + high) / 2
	if os.clock() - full < FULL then
		return nil
	end
	local ok, part = pcall(function()
		local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(shape.mesh), { FixedSize = true })
		for i, id in shape.ids do
			mesh:SetPosition(id, at[i] - middle)
		end
		local made = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Performance })
		made.Destroying:Once(function()
			mesh:Destroy()
		end)
		return made
	end)
	breathe()
	if not ok then
		full = os.clock()
		return nil
	end
	part.Size = ((high - low) * from.scale):Max(V(0.02, 0.02, 0.02))
	part.DoubleSided = true
	if cap and not from.cap then
		part.Material, part.Color, part.CastShadow = Enum.Material.Neon, HOT, false
	else
		part.Material, part.Color, part.Reflectance, part.CastShadow = from.part.Material, from.part.Color, from.part.Reflectance, from.part.CastShadow
		local skin = from.part:FindFirstChildOfClass("SurfaceAppearance")
		if skin then
			skin:Clone().Parent = part
		end
	end
	local hub = middle * from.scale
	return { part = part, rel = from.rel * CFrame.new(hub - from.hub), shape = shape, at = at, scale = from.scale, hub = hub, cap = cap }
end

type Face = { plate: Scrap.Plate, out: Vector3, side: number }
type Sides = { [number]: { Scrap.Plate } }
-- Plates (from some frame) cut by planes through `on` (in that frame, too). side: 1 above the first plane, and 2 more above the second.
-- Plates it misses are handed on as they are.
local function cleave(plates: { Scrap.Plate }, on: Vector3, planes: { Vector3 }): (Sides, { Face })
	local sides: Sides, faces: { Face } = {}, {}
	local function put(side: number, plate: Scrap.Plate)
		sides[side] = sides[side] or {}
		table.insert(sides[side], plate)
	end
	for _, plate in plates do
		local whole, crossed = 0, false
		for i, n in planes do
			local far = (plate.rel.Position - on):Dot(n)
			whole += if far >= 0 then i else 0
			crossed = crossed or math.abs(far) < plate.part.Size.Magnitude / 2
		end
		local shape: Shape?, at = plate.shape, plate.at
		if not (shape and at and crossed) then
			put(whole, plate)
			continue
		end
		local pieces: { { at: { Vector3 }, side: number } } = { { at = at, side = 0 } }
		local made: { Face } = {} -- plates of their own and hot faces, together: all of them or none
		local cut, failed = false, false
		for i, n in planes do
			local across = plate.rel:VectorToObjectSpace(n)
			local own, off = across * plate.scale, (plate.rel:PointToObjectSpace(on) + plate.hub):Dot(across)
			local after = {}
			for _, piece in pieces do
				for _, way in { 1, -1 } do
					local side = piece.side + (if way == 1 then i else 0)
					local kept, face = clip(shape, piece.at, own * way, off * way)
					if kept then
						table.insert(after, { at = kept, side = side })
					end
					cut = cut or face ~= nil
					if face and not plate.cap then
						local cap = build(shape, face, plate, true)
						if cap then
							cap.rel -= n * way * 0.012 -- just in front of the plate that closes there
							table.insert(made, { plate = cap, out = -n * way, side = side })
						end
					end
				end
			end
			pieces = after
		end
		if not cut then
			put(if pieces[1] then pieces[1].side else whole, plate)
			continue
		end
		local halves: { Face } = {}
		for _, piece in pieces do
			local half = build(shape, piece.at, plate, plate.cap == true)
			failed = failed or half == nil
			if half then
				table.insert(halves, { plate = half, out = Vector3.zero, side = piece.side })
			end
		end
		if failed then -- no room for more meshes: it stays whole
			for _, list in { made, halves } do
				for _, one in list do
					one.plate.part:Destroy()
				end
			end
			put(whole, plate)
			continue
		end
		for _, one in halves do
			put(one.side, one.plate)
		end
		for _, one in made do
			put(one.side, one.plate)
			table.insert(faces, one)
		end
	end
	return sides, faces
end

-- The faces of a cut glow and cool; the biggest smoke, drip and spit. frame: what the faces' `out` is from.
local function burn(faces: { Face }, frame: CFrame, lumpOf: { [Scrap.Plate]: Scrap.Lump })
	for _, face in faces do
		local cap = face.plate.part
		TweenService:Create(cap, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Color = WARM }):Play()
		task.delay(0.7, function()
			TweenService:Create(cap, TweenInfo.new(2.4), { Color = COLD }):Play()
		end)
		task.delay(3.1, function()
			cap.Material = Enum.Material.CorrodedMetal
		end)
	end
	table.sort(faces, function(a, b)
		return a.plate.part.Size.Magnitude > b.plate.part.Size.Magnitude
	end)
	for i = 1, math.min(SMOKES, #faces) do
		local face = faces[i]
		local lump = lumpOf[face.plate]
		local big = face.plate.part.Size.Magnitude
		if lump and big > 0.35 then
			lump.spit = SliceFx.stump(face.plate.part, frame:VectorToWorldSpace(face.out), math.clamp(big, 0.6, 2.2), i == 1)
		end
	end
	for i = 2, #faces do
		if faces[1].side ~= faces[i].side then
			SliceFx.arc(faces[1].plate.part, faces[i].plate.part)
			break
		end
	end
end

-- ===== the whole body
local JOINTS = { -- limb, the one it hangs on, its joint
	{ "Head", "UpperTorso", "Neck" }, { "UpperTorso", "LowerTorso", "Waist" },
	{ "LeftUpperArm", "UpperTorso", "LeftShoulder" }, { "LeftLowerArm", "LeftUpperArm", "LeftElbow" }, { "LeftHand", "LeftLowerArm", "LeftWrist" },
	{ "RightUpperArm", "UpperTorso", "RightShoulder" }, { "RightLowerArm", "RightUpperArm", "RightElbow" }, { "RightHand", "RightLowerArm", "RightWrist" },
	{ "LeftUpperLeg", "LowerTorso", "LeftHip" }, { "LeftLowerLeg", "LeftUpperLeg", "LeftKnee" }, { "LeftFoot", "LeftLowerLeg", "LeftAnkle" },
	{ "RightUpperLeg", "LowerTorso", "RightHip" }, { "RightLowerLeg", "RightUpperLeg", "RightKnee" }, { "RightFoot", "RightLowerLeg", "RightAnkle" },
}

local function plain(p: BasePart): BasePart
	local copy = p:Clone()
	for _, d in copy:GetDescendants() do
		if not (d:IsA("SurfaceAppearance") or d:IsA("Decal")) then
			d:Destroy()
		end
	end
	copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.LocalTransparencyModifier = true, false, false, false, 0
	if copy.Material == Enum.Material.Neon then
		copy.Material, copy.Color = Enum.Material.SmoothPlastic, COLD -- its lights go out
	end
	return copy
end

type Groups = { [string]: { frame: CFrame, plates: { Scrap.Plate } } }
-- Copies of all its plates, by the limb they are on. gone: the ones they were copied from. joined: limbs that count as part of another.
local function gather(robot: Model, joined: { [string]: string }?): ({ [string]: BasePart }, Groups, { BasePart })
	local limbs: { [string]: BasePart } = {}
	for _, p in robot:GetChildren() do
		if p:IsA("BasePart") and p:FindFirstChildOfClass("Motor6D") then
			limbs[p.Name] = p
		end
	end
	local groups: Groups = {}
	local gone: { BasePart } = {}
	for _, p in robot:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency >= 1 then
			continue
		end
		table.insert(gone, p)
		local limb = p.Name:gsub("^Armor_", ""):gsub("^Glow_", "")
		if not limbs[limb] then
			limb = if p.Name:find("Jet") then "UpperTorso" else "Weapon" -- the pack; the gun or the sword drops out of its hand
		end
		limb = joined and joined[limb] or limb
		local g = groups[limb] or { frame = (limbs[limb] or p).CFrame, plates = {} }
		groups[limb] = g
		local shape = if p:IsA("MeshPart") then shapes[p.MeshId] or nil else nil
		table.insert(g.plates, { part = plain(p), rel = g.frame:ToObjectSpace(p.CFrame), shape = shape, at = if shape then shape.at else nil, scale = if shape then p.Size / shape.size else Vector3.one, hub = Vector3.zero })
	end
	return limbs, groups, gone
end

-- on, normal: the first cut; normal2: a second one through the same place. Returns false when there is nothing to cut.
function Slicer.cut(robot: Model, on: Vector3, normal: Vector3, normal2: Vector3?, push: Vector3): boolean
	spent = os.clock()
	SliceFx.cut(on, normal, push, 1)
	Scrap.stepAside()
	local limbs, groups, gone = gather(robot)
	local planes = { normal }
	if normal2 then
		planes[2] = normal2
	end
	local function sideOf(at: Vector3): number
		return (if (at - on):Dot(normal) >= 0 then 1 else 0) + (if normal2 and (at - on):Dot(normal2) >= 0 then 2 else 0)
	end
	if not gone[1] then
		return false
	end
	local cuts: { [string]: { sides: Sides, faces: { Face } } } = {}
	for limb, g in groups do
		local own = {}
		for i, n in planes do
			own[i] = g.frame:VectorToObjectSpace(n)
		end
		local sides, faces = cleave(g.plates, g.frame:PointToObjectSpace(on), own)
		cuts[limb] = { sides = sides, faces = faces }
	end
	if not robot.Parent then
		for _, c in cuts do
			for _, plates in c.sides do
				for _, plate in plates do
					plate.part:Destroy()
				end
			end
		end
		return false
	end

	for _, p in gone do
		p.LocalTransparencyModifier = 1
		p.Transparency = 1
	end
	local lumps: { [string]: { [number]: Scrap.Lump } } = {}
	local lumpOf: { [Scrap.Plate]: Scrap.Lump } = {}
	local bySide: { [number]: { Scrap.Lump } } = {}
	local allFaces: { Face } = {}
	for limb, c in cuts do
		lumps[limb] = {}
		for side, plates in c.sides do
			local lump = Scrap.make(groups[limb].frame, plates)
			lumps[limb][side] = lump
			bySide[side] = bySide[side] or {}
			table.insert(bySide[side], lump)
			for _, plate in plates do
				lumpOf[plate] = lump
			end
		end
		for _, face in c.faces do
			face.out = groups[limb].frame:VectorToWorldSpace(face.out)
			table.insert(allFaces, face)
		end
	end
	for _, j in JOINTS do -- what still hangs together: limbs whose joint is on the same side as both
		local limb = limbs[j[1]]
		local joint = limb and limb:FindFirstChild(j[3])
		if joint and joint:IsA("Motor6D") and joint.Part0 then
			local at = (joint.Part0.CFrame * joint.C0).Position
			local side = sideOf(at)
			local one, two = lumps[j[2]] and lumps[j[2]][side], lumps[j[1]] and lumps[j[1]][side]
			if one and two then
				Scrap.link(one, two, at, 260)
			end
		end
	end
	burn(allFaces, CFrame.identity, lumpOf)

	-- a breath in which it doesn't know yet; then the halves slide off each other along the cut
	local down = -Vector3.yAxis - normal * -normal.Y
	down = if down.Magnitude > 0.05 then down.Unit else push
	local function isUpper(side: number): boolean
		return (side % 2 == 1) == (normal.Y >= 0)
	end
	local born = os.clock()
	local rest: { [Scrap.Lump]: CFrame } = {}
	for _, list in bySide do
		for _, lump in list do
			rest[lump] = lump.root.CFrame
		end
	end
	while os.clock() - born < 0.16 do
		RunService.PreRender:Wait()
		local u = math.min(1, (os.clock() - born) / 0.16)
		for side, list in bySide do
			if isUpper(side) then
				for _, lump in list do
					lump.root.CFrame = rest[lump] + down * 0.35 * u * u
				end
			end
		end
	end
	for side, list in bySide do
		local out = normal * (if side % 2 == 1 then 1 else -1)
		if normal2 then
			out = (out + normal2 * (if side >= 2 then 1 else -1)).Unit
		end
		local upper = isUpper(side)
		local speed = out * (if upper then 5 else 1.5) + (if upper then down * 3 + push * 5 else push * 1.5) + V(0, if upper then 5 else 0, 0)
		local turn = Vector3.yAxis:Cross(push) * (if upper then 2.2 else 1) + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6
		local middle = Vector3.zero
		for _, lump in list do
			middle += lump.root.Position / #list
		end
		for _, lump in list do -- it goes over as one; its joints do the rest
			local wild = if #lump.links == 0 then 7 else 1
			Scrap.free(lump, speed + turn:Cross(lump.root.Position - middle), turn + V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * wild)
		end
	end
	local chest = lumps.UpperTorso or lumps.LowerTorso
	local _, core = next(chest or {})
	if core then
		Grime.burst(core.root, robot:GetScale())
	end
	return true
end

local function wild(): Vector3
	return V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
end

-- ===== it goes down in one piece, or without its head (TrooperRules.fate)
local JOINED = { LeftHand = "LeftLowerArm", RightHand = "RightLowerArm", LeftFoot = "LeftLowerLeg", RightFoot = "RightLowerLeg" } -- fewer lumps, and nobody sees it
local HOLDS = 5000 -- enough for its joints to carry it, until they give way:
local BLIND = { LeftKnee = 0.3, RightKnee = 0.36 } -- without a head: down on its knees first, and then over
local GIVES = { LeftKnee = 0.5, RightKnee = 0.6, LeftHip = 0.85, RightHip = 0.9, LeftShoulder = 0.7, RightShoulder = 0.6, LeftElbow = 0.7, RightElbow = 0.6 } -- seconds; the back and the neck last
local TOPPLES = 5 -- how fast a lean grows into a fall, 1/s: the root of Scrap.FALLS over its height
local FLICKER = { 0.05, 0.09, 0.14, 0.24, 0.29 } -- seconds: its eyes go out, and on, and out
local STAYS = 4 -- seconds it lies there

-- The end of a neck, red hot. up: it looks up, from the chest; or down, from the head.
local function stub(at: CFrame, frame: CFrame, size: number, up: boolean): Face
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Size, part.Material, part.Color, part.CastShadow = "Neck", Enum.PartType.Cylinder, V(0.16, 0.62, 0.62) * size, Enum.Material.Neon, HOT, false
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CFrame = at * CFrame.Angles(0, 0, math.pi / 2)
	return { plate = { part = part, rel = frame:ToObjectSpace(part.CFrame), scale = Vector3.one, hub = Vector3.zero, cap = true }, out = at.UpVector * (if up then 1 else -1), side = if up then 0 else 1 }
end

-- push: the way the shot went. headless: that shot took its head.
function Slicer.fall(robot: Model, push: Vector3, headless: boolean)
	Scrap.stepAside()
	local lit = {}
	for _, p in robot:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Neon and p.Transparency < 1 then
			lit[p.Name] = p.Color
		end
	end
	local limbs, groups, gone = gather(robot, JOINED)
	if not gone[1] or not groups.UpperTorso then
		return
	end
	local size = robot:GetScale()
	local faces: { Face } = {}
	local neck = limbs.Head and limbs.Head:FindFirstChild("Neck")
	if headless and groups.Head and neck and neck:IsA("Motor6D") and neck.Part0 then
		local at = neck.Part0.CFrame * neck.C0
		faces = { stub(at, groups.UpperTorso.frame, size, true), stub(at, groups.Head.frame, size, false) }
		table.insert(groups.UpperTorso.plates, faces[1].plate)
		table.insert(groups.Head.plates, faces[2].plate)
	end
	for _, p in gone do
		p.LocalTransparencyModifier = 1
		p.Transparency = 1
	end
	local lumps: { [string]: Scrap.Lump } = {}
	local lumpOf: { [Scrap.Plate]: Scrap.Lump } = {}
	local glows: { BasePart } = {}
	for limb, g in groups do
		local lump = Scrap.make(g.frame, g.plates)
		lump.twitch = if limb == "UpperTorso" and headless then 0.5 else 0
		lumps[limb] = lump
		for _, plate in g.plates do
			lumpOf[plate] = lump
			if lit[plate.part.Name] then
				table.insert(glows, plate.part)
			end
		end
	end
	for _, j in JOINTS do
		local limb, one, two = limbs[j[1]], lumps[j[2]], lumps[j[1]]
		local joint = limb and limb:FindFirstChild(j[3])
		if one and two and joint and joint:IsA("Motor6D") and joint.Part0 and not (faces[1] and j[1] == "Head") then
			Scrap.link(one, two, (joint.Part0.CFrame * joint.C0).Position, HOLDS * size ^ 4, if headless then BLIND[j[3]] or 1.7 else GIVES[j[3]] or 1.3)
		end
	end
	burn(faces, CFrame.identity, lumpOf)
	task.spawn(function()
		local began = os.clock()
		for i = 0, #FLICKER do
			while i > 0 and os.clock() - began < FLICKER[i] do
				RunService.PreRender:Wait()
			end
			for _, part in glows do
				local on = i % 2 == 0 and i < #FLICKER
				part.Material, part.Color = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic, if on then lit[part.Name] else COLD
			end
		end
	end)
	local over = Vector3.yAxis:Cross(push) -- it tips over the way the shot went; without its head towards the shot
	local middle, weight, feet, legs = Vector3.zero, 0, Vector3.zero, 0
	for limb, lump in lumps do
		if limb ~= "Weapon" and not (limb == "Head" and headless) then
			local mass = lump.root:GetMass()
			middle, weight = middle + lump.root.Position * mass, weight + mass
			if limb:find("LowerLeg") then
				feet, legs = feet + lump.root.Position, legs + 1
			end
		end
	end
	middle /= weight
	feet = if legs > 0 then feet / legs - V(0, 0.8 * size, 0) else middle - V(0, 2.5 * size, 0)
	local lean = (middle - feet):Dot(push) / math.max(1, middle.Y - feet.Y) -- its pose already leans (aiming: back): that would decide which way it falls
	local tip = over * ((if headless then -0.7 else 0.65) - math.clamp(lean, -0.4, 0.4) * TOPPLES)
	for limb, lump in lumps do
		if limb == "Head" and headless then
			Scrap.free(lump, push * 7 + V(0, 17, 0) + wild() * 5, over * 9 + wild() * 14)
		elseif limb == "Weapon" then
			Scrap.free(lump, push * 2 + wild() * 3, wild() * 5)
		else
			local jerk = if not headless and (limb == "UpperTorso" or limb == "Head") then push * 4 else Vector3.zero
			Scrap.free(lump, tip:Cross(lump.root.Position - feet) + jerk, tip)
		end
	end
	local life = STAYS + math.random()
	for _, lump in lumps do
		lump.life = life -- down into the ground together
	end
	SliceFx.wisp(lumps.UpperTorso.root)
end

-- ===== what lies there, once more
local function again(lump: Scrap.Lump, normal: Vector3, push: Vector3)
	lump.busy = true
	local frame, big = lump.root.CFrame, lump.root.Size.Magnitude
	local on = frame:PointToWorldSpace(lump.root.Size * wild() * 0.3)
	SliceFx.cut(on, normal, push, math.clamp(big / 5, 0.3, 0.7))
	local own = frame:VectorToObjectSpace(normal)
	local onto = frame:PointToObjectSpace(on)
	local sides, faces = cleave(lump.plates, onto, { own })
	lump.busy = false
	if not lump.root.Parent then -- the ground had it first
		for _, plates in sides do
			for _, plate in plates do
				plate.part:Destroy()
			end
		end
		return
	end
	if not (sides[0] and sides[1]) then
		Scrap.free(lump, push * 9 + V(0, 9, 0), wild() * 14)
		return
	end
	frame = lump.root.CFrame -- it fell on, meanwhile
	normal = frame:VectorToWorldSpace(own)
	local speed = lump.root.AssemblyLinearVelocity
	local made: { [number]: Scrap.Lump }, lumpOf: { [Scrap.Plate]: Scrap.Lump } = {}, {}
	for side = 0, 1 do
		made[side] = Scrap.make(frame, sides[side])
		for _, plate in sides[side] do
			lumpOf[plate] = made[side]
		end
	end
	for _, link in table.clone(lump.links) do
		local at = link.a.WorldPosition
		local side = if (at - frame:PointToWorldSpace(onto)):Dot(normal) >= 0 then 1 else 0
		Scrap.link(made[side], if link.one == lump then link.two else link.one, at, 30)
	end
	Scrap.remove(lump) -- with the plates that were cut
	burn(faces, frame, lumpOf)
	for side = 0, 1 do
		local out = normal * (if side == 1 then 1 else -1)
		Scrap.free(made[side], speed * 0.4 + out * 7 + push * 5 + V(0, 8 + 4 * math.random(), 0), wild() * 14)
	end
end

local function within(here: Vector3, look: Vector3): { Scrap.Lump }
	local list = {}
	for _, lump in Scrap.all do
		if not lump.busy and not lump.held and lump.age < lump.life and Rules.reaches(here, look, lump.root.Position, Rules.SCRAP - Rules.REACH) then
			table.insert(list, lump)
		end
	end
	return list
end

function Slicer.near(here: Vector3, look: Vector3): boolean
	return within(here, look)[1] ~= nil
end

-- A cut reaches what lies in front of whoever makes it. here: their middle.
function Slicer.slash(here: Vector3, look: Vector3, cut: number)
	local list = within(here, look)
	if not list[1] then
		return
	end
	spent = os.clock()
	Scrap.stepAside()
	local far: { [Scrap.Lump]: number } = {}
	for _, lump in list do -- the near ones and the big ones first
		far[lump] = (lump.root.Position - here).Magnitude - lump.root.Size.Magnitude + (if lump.root.Size.Magnitude < SMALL then 100 else 0)
	end
	table.sort(list, function(a, b)
		return far[a] < far[b]
	end)
	local normal = CFrame.lookAlong(here, look):VectorToWorldSpace(Rules.normal(cut))
	local first = list[1].root.Position
	SoundRecipes.play("ScrapCut", first)
	jolt(0.09, first, 24)
	for i, lump in list do
		if i <= AGAIN and far[lump] < 90 then
			task.spawn(again, lump, normal, look)
		else
			local at = lump.root.Position - here
			Scrap.free(lump, look * 5 + (at * V(1, 0, 1)).Unit * 3 + V(0, 5, 0), wild() * 8)
		end
	end
end

return Slicer
