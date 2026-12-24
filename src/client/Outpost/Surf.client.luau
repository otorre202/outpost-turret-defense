--!strict
-- Draws the waves on the shore (Rules/Surf) over the plain terrain water: one EditableMesh per stretch of Config/Shoreline, moved every
-- few frames. A mesh carries the swell, the thin sheet that runs up the sand and the wet sand it leaves; its texture is foam, drawn here.
-- Where the game may not use editable meshes (they need an ID-checked owner and a switch in Game Settings, Security), there are none:
-- the sea is simply flat.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio")) :: any
local Surf = require(Shared:WaitForChild("Rules"):WaitForChild("Surf"))
local LINE = require(Shared:WaitForChild("Config"):WaitForChild("Shoreline"))
local player = Players.LocalPlayer

local FINE = if UserInputService.TouchEnabled then 1 else 3 -- columns to one entry of the shoreline (8 studs)
local LONG = 11 -- entries to one mesh; what doesn't fill a last one is cliff anyway
local SEA = { -34, -30, -26, -23, -20, -17.5, -15, -13, -11, -9, -7, -5.5, -4 } -- rows out at sea, studs inland
local SHEET = { 16, 11, 7.5, 5, 3, 1.5, 0.5, 0 } -- rows on the sand, studs behind the sheet's edge
local ROWS = #SEA + #SHEET + 2 -- and two for the wet sand
local NEAR, MIDDLE, FAR = 60, 150, 420 -- studs: up to here it moves 30, 15 and 7 times a second
local OVER = 0.32 -- studs above the sea, or the terrain's own ripples cover it
local LOUD = 1.8 -- of the breaking wave
local TILE = 15 -- studs to one repeat of the foam

local WATER, CREST, FOAM, WET = Color3.fromRGB(20, 62, 74), Color3.fromRGB(58, 122, 128), Color3.fromRGB(226, 232, 236), Color3.fromRGB(16, 12, 14)

type Column = { x: number, z: number, nx: number, nz: number, shore: { number }, along: number }
type Stretch = { part: MeshPart, mesh: EditableMesh, middle: Vector3, columns: { Column }, due: number }

-- ===== the foam: bubbles of three sizes, pulled out of shape, the walls between them white. Seamless.
local SIDE = 256
local function foam(): (EditableImage, Vector2) -- and a place where it is solid
	local rng = Random.new(7)
	local layers = {}
	for _, l in { { 8, 0.05 }, { 17, 0.03 }, { 38, 0.015 } } do
		local dots = {}
		for i = 1, l[1] * l[1] * 2 do
			dots[i] = rng:NextNumber()
		end
		table.insert(layers, { cells = l[1], warp = l[2], dots = dots })
	end
	local function wave(turns: number): number
		return math.sin(2 * math.pi * turns)
	end
	local pixels = buffer.create(SIDE * SIDE * 4)
	local best, solid = 0, Vector2.zero
	for row = 0, SIDE - 1 do
		for column = 0, SIDE - 1 do
			local x, y = column / SIDE, row / SIDE
			local bendX = wave(2 * y + x + 0.16) * 0.6 + wave(5 * y - 3 * x + 0.32) * 0.3 + wave(9 * x + 7 * y) * 0.15
			local bendY = wave(2 * x - y + 0.64) * 0.6 + wave(4 * x + 5 * y + 0.08) * 0.3 + wave(8 * x - 9 * y + 0.48) * 0.15
			local thick = 0.5 + 0.25 * (wave(3 * x + 4 * y + 0.11) + wave(7 * x - 5 * y + 0.49))
			local patch = 0.5 + 0.225 * wave(x + 2 * y + 0.16) + 0.15 * wave(3 * x - 2 * y + 0.32) + 0.125 * wave(5 * x + 4 * y + 0.8)
			local wall = 0
			for k, l in layers do
				local n, dots = l.cells, l.dots
				local px, py = (x + l.warp * bendX) * n, (y + l.warp * bendY) * n
				local cx, cy = math.floor(px), math.floor(py)
				local a, b = 9, 9 -- to the nearest dot and the next
				for i = cx - 1, cx + 1 do
					for j = cy - 1, cy + 1 do
						local at = ((j % n) * n + i % n) * 2
						local dx, dy = i + dots[at + 1] - px, j + dots[at + 2] - py
						local far = math.sqrt(dx * dx + dy * dy)
						if far < a then
							a, b = far, a
						elseif far < b then
							b = far
						end
					end
				end
				local wide = if k == 1 then 0.1 + 0.34 * thick elseif k == 2 then 0.42 - 0.3 * thick else 0.4
				local strong = if k == 1 then 1 elseif k == 2 then 0.85 * math.min(patch * 1.6, 1) else 0.7 * math.clamp(patch * 2 - 0.8, 0, 1)
				wall = math.max(wall, math.max(1 - (b - a) / wide, 0) * strong)
			end
			local alpha = 0.24 + 0.76 * math.min(wall * 1.35, 1) ^ 0.8
			if alpha > best then
				best, solid = alpha, Vector2.new((column + 0.5) / SIDE, (row + 0.5) / SIDE)
			end
			buffer.writeu32(pixels, (row * SIDE + column) * 4, math.floor(alpha * 255) * 0x1000000 + 0xffffff)
		end
		if row % 4 == 3 then
			task.wait()
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(SIDE, SIDE) })
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(SIDE, SIDE), pixels)
	return image, solid
