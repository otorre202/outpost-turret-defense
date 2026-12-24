--!strict
-- The turret bay behind the Turret Workshop's open door. Each turret stands on its own stand, and in front of it a small hologram of
-- the beach shows what it does. Everything is a function of the clock, so nothing has to be cleaned up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cine = require(Shared:WaitForChild("Rules"):WaitForChild("Cine"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local TurretRules = require(Shared.Rules:WaitForChild("TurretRules"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local Shield = require(script.Parent:WaitForChild("Shield"))

local Plan = require(Shared:WaitForChild("Rules"):WaitForChild("BayPlan"))
local TurretBay = {}
local V = Vector3.new
local CYAN, RED, FLAME, WHITE = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 70, 58), Color3.fromRGB(255, 150, 70), Color3.fromRGB(225, 236, 242)
local FIGURE_CYAN, FIGURE_RED = Color3.fromRGB(110, 226, 250), Color3.fromRGB(255, 84, 66) -- small figures: plain and lit, a glow eats their shape
local OUT = CFrame.Angles(0, -math.pi / 2, 0) -- the drawings face +Z; the bay looks to -X, at the door
local MINI, BEACH = 0.2, 0.44

type Ship = { room: Model, origin: CFrame, steps: { (number, number) -> () }, collar: (CFrame, number) -> (), word: (Instance, string, UDim2, number, Color3) -> TextLabel }

function TurretBay.build(ship: Ship)
	local holos = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("TurretHolos", 20)
	if not holos then
		return
	end
	local O, room = ship.origin, ship.room

	-- ===== pieces =====
	type Piece = { part: BasePart, rel: CFrame, clear: number }
	local function dress(p: BasePart, material: Enum.Material, color: Color3, clear: number)
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Transparency, p.Parent = material, color, clear, room
	end
	local function holo(name: string, scale: number, material: Enum.Material, color: Color3, clear: number): Piece
		local p = (holos :: any)[name]:Clone() :: BasePart
		local rel = p.PivotOffset:Inverse()
		p.Size *= scale
		dress(p, material, color, clear)
		return { part = p, rel = rel.Rotation + rel.Position * scale, clear = clear }
	end
	-- show: 1 there, 0 gone
	local function put(piece: Piece, at: CFrame, show: number?)
		local v = show or 1
		piece.part.CFrame = O * at * piece.rel
		piece.part.Transparency = 1 - (1 - piece.clear) * v
	end
	local function ball(color: Color3, size: number): BasePart
		local p = Instance.new("Part")
		p.Shape, p.Size = Enum.PartType.Ball, Vector3.one * size
		dress(p, Enum.Material.Neon, color, 0)
		return p
	end
	local function glow(at: Vector3, color: Color3, range: number, brightness: number)
		local p, l = Instance.new("Part"), Instance.new("PointLight")
		p.Size, p.CFrame = Vector3.one * 0.2, O * CFrame.new(at)
		dress(p, Enum.Material.SmoothPlastic, color, 1)
		l.Color, l.Range, l.Brightness, l.Parent = color, range, brightness, p
	end
	-- a line of light between two points
	local function line(color: Color3, width: number, clear: number): (Vector3, Vector3, number) -> ()
		local p, a, b, beam = Instance.new("Part"), Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		p.Size = Vector3.one * 0.1
		dress(p, Enum.Material.SmoothPlastic, color, 1)
		p.CFrame, a.Parent, b.Parent = O, p, p
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.LightEmission, beam.LightInfluence = a, b, true, 1, 0
		beam.Color, beam.Width0, beam.Width1, beam.Transparency, beam.Parent = ColorSequence.new(color), width, width, NumberSequence.new(clear), p
		return function(from, to, show)
			a.Position, b.Position, beam.Enabled = from, to, show > 0.02
			if show > 0.02 then
				beam.Width0, beam.Width1 = width * show, width * show
			end
		end
	end
	-- a flash that opens and fades; u 0 to 1
	local function burst(color: Color3, size: number): (Vector3, number) -> ()
		local core, shell = ball(WHITE, 0.1), ball(color, 0.1)
		shell.Material = Enum.Material.ForceField
		return function(at, u)
			local on = u > 0 and u < 1
			core.Transparency, shell.Transparency = if on then u else 1, if on then u * 0.7 else 1
			if on then
				core.Size, shell.Size = Vector3.one * size * (0.25 + 0.3 * u), Vector3.one * size * (0.3 + 0.7 * math.sqrt(u))
				core.CFrame, shell.CFrame = O * CFrame.new(at), O * CFrame.new(at)
			end
		end
	end

	local function label(index: number, name: string, does: string)
		local station = Plan.stations[index]
		glow(station.stand * V(-3.3,5.85,0), Color3.fromRGB(238,224,196), 9, 1.65)
		local plate = Instance.new("Part")
		plate.Size, plate.CFrame = V(6.3, 2, 0.05), O * Plan.stations[index].stand * CFrame.new(-1, 8.35, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-6), 0, 0)
		dress(plate, Enum.Material.SmoothPlastic, CYAN, 1)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.Parent = Enum.NormalId.Front, 0, 1.5, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60, plate
		for i, row in { { name, 46, CYAN }, { does, 27, WHITE }, { "READY", 26, CYAN } } do
			local w = ship.word(gui, row[1] :: string, UDim2.fromOffset(0, ({ 0, 54, 90 })[i]), row[2] :: number, row[3] :: Color3)
			w.TextXAlignment = Enum.TextXAlignment.Center
		end
	end

	-- a small round of beach, waist high; returns its middle
	local function beach(index: number): CFrame
		local demo = Plan.stations[index].demo
		ship.collar(CFrame.new(demo), 0.4)
		local at = CFrame.new(demo + V(0,2.7,0))
		put(holo("Holo_Ground", BEACH, Enum.Material.SmoothPlastic, Color3.fromRGB(16, 62, 78), 0.25), at * OUT)
		put(holo("Holo_Ground", BEACH * 1.01, Enum.Material.ForceField, CYAN, 0), at * OUT)
		for i = 1, 3 do -- the light that carries it, faint and nested so it has no edge
			local shine = line(CYAN, 0.9 * i, 0.93)
			shine(demo + V(0, 0.5, 0), demo + V(0, 2.6, 0), 1)
		end
		glow(demo + V(0, 5.6, 0), Color3.fromRGB(220, 240, 255), 6, 1.25)
		glow(demo + V(0, 1.6, 0), CYAN, 5, 0.55)
		return at * CFrame.new(0, 0.06, 0)
	end
	-- a spot on a beach: bearing in degrees from the door side, studs out, studs up
	local function spot(at: CFrame, bearing: number, away: number, up: number?): Vector3
		local a = math.rad(bearing)
		return (at * V(-math.cos(a) * away, up or 0, math.sin(a) * away))
	end
	local function squad(n: number): { Piece }
		local list = {}
		for i = 1, n do
			list[i] = holo("Holo_Trooper", MINI, Enum.Material.SmoothPlastic, FIGURE_RED, 0)
		end
		return list
	end
	-- a trooper at `from` who faces `to`, bobbing as he walks; fall 0 to 1 tips him over
	local function march(p: Piece, from: Vector3, to: Vector3, t: number, show: number, fall: number)
		local flat = V(to.X, from.Y, to.Z)
		put(p, CFrame.lookAt(from, flat) * CFrame.new(0, 0.03 * math.abs(math.sin(t * 9)) * (1 - fall), 0) * CFrame.Angles(math.rad(80 * fall), math.pi, 0), show)
	end

	-- ===== 1: the MG-02, twin plasma machine gun. Sweeps, stops on a trooper, shoots =====
	do
		local index = 2
		local mount = Plan.stations[index].stand
		ship.collar(mount, 0.54)
		label(index, "TWIN PLASMA MG", "Sweeps its side and shoots troopers")
		local full = TurretLook.build("MG", 0.8) -- its feet stay off the next stand
		full.model.Parent = room
		local stand = O * mount * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.pi / 2, 0)

		local at = beach(index)
		local small = TurretLook.build("MG", MINI)
		for _, p in small.parts do
			p:ClearAllChildren()
			dress(p, Enum.Material.SmoothPlastic, FIGURE_CYAN, 0)
		end
		local men = squad(3)
		local ray = line(CYAN, 0.05, 0.35)
		local edge = line(CYAN, 0.03, 0.75)
		local bolts, hit = { line(WHITE, 0.09, 0), line(WHITE, 0.09, 0) }, burst(CYAN, 0.7)
		local ROUND = 4.6 -- seconds a trooper: look for him, find him, shoot him
		local BEAR = { -38, 27, -8, 44, -26, 12 }
		table.insert(ship.steps, function(t)
			TurretLook.pose(full, stand, 1, 34 * math.sin(t * 0.45), -3, { 0, 0 })
			local n, r = math.floor(t / ROUND), t % ROUND
			local function bearing(i: number): number
				return BEAR[i % #BEAR + 1]
			end
			local was, now = bearing(n - 1), bearing(n)
			local far = if now > was then -52 else 52 -- out to the other edge first, as a sweep does
			local yaw = was + (far - was) * Cine.smooth(0.3, 1.5, r) + (now - far) * Cine.smooth(1.5, 2.9, r)
			local firing = r > 3 and r < 3.8
			local kicks = { 0, 0 }
			for i = 1, 2 do
				local beat = ((r - 3) / 0.2 + i) % 2
				if firing and beat < 1 then
					kicks[i] = 0.1 * (1 - beat)
				end
			end
			local pivot = TurretLook.pose(small, O * at * CFrame.Angles(0, math.pi / 2, 0), 1, yaw, -2, kicks)
			local eye = O:PointToObjectSpace(pivot.Position)
			ray(eye, spot(at, yaw, 2.05, 0.35), if firing then 0 else 1)
			edge(eye, spot(at, yaw + (if now > far then -9 else 9), 2.05, 0.35), if firing then 0 else 1)
			for i, man in men do -- the next two are already on their way
				local k = n + (i - 1 - n) % 3
				local mine = k == n
				local age = r + (n - k) * ROUND + 2 * ROUND
				local out = 2.12 - 0.075 * age
				local from = spot(at, bearing(k), out)
				local fall = if mine then Cine.smooth(3.55, 3.95, r) else 0
				march(man, from, eye, t + i, Cine.smooth(0, 0.5, age) * (1 - (if mine then Cine.smooth(4, 4.5, r) else 0)), fall)
				if mine then
					local chest = from + V(0, 0.6, 0)
					for g = 1, 2 do
						local beat = ((r - 3) / 0.2 + g) % 2
						local a = eye:Lerp(chest, math.clamp(beat, 0, 1))
						bolts[g](a, a:Lerp(chest, 0.35), if firing and beat < 1 then 1 else 0)
					end
					hit(chest, (r - 3.45) / 0.5)
				end
			end
		end)
	end

	-- ===== 2: the MT-03 mortar. You mark a spot from above, the round comes down on it =====
	do
		local index = 1
		local mount = Plan.stations[index].stand
		ship.collar(mount, 0.54)
		label(index, "PLASMA MORTAR", "You pick where each round lands")
		local full = TurretLook.build("Mortar", 0.8)
		full.model.Parent = room
		local stand = O * mount * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.pi / 2, 0)

		local at = beach(index)
		local small = TurretLook.build("Mortar", MINI)
		for _, p in small.parts do
			p:ClearAllChildren()
			dress(p, Enum.Material.SmoothPlastic, FIGURE_CYAN, 0)
		end
		local pad = Instance.new("Part")
		pad.Size = Vector3.one * 0.1
		dress(pad, Enum.Material.SmoothPlastic, CYAN, 1)
		local mark = Ring.new(pad, 0.06, WHITE, 0.06)
		local men, shell, blast, puff = squad(3), ball(WHITE, 0.16), burst(FLAME, 1.5), burst(CYAN, 0.5)
		local tail = line(CYAN, 0.08, 0.3)
		local ROUND, FIRE, FLY = 6, 3, 1.15
		table.insert(ship.steps, function(t)
			local n, r = math.floor(t / ROUND), t % ROUND
			local aim = -50 + (n * 67) % 100
			local before = -50 + ((n - 1) * 67) % 100
			local yaw = before + (aim - before) * Cine.smooth(1.6, 2.7, r)
			local kick = if r > FIRE then math.exp(-(r - FIRE) * 7) else 0
			TurretLook.pose(full, stand, 1, yaw, 57, { 0.9 * kick })
			TurretLook.pose(small, O * at * CFrame.Angles(0, math.pi / 2, 0), 1, yaw, 57, { 0.18 * kick })
			local land = FIRE + FLY
			local out = 2.15 - 0.3 * math.min(r, land)
			local mid = spot(at, aim, out)
			for i, man in men do
				local from = mid + V(0.16 * (i % 2), 0, 0.3 * (i - 2))
				march(man, from, at.Position, t + i * 0.4, Cine.smooth(0, 0.6, r) * (1 - Cine.smooth(land + 0.5, land + 1, r)), Cine.smooth(land, land + 0.3, r))
			end
			local target = spot(at, aim, 2.15 - 0.3 * land, 0.15)
			local chosen = Cine.smooth(1.4, 2.4, r) -- the mark slides over to them, then waits for the round
			pad.CFrame = O * CFrame.new(spot(at, before, 0.9, 0.1):Lerp(target, chosen))
			mark.move(0.42 - 0.1 * chosen)
			mark.fade(if r > 0.9 and r < land then 0.95 else 0)
			local muzzle = spot(at, aim, 0.42, 1.25)
			local function flight(u: number): Vector3
				return muzzle:Lerp(target, u) + V(0, 1.6 * 4 * u * (1 - u) * 0.6, 0)
			end
			local u = (r - FIRE) / FLY
			local flying = u > 0 and u < 1
			shell.Transparency = if flying then 0 else 1
			if flying then
				shell.CFrame = O * CFrame.new(flight(u))
			end
			tail(flight(math.clamp(u - 0.09, 0, 1)), flight(math.clamp(u, 0, 1)), if flying then 1 else 0)
			puff(muzzle, (r - FIRE) / 0.35)
			blast(target, (r - land) / 0.7)
		end)
	end

	-- ===== 3: the FF-04 Breakwater. Bolts die on its dome, and who walks in burns =====
	do
		local index = 3
		local mount = Plan.stations[index].stand
		ship.collar(mount, 0.54)
		label(index, "FORCE FIELD", "Stops their fire, burns who walks in")
		local full = TurretLook.build("Shield", 0.8)
		full.model.Parent = room
		TurretLook.pose(full, O * mount * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.pi / 2, 0), 1, 0, 0, { 0, 0 })
		local arcs = Shield.arcs(full)

		local at = beach(index)
		local small = TurretLook.build("Shield", MINI)
		for _, p in small.parts do
			p:ClearAllChildren()
			dress(p, Enum.Material.SmoothPlastic, FIGURE_CYAN, 0)
		end
		TurretLook.pose(small, O * at * CFrame.Angles(0, math.pi / 2, 0), 1, 0, 0, { 0, 0 })
		local R = 1.45
		local dome = Shield.shell(true)
		dome.Size, dome.CFrame, dome.Parent = V(2 * R, R, 2 * R), O * at * CFrame.new(0, R / 2, 0), room
		local men = squad(3)
		local shots = { line(FIGURE_RED, 0.07, 0), line(FIGURE_RED, 0.07, 0) }
		local fizz = { burst(CYAN, 0.5), burst(CYAN, 0.5) }
		local BEAR, ROUND = { -44, 38 }, 6
		table.insert(ship.steps, function(t)
			arcs(true)
			local r = t % ROUND
			for i, bearing in BEAR do -- two shoot at it in turns
				local from, chest = spot(at, bearing, 2.1), spot(at, bearing, 2, 0.45)
				march(men[i], from, at.Position, 0, 1, 0)
				local stop = spot(at, bearing, R * 0.955, 0.43)
				local beat = (t + i * 0.55) % 1.1
				local u = beat / 0.22
				shots[i](chest:Lerp(stop, math.clamp(u - 0.35, 0, 1)), chest:Lerp(stop, math.clamp(u, 0, 1)), if u < 1.35 then 1 else 0)
				fizz[i](stop, (beat - 0.2) / 0.45)
			end
			local out = 2.1 - 0.42 * math.min(r, 3.4) -- the third walks in
			march(men[3], spot(at, -4, out), at.Position, t, Cine.smooth(0, 0.5, r) * (1 - Cine.smooth(4.4, 5, r)), Cine.smooth(3.4, 3.8, r))
		end)
	end

	-- ===== 4: the SAM Site. Follows an aircraft round and brings it down =====
	do
		local index = 4
		local mount = Plan.stations[index].stand
		ship.collar(mount, 0.54)
		label(index, "SAM SITE", "Brings down aircraft")
		local full = TurretLook.build("Sam", 0.8)
		full.model.Parent = room
		local stand = O * mount * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.pi / 2, 0)

		local at = beach(index)
		local small = TurretLook.build("Sam", MINI)
		for _, p in small.parts do
			p:ClearAllChildren()
			dress(p, Enum.Material.SmoothPlastic, FIGURE_CYAN, 0)
		end
		local facing = at * CFrame.Angles(0, math.pi / 2, 0)
		local craft = holo("Holo_Dropship", MINI * 1.15, Enum.Material.SmoothPlastic, FIGURE_RED, 0)
		local lock, trail, smoke = line(CYAN, 0.03, 0.4), { line(FLAME, 0.1, 0.1), line(FLAME, 0.1, 0.1) }, line(FLAME, 0.16, 0.55)
		local boom, crash = burst(FLAME, 1.1), burst(FLAME, 1.4)
		local ROUND, FIRE, FLY, DROP = 7.5, 3.6, 1.1, 1.1
		local MOUNT = at * (TurretLook.SAM * MINI)
		table.insert(ship.steps, function(t)
			local r = t % ROUND
			local side = if math.floor(t / ROUND) % 2 == 0 then 1 else -1
			-- in from one edge, round the front; after the hit it goes on falling the way it flew
			local function path(s: number): Vector3
				return spot(at, side * (-105 + 34 * s), 1.75, 1.75 + 0.08 * math.sin(s * 2))
			end
			local hitAt = FIRE + FLY
			local down = math.clamp((r - hitAt) / DROP, 0, 1)
			local here = path(math.min(r, hitAt + (r - hitAt) * 0.6)) - V(0, (1.65 * down * down), 0)
			local ahead = path(math.min(r, hitAt + DROP) + 0.05) - path(math.min(r, hitAt + DROP) - 0.05)
			local show = Cine.smooth(0, 0.7, r) * (1 - Cine.smooth(hitAt + DROP, hitAt + DROP + 0.15, r))
			put(craft, CFrame.lookAt(here, here + ahead) * CFrame.Angles(math.rad(-50 * down), math.pi, math.rad(-side * 14 + 150 * down * side)), show)
			smoke(here, path(math.max(0, r - 0.35)) - V(0, 1.65 * math.max(0, down - 0.3) ^ 2, 0), if down > 0 and down < 1 then 1 else 0)
			-- the box follows it, and goes back to rest once it is down
			local bearing, away = TurretRules.bearing(facing, here)
			local track = Cine.smooth(0.6, 1.8, r) * (1 - Cine.smooth(hitAt + 0.5, hitAt + 1.6, r))
			local yaw = bearing * track
			local pitch = SamRules.IDLE + (math.clamp(math.deg(math.atan2(here.Y - MOUNT.Y, away)), SamRules.LOW, SamRules.HIGH) - SamRules.IDLE) * track
			local function kick(i: number): number
				local since = r - FIRE - (i - 1) * 0.16
				return if since > 0 then math.exp(-since * 6) else 0
			end
			TurretLook.pose(small, O * facing, 1, yaw, pitch, { 0.1 * kick(1), 0.1 * kick(2), 0, 0 })
			TurretLook.pose(full, stand, 1, yaw, pitch, { 0.4 * kick(1), 0.4 * kick(2), 0, 0 })
			lock(MOUNT, here, if r > 1.6 and r < FIRE then (if t % 0.24 < 0.14 then 1 else 0) else 0)
			for i, fire in trail do -- two missiles, a breath apart
				local u = (r - FIRE - (i - 1) * 0.16) / (FLY - (i - 1) * 0.16)
				local meet = path(hitAt)
				local function flight(v: number): Vector3
					local w = math.clamp(v, 0, 1)
					return MOUNT:Lerp(meet, w * w * 0.6 + w * 0.4) + V(0, 0.5 * math.sin(math.pi * w), 0) + ahead.Unit * (if i == 1 then 0.25 else -0.25) * math.sin(math.pi * w)
				end
				fire(flight(u - 0.22), flight(u), if u > 0 and u < 1 then 1 else 0)
			end
			boom(path(hitAt), (r - hitAt) / 0.5)
			crash(here, (r - hitAt - DROP) / 0.8)
		end)
	end

	-- nobody sees it from the beach: ShipLife only runs these aboard. In the hall it rests until you come near
	local all = {}
	for i = #ship.steps - 3, #ship.steps do
		table.insert(all, ship.steps[i])
	end
	for _ = 1, 4 do
		table.remove(ship.steps)
	end
	local door = O * V(28, 5, 8)
	table.insert(ship.steps, function(t, dt)
		local camera = Workspace.CurrentCamera
		if camera and Players.LocalPlayer and (camera.CFrame.Position - door).Magnitude < 36 then
			for _, step in all do
				step(t, dt)
			end
		end
	end)
end

return TurretBay