end

-- ===== the meshes
local columns: { Column } = {}
do
	local along = 0
	for i = 1, #LINE do
		local a, b = LINE[i], LINE[i + 1]
		for k = 0, if b then FINE - 1 else 0 do
			local s = k / FINE
			local v = if s == 0 then a else {}
			if s > 0 then
				for j, n in a do
					v[j] = n + (b[j] - n) * s
				end
			end
			local long = math.sqrt(v[3] * v[3] + v[4] * v[4])
			columns[#columns + 1] = { x = v[1], z = v[2], nx = v[3] / long, nz = v[4] / long, shore = v, along = along + s * 8 }
		end
		along += 8
	end
end

local WIDE = LONG * FINE -- quads along one mesh
-- Every stretch is a copy of this one: a mesh whose shape can still change is charged for the most it could ever hold, and a few of
-- those are all a client may have. A copy of fixed size keeps the numbers of its points.
local spots: { number }, tints: { number }, uvs: { number } = {}, {}, {}
local function template(): EditableMesh
	local mesh = AssetService:CreateEditableMesh()
	for k = 0, WIDE do
		for r = 1, ROWS do
			table.insert(spots, mesh:AddVertex(Vector3.new(k, 0, r)))
			table.insert(tints, mesh:AddColor(WATER, 0))
			table.insert(uvs, mesh:AddUV(Vector2.zero))
		end
	end
	for k = 0, WIDE - 1 do
		for r = 1, ROWS - 1 do
			if r == ROWS - 2 then
				continue -- the sheet's edge and the wet sand start at the same place, but share nothing
			end
			local a, b = k * ROWS + r, (k + 1) * ROWS + r
			for _, t in { { a, b, a + 1 }, { b, b + 1, a + 1 } } do
				local face = mesh:AddTriangle(spots[t[1]], spots[t[2]], spots[t[3]])
				mesh:SetFaceColors(face, { tints[t[1]], tints[t[2]], tints[t[3]] })
				mesh:SetFaceUVs(face, { uvs[t[1]], uvs[t[2]], uvs[t[3]] })
			end
		end
	end
	return mesh
end

local function build(first: number, from: EditableMesh, image: EditableImage): Stretch
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local mine = table.move(columns, first, first + WIDE, 1, {})
	for _, c in mine do
		for _, d in { SEA[1], 15 } do
			local p = Vector3.new(c.x + c.nx * d, 0, c.z + c.nz * d)
			low, high = low:Min(p - Vector3.new(0, 3, 0)), high:Max(p + Vector3.new(0, 5, 0))
		end
	end
	local middle = (low + high) / 2
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromObject(from), { FixedSize = true })
	local i = 0
	for k, c in mine do
		for r = 1, ROWS do -- to begin with it fills its whole box, so it is never taken for out of sight later
			i += 1
			local d = SEA[1] + (15 - SEA[1]) * (r - 1) / (ROWS - 1)
			mesh:SetPosition(spots[i], Vector3.new(c.x + c.nx * d, if (k + r) % 2 == 0 then low.Y else high.Y, c.z + c.nz * d) - middle)
		end
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = "Surf", true, false, false, false, false
	part.Material, part.Color, part.Transparency, part.DoubleSided = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), 0.02, true -- at 0 its colours' alpha is ignored
	part.TextureContent = Content.fromObject(image)
	part.CFrame = CFrame.new(middle)
	return { part = part, mesh = mesh, middle = middle, columns = mine, due = 0 }
end

local function move(s: Stretch, now: number, solid: Vector2)
	local mesh, middle = s.mesh, s.middle
	local i = 0
	for _, c in s.columns do
		local w = Surf.wave(now, c.along)
		local u = c.along / TILE
		local function put(d: number, y: number, color: Color3, alpha: number, uv: Vector2)
			i += 1
			mesh:SetPosition(spots[i], Vector3.new(c.x + c.nx * d - middle.X, y - middle.Y, c.z + c.nz * d - middle.Z))
			mesh:SetColor(tints[i], color)
			mesh:SetColorAlpha(tints[i], alpha)
			mesh:SetUV(uvs[i], uv)
		end
		for _, d in SEA do
			local tall, white = Surf.sea(w, d), Surf.white(w, d)
			local far = math.clamp((d - SEA[1]) / 6, 0, 1)
			put(d, OVER + tall, WATER:Lerp(CREST, math.clamp(tall / Surf.HEIGHT, 0, 1)):Lerp(FOAM, white), far * math.max(math.clamp(tall * 1.3, 0, 0.85), white), Vector2.new(u, (d - w.crest * 0.5) / TILE))
		end
		for _, back in SHEET do
			local d = math.max(SEA[#SEA], w.edge - back)
			local tall, sand = Surf.sea(w, d), Surf.sand(c.shore, d)
			local rim = math.exp(-back / 1.1) -- the line of foam it pushes ahead of it
			local white = math.clamp(math.max(Surf.white(w, d), w.wash * (0.35 + 0.65 * math.exp(-back / 6)), rim * (0.45 + 0.55 * w.wash)), 0, 1)
			local over = 0.14 + (OVER - 0.14) * math.clamp(-d / 4, 0, 1)
			local y = math.max(over, sand + 0.14 + 0.02 * math.min(back, 8)) + tall
			put(d, y, WATER:Lerp(FOAM, white), if back == 0 then 0.25 else 0.6 + 0.4 * white, Vector2.new(u, (d - w.edge * 0.75) / TILE))
		end
		put(w.edge, math.max(0.1, Surf.sand(c.shore, w.edge) + 0.12), WET, 0.62 * w.damp, solid)
		put(w.wet, math.max(0.1, Surf.sand(c.shore, w.wet) + 0.12), WET, 0, solid)
	end
end

-- ===== its sound: from the nearest bit of shore, up as a wave breaks there and down as it drains
local function noise()
	local from = Instance.new("Part")
	from.Name, from.Size, from.Transparency = "SurfSound", Vector3.one, 1
	from.Anchored, from.CanCollide, from.CanQuery, from.CanTouch, from.Parent = true, false, false, false, Workspace
	local clip = Instance.new("Sound")
	clip.Name, clip.SoundId, clip.Looped = "Surf", "rbxassetid://9126201834", true -- Waves Long Rolling In Constantly Heavy Surf 4, Pro Sound Effects
	local playing = GameAudio.play(clip, { at = from, bus = "Environmental", volume = 0 }) :: AudioPlayer?
	while playing and playing.Parent do
		local want = 0
		if not player:GetAttribute("Aboard") then
			local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
			local near, best = columns[1], math.huge
			for i = 1, #columns, 3 do
				local c = columns[i]
				local far = (c.x - eye.X) ^ 2 + (c.z - eye.Z) ^ 2
				if far < best then
					near, best = c, far
				end
			end
			from.Position = Vector3.new(near.x, 1, near.z)
			local w = Surf.wave(Workspace:GetServerTimeNow() % 86400, near.along)
			want = LOUD * (0.5 + 0.5 * math.max(w.foam, w.wash))
		end
		playing.Volume += (want - playing.Volume) * 0.35
		task.wait(0.15)
	end
end

-- ===== every frame: the stretch that has waited longest for its turn
task.spawn(function()
	local ok, image, solid = pcall(foam)
	if not ok then
		warn(`No waves: {image}`)
		return
	end
	local stretches: { Stretch } = {}
	local folder = Instance.new("Folder")
	folder.Name = "Surf"
	local drawn, from = pcall(template)
	for first = 1, #columns - WIDE, WIDE do
		local made, s = false, from :: any
		if drawn then
			made, s = pcall(build, first, from, image)
		end
		if not made then
			warn(`No waves: {s}`)
			folder:Destroy()
			return
		end
		s.part.Parent = folder
		table.insert(stretches, s)
		task.wait()
	end
	if drawn then
		from:Destroy()
	end
	folder.Parent = Workspace
	task.spawn(noise)
	RunService.PreRender:Connect(function()
		if player:GetAttribute("Aboard") then
			return
		end
		local eye, clock, now = (Workspace.CurrentCamera :: Camera).CFrame.Position, os.clock(), Workspace:GetServerTimeNow() % 86400
		local look = (Workspace.CurrentCamera :: Camera).CFrame.LookVector
		local next: Stretch?, late, away = nil, 0, 0
		for _, s in stretches do -- one a frame, so it never costs more than that; nothing behind you
			if clock - s.due > late then
				local half = s.part.Size / 2
				local off = s.middle - eye
				local far = (off - off:Max(-half):Min(half)).Magnitude
				if far < FAR and off:Dot(look) > -half.Magnitude then
					next, late, away = s, clock - s.due, far
				end
			end
		end
		if next then
			next.due = clock + (if away < NEAR then 1 / 31 elseif away < MIDDLE then 1 / 15 else 1 / 7)
			move(next, now, solid)
		end
	end)
end)
