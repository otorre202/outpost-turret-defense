--!strict
-- The Long Watch at work: deck crew, live screens, guns in the racks, the landing zone as a hologram, warning beacons,
-- steam, and the battle flashing on the planet below. All of it on this client only, inside the ship's model, so it
-- comes and goes with the ship (ShipLight). Everything is made from models the game already has.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Rules = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules")
local Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local Plan = require(Rules:WaitForChild("BayPlan"))
local Arsenal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Arsenal"))
local GunRules = require(Rules:WaitForChild("GunRules"))
local Dressing = require(script.Parent:WaitForChild("BayDressing"))
local Crew = require(Rules:WaitForChild("Crew"))
local DropActor = require(Rules:WaitForChild("DropActor"))
local Loader = require(Rules:WaitForChild("Loader"))
local Dummy = require(script.Parent:WaitForChild("Dummy"))
local CinematicAssets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CinematicAssets"))
local PlanetLayers = require(script.Parent:WaitForChild("PlanetLayers"))
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))
local ArmoryHall = require(script.Parent:WaitForChild("ArmoryHall"))
local HonorHall = require(script.Parent:WaitForChild("HonorHall"))
local TurretBay = require(script.Parent:WaitForChild("TurretBay"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio")) :: any
local player = Players.LocalPlayer
local function roomSound(name: string, at: Instance | Vector3)
	if player:GetAttribute("Aboard") and not player:GetAttribute("Dropping") then
		SoundRecipes.play(name, at)
	end
end
-- She hums around you for as long as you are aboard.
local hum: SoundRecipes.Handle? = nil
local function around()
	local here = player:GetAttribute("Aboard") == true and not player:GetAttribute("Dropping")
	if here and not hum then
		hum = SoundRecipes.play("ShipRoom", nil, 1, 2)
	elseif not here and hum then
		SoundRecipes.fade(hum, 1)
		hum = nil
	end
end
local V = Vector3.new
local CYAN, AMBER = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local INK = Color3.fromRGB(6, 20, 28)

local ship = Workspace:WaitForChild("LongWatch", 60) :: Model?
if not ship or not ship:GetAttribute("OwnLight") then
	return
end
while not ship:GetAttribute("BayDressed") do -- the server fits the two side rooms first (BayPlan)
	task.wait()
end
local O = ship:GetPivot()
local SPIN, LEAN = 1.1, math.rad(38) -- the planet in the window: degrees a second, and how far its axis leans off our line of sight (more would show that it is half a ball)
local room = Instance.new("Model")
room.Name = "ShipLife"
type Step = (t: number, dt: number) -> ()
local steps: { Step } = {}
local rng = Random.new()

local function prop(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
end
local function point(at: Vector3): BasePart
	local p = Instance.new("Part")
	prop(p)
	p.Transparency, p.Size, p.CFrame, p.Parent = 1, V(0.2, 0.2, 0.2), O * CFrame.new(at), room
	return p
end
local function find(group: string, name: string): BasePart?
	local g = (ship :: Model):FindFirstChild(group)
	return g and g:FindFirstChild(name) :: BasePart?
end

-- ===== guns in the racks, one on the bench =====
local function rack()
	local tool = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild("PlasmaMG")
	local pivot = (tool :: Tool):GetPivot()
	local function gun(at: CFrame)
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local p = d:Clone()
				for _, c in p:GetDescendants() do
					if not c:IsA("SurfaceAppearance") then
						c:Destroy()
					end
				end
				prop(p)
				p.CFrame, p.Parent = O * at * pivot:ToObjectSpace(d.CFrame), room
			end
		end
	end
	gun(CFrame.new(-29.15, 6.15, -3.4))
	gun(CFrame.new(27.6, 4.32, -9.7) * CFrame.Angles(0, math.rad(8), math.rad(88))) -- on its side, being worked on
end

-- ===== crew =====
type Hand = { root: BasePart, joints: { [string]: AnimationConstraint }, look: number }
local function hand(vest: Color3, pack: boolean): Hand?
	local d = Dummy.new(room, pack)
	if not d then
		return nil
	end
	d.model.Name = "Crew"
	for _, name in { "Suit_UpperTorso", "Suit_LowerTorso" } do -- the vest says what the job is, as on a carrier deck
		local part = d.model:FindFirstChild(name)
		local paint = part and part:FindFirstChildOfClass("SurfaceAppearance")
		if paint then
			paint.Color = vest
		end
	end
	return { root = d.root, joints = d.joints, look = 0 }
end

-- Puts him at `at` (floor level) in `pose`; `notice` 0 to 1 is how much his head follows you.
local function pose(h: Hand, at: CFrame, p: Crew.Pose, notice: number, dt: number)
	local want = 0
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if head and notice > 0 then
		local to = (O * at):PointToObjectSpace(head.Position)
		if V(to.X, 0, to.Z).Magnitude < 16 then
			local yaw = math.deg(math.atan2(-to.X, -to.Z))
			want = if math.abs(yaw) < 100 then math.clamp(yaw, -58, 58) * notice else 0
		end
	end
	h.look += (want - h.look) * math.min(1, dt * 4)
	h.root.CFrame = O * at * CFrame.new(0, DropActor.reach(p), 0)
	Dummy.pose(h.joints, p, h.look)
end

local function crew()
	-- the weaponsmith, over the gun on the bench
	local smith = hand(Color3.fromRGB(176, 128, 88), false)
	local lights = (ship :: Model):FindFirstChild("Lights")
	local weld = lights and lights:FindFirstChild("Weld") :: BasePart?
	local sparks = weld and weld:FindFirstChildOfClass("ParticleEmitter")
	local arc = Instance.new("PointLight")
	arc.Color, arc.Range, arc.Brightness, arc.Parent = Color3.fromRGB(170, 215, 255), 13, 0, weld
	if weld then
		weld.CFrame = O * CFrame.new(27.4, 4.6, -9.9)
	end
	local burning = false
	table.insert(steps, function(t, dt)
		if smith then
			pose(smith, CFrame.new(25.35, 0, -10.1) * CFrame.Angles(0, -math.pi / 2, 0), Crew.weld(t), if Crew.welding(t) then 0 else 1, dt)
		end
		local on = Crew.welding(t)
		if on ~= burning then
			burning = on
			if on and weld then
				roomSound("Weld", weld)
			end
		end
		if sparks then
			sparks.Rate = if on then 55 else 0
		end
		arc.Brightness = if on then rng:NextNumber(2, 7) else 0
	end)

	-- a technician on the left console
	local tech = hand(Color3.fromRGB(120, 180, 205), false)
	-- the deck chief stands just outside the port pod approach
	local chief = hand(Color3.fromRGB(255, 196, 70), false)
	local calling = 0
	table.insert(steps, function(t, dt)
		if tech then
			pose(tech, CFrame.new(-23.6, 0, -23.4) * CFrame.Angles(0, math.pi / 2, 0), Crew.type(t), 0, dt)
		end
		if chief then
			local char = player.Character
			local near = char and (char:GetPivot().Position - O.Position).Magnitude < 40
			calling += ((if near and t % 11 < 3.4 then 1 else 0) - calling) * math.min(1, dt * 5)
			pose(chief, CFrame.new(-19.3, 0, -0.9) * CFrame.Angles(0, math.rad(207), 0), Crew.beckon(t, calling), 1, dt)
		end
	end)
end

-- ===== the loader: out of the armory with a box, back in with another, for ever (Rules/Loader) =====
local BOXES = { -- long, high, deep, against the crate on the deck; and its paint
	{ V(0.46, 0.46, 0.46), Color3.fromRGB(58, 60, 42) },
	{ V(0.38, 0.6, 0.48), Color3.fromRGB(58, 68, 80) },
	{ V(0.5, 0.36, 0.5), Color3.fromRGB(150, 92, 34) },
}
local CRATE = V(3.75, 1.95, 2.35)
type Box = { parts: { { BasePart | CFrame } }, size: Vector3 }

-- A smaller brother of the crate that stands in the armory at `from`.
local function smaller(from: CFrame, kind: number): Box
	local scale = BOXES[kind][1] :: Vector3
	local box: Box = { parts = {}, size = CRATE * scale }
	local props = (ship :: Model):FindFirstChild("Props")
	for _, src in if props then props:GetChildren() else {} do
		if src:IsA("BasePart") and (src.Position - from.Position).Magnitude < 2.2 then
			local p = src:Clone()
			prop(p)
			local rel = from:ToObjectSpace(src.CFrame)
			local s = rel:VectorToObjectSpace(scale) -- the mesh lies turned in its frame
			p.Size = src.Size * V(math.abs(s.X), math.abs(s.Y), math.abs(s.Z))
			if p.Name == "Crate_Olive" then
				p.Color = BOXES[kind][2] :: Color3
			end
			p.Parent = room
			table.insert(box.parts, { p, rel.Rotation + rel.Position * scale - V(0, CRATE.Y * scale.Y / 2, 0) }) -- about its middle
		end
	end
	return box
end

local function loader()
	local man = hand(Color3.fromRGB(150, 160, 110), true)
	if not man then
		return
	end
	local boxes = {}
	for kind = 1, Loader.KINDS do
		boxes[kind] = smaller(O * Plan.turned * CFrame.new(Plan.island) * CFrame.Angles(0, math.pi / 2, 0), kind)
	end
	local thud, stood = point(Loader.SPOTS[1]), true
	local FACE_IN = CFrame.Angles(0, math.pi / 2, 0)
	table.insert(steps, function(t, dt)
		local s = Loader.at(t)
		local p = Crew.walk(t, s.along, s.pace, s.load)
		local b = s.bend
		p.Waist += V(-25 * b, 0, 0)
		p.Neck += V(-10 * b, 0, 0)
		for side, more in { Left = 38, Right = 30 } do -- one leg takes a little more of it
			p[side .. "Hip"] += V(more * b, 0, 0)
			p[side .. "Knee"] += V(-1.55 * more * b, 0, 0)
			p[side .. "Ankle"] = (p[side .. "Ankle"] or Vector3.zero) + V(0.55 * more * b, 0, 0)
		end
		-- the boots stay where they are: the hips go back as the knees bend
		local back = 0
		for _, side in { "Left", "Right" } do
			local thigh = math.rad(p[side .. "Hip"].X)
			back += (0.834 * math.sin(thigh) + 0.758 * math.sin(thigh + math.rad(p[side .. "Knee"].X))) / 2 * (1 - s.pace)
		end
		local floor = CFrame.new(s.place) * CFrame.Angles(0, s.yaw, 0) * CFrame.new(0, 0, back)
		local root = O * floor * CFrame.new(0, DropActor.reach(p), 0)

		for kind, box in boxes do
			local at: CFrame? = nil
			for spot, k in s.pile do
				if k == kind then
					at = O * CFrame.new(Loader.SPOTS[spot]) * FACE_IN * CFrame.new(0, box.size.Y / 2, 0)
				end
			end
			if s.inHand == kind then
				local carried = root * CFrame.new(0, -0.15 + box.size.Y * 0.1, -0.95 - box.size.Z / 2)
				local spot = O * CFrame.new(Loader.SPOTS[s.spot]) * FACE_IN * CFrame.new(0, box.size.Y / 2, 0)
				local lift = 0.3 * math.sin(math.pi * s.held)
				at = spot:Lerp(carried, s.held) + V(0, lift, 0)
				if s.grip > 0 then
					for i, side in { "Left", "Right" } do
						local x = if i == 1 then -1 else 1
						local want = root:PointToObjectSpace(at * V(x * (box.size.X / 2 + 0.36), -0.08, 0.12))
						local shoulder, elbow = Loader.arm(x, p.Waist, want)
						p[side .. "Shoulder"] = p[side .. "Shoulder"]:Lerp(shoulder, s.grip)
						p[side .. "Elbow"] = p[side .. "Elbow"]:Lerp(elbow, s.grip)
					end
				end
			end
			for _, part in box.parts do
				local q = part[1] :: BasePart
				q.LocalTransparencyModifier = if at then 0 else 1
				if at then
					q.CFrame = at * (part[2] :: CFrame)
				end
			end
		end
		local standing = s.inHand == nil or s.held < 0.02
		if standing and not stood then
			thud.CFrame = O * CFrame.new(Loader.SPOTS[s.spot])
			roomSound("BoxDown", thud)
		end
		stood = standing
		pose(man, floor, p, if s.bend > 0 then 0 else 0.4, dt)
	end)
end

-- ===== screens =====
local BODY = Fonts.body(Enum.FontWeight.Bold)
local function box(parent: Instance, size: UDim2, at: UDim2, color: Color3, clear: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel, f.Size, f.Position, f.BackgroundColor3, f.BackgroundTransparency, f.Parent = 0, size, at, color, clear or 0, parent
	return f
end
local function word(parent: Instance, text: string, at: UDim2, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Text, l.FontFace, l.TextSize, l.TextColor3 = 1, text, BODY, size, color
	l.Size, l.Position, l.TextXAlignment, l.Parent = UDim2.new(1, 0, 0, size), at, Enum.TextXAlignment.Left, parent
	return l
end
type Draw = (t: number) -> ()
type Face = (parent: Frame) -> Draw

-- a sweep over the drop zone, with contacts that light up as it passes
local function radar(parent: Frame): Draw
	word(parent, "DROP ZONE", UDim2.fromOffset(8, 5), 17, CYAN)
	local dish = box(parent, UDim2.fromOffset(92, 92), UDim2.new(0.5, -46, 0.5, -36), CYAN, 0.86)
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0.5, 0), dish
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.Parent = CYAN, 2, dish
	local arm = box(dish, UDim2.fromOffset(92, 2), UDim2.new(0, 0, 0.5, -1), CYAN, 1)
	box(arm, UDim2.fromScale(0.5, 1), UDim2.fromScale(0.5, 0), CYAN)
	local contacts = {}
	for i, c in { { 30, 0.36 }, { 118, 0.3 }, { 205, 0.42 }, { 290, 0.2 } } do
		local a = math.rad(c[1])
		contacts[i] = { box(dish, UDim2.fromOffset(6, 6), UDim2.new(0.5 + math.cos(a) * c[2], -3, 0.5 + math.sin(a) * c[2], -3), Color3.fromRGB(255, 90, 74)), c[1] } :: { any }
	end
	return function(t)
		local turn = t * 80 % 360
		arm.Rotation = turn
		for _, c in contacts do
			c[1].BackgroundTransparency = math.clamp((turn - c[2]) % 360 / 260, 0, 1)
		end
	end
end
-- the two pods, ready to go
local function pods(parent: Frame): Draw
	word(parent, "PODS", UDim2.fromOffset(8, 5), 17, CYAN)
	local bars = {}
	for i = 1, 2 do
		word(parent, "0" .. i, UDim2.new(0, 10, 0, 6 + 36 * i), 20, CYAN)
		for k = 1, 8 do
			table.insert(bars, { box(parent, UDim2.fromOffset(9, 20), UDim2.new(0, 28 + 12 * k, 0, 6 + 36 * i), CYAN), k + i * 2 } :: { any })
		end
	end
	local ready = word(parent, "READY", UDim2.new(0, 10, 1, -26), 20, AMBER)
	return function(t)
		for _, b in bars do
			b[1].BackgroundTransparency = if (math.floor(t * 6) - b[2]) % 14 == 0 then 0.65 else 0.05
		end
		ready.TextTransparency = 0.25 + 0.25 * math.sin(t * 4)
	end
end
local function signal(title: string): Face
	return function(parent)
		word(parent, title, UDim2.fromOffset(8, 5), 17, CYAN)
		local bars = {}
		for i = 1, 16 do
			bars[i] = box(parent, UDim2.new(1 / 18, -2, 0, 4), UDim2.new((i + 0.5) / 18, 0, 0.62, 0), CYAN, 0.1)
			bars[i].AnchorPoint = Vector2.new(0, 0.5)
		end
		return function(t)
			for i, b in bars do
				b.Size = UDim2.new(1 / 18, -2, 0, 4 + 34 * math.abs(math.noise(i * 0.43, t * 1.6, #title)) * 2)
			end
		end
	end
end
-- your big gun's upgrades, on the weaponsmith's screen
local SHORT = { Damage = "DMG", FireRate = "RATE", Ammo = "AMMO", Reload = "LOAD", Carry = "PACK", Aim = "AIM" }
local function weapon(parent: Frame): Draw
	local title = word(parent, "", UDim2.fromOffset(8, 5), 19, CYAN)
	local rows = {}
	for i = 1, 3 do
		local name = word(parent, "", UDim2.fromOffset(8, 9 + 32 * i), 16, CYAN)
		box(parent, UDim2.new(1, -66, 0, 9), UDim2.fromOffset(56, 13 + 32 * i), CYAN, 0.8)
		rows[i] = { name = name, bar = box(parent, UDim2.new(0, 0, 0, 9), UDim2.fromOffset(56, 13 + 32 * i), AMBER) }
	end
	return function()
		local id = (player:GetAttribute("Primary") :: string?) or Arsenal.START.Primary
		title.Text = Arsenal.GUNS[id].label
		for i, row in rows do
			local stat = Arsenal.GUNS[id].lines[i] -- the sword has none
			row.name.Text = SHORT[stat] or ""
			row.bar.Size = UDim2.new(0, if stat then 6 + GunRules.level(player, id, stat) / GunRules.MAX * 84 else 0, 0, 9)
		end
	end
end
local draws: { Draw } = {}
-- faces: what each screen in the mesh shows, left to right
local function screens(part: BasePart, faces: { Face }, inset: number)
	part.Color = INK
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.ZOffset = Enum.NormalId.Front, 0, 1.6, Enum.SurfaceGuiSizingMode.PixelsPerStud, 100, 0.05
	gui.MaxDistance, gui.Name, gui.Parent = 70, "ShipLife", part
	for i, face in faces do
		local f = box(gui, UDim2.new(1 / #faces, -inset, 1, -8), UDim2.new((i - 1) / #faces, inset / 2, 0, 4), INK, 1)
		f.ClipsDescendants = true
		table.insert(draws, face(f))
	end
end
local function display()
	local wall = (ship :: Model):FindFirstChild("Bay_Viewport_BackWall")
	for _, p in if wall then wall:GetChildren() else {} do
		if p.Name == "Console_Screen_Screen" and p:IsA("BasePart") then
			if O:PointToObjectSpace(p.Position).X < 0 then
				screens(p, { radar, pods, signal("COMMS") }, 34)
			else
				screens(p, { signal("REACTOR"), radar, pods }, 34)
			end
		end
	end
	local bench = find("Weaponsmith_Bench_Right", "Screen_Face_Screen")
	if bench then
		screens(bench, { weapon, signal("PLASMA") }, 26)
	end
	local last = 0
	table.insert(steps, function(t)
		if t - last > 0.08 then -- a dozen times a second is plenty for a screen
			last = t
			for _, d in draws do
				d(t)
			end
		end
	end)
end

-- A pod collar's smaller brother, set in the deck: what every hologram stands in.
local function collar(at: CFrame, scale: number)
	local ring = find("Launch_Pits", "Release_Collar_Hull")
	for _, name in { "Release_Collar_Hull", "Release_Collar_Plate", "Release_Collar_Dark" } do
		local src = find("Launch_Pits", name)
		if ring and src and (src.Position - ring.Position).Magnitude < 4 then
			local p = src:Clone()
			prop(p)
			local rel = ring.CFrame:ToObjectSpace(src.CFrame)
			p.Size *= scale
			p.CFrame, p.Parent = O * at * CFrame.new(0, 0.3, 0) * (rel.Rotation + rel.Position * scale), room
		end
	end
end

-- ===== the landing zone, as a hologram =====
local function hologram()
	local ring = find("Launch_Pits", "Release_Collar_Hull")
	local planet = find("Backdrop", "Planet")
	if not (ring and planet and planet:IsA("MeshPart")) then
		return
	end
	local at = CFrame.new(Plan.map)
	collar(at, 0.39)
	local halo = find("Emissive_Trim", "Emissive_Collar_Cyan")
	local rings: { BasePart } = {}
	if halo then
		for i, size in { 0.34, 0.43 } do
			local p = halo:Clone()
			prop(p)
			p.Size = V(halo.Size.X * size, halo.Size.Y * 0.35, halo.Size.Z * size)
			p.CFrame, p.Parent = O * at * CFrame.new(0, if i == 1 then 2.56 else 5, 0), room
			rings[i] = p
		end
	end
	local globe = planet:Clone() :: MeshPart
	for _, c in globe:GetChildren() do
		c:Destroy()
	end
	prop(globe)
	globe.Material, globe.Color, globe.Transparency, globe.Size = Enum.Material.ForceField, CYAN, 0, V(1, 1, 1) * 3.7
	globe.Parent = room
	local core = globe:Clone() -- ForceField pulses its picture away: a steady planet inside keeps it from looking empty
	core.Material, core.Transparency, core.Size, core.Parent = Enum.Material.SmoothPlastic, 0.45, globe.Size * 0.97, room
	local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
	local stand = point((at * CFrame.new(0, 2.5, 0)).Position)
	foot.Parent, top.Position, top.Parent = stand, V(0, 2.5, 0), stand
	for i = 1, 4 do -- nested, each faint, so it has no edge
		local shaft = Instance.new("Beam")
		shaft.Attachment0, shaft.Attachment1, shaft.FaceCamera, shaft.LightEmission, shaft.LightInfluence = foot, top, true, 1, 0
		shaft.Width0, shaft.Width1, shaft.Color = 0.55 * i, 0.8 * i, ColorSequence.new(CYAN)
		shaft.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.94), NumberSequenceKeypoint.new(0.6, 0.965), NumberSequenceKeypoint.new(1, 1) })
		shaft.Parent = stand
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Parent = CYAN, 15, 1.6, point((at * CFrame.new(0, 4, 0)).Position)
	local plate = point((at * CFrame.new(0, 8.5, 0)).Position)
	plate.Size = V(6, 1.5, 0.05)
	plate.CFrame = O * at * CFrame.new(0, 8.6, 0) * CFrame.Angles(0, math.rad(180 - 18), 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.Parent = Enum.NormalId.Front, 0, 1.6, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60, plate
	local title = word(gui, "LANDING ZONE", UDim2.new(), 44, CYAN)
	title.TextXAlignment = Enum.TextXAlignment.Center
	local line = word(gui, "ENEMY HELD", UDim2.fromOffset(0, 50), 28, Color3.fromRGB(255, 100, 84))
	line.TextXAlignment = Enum.TextXAlignment.Center
	table.insert(steps, function(t)
		globe.CFrame = O * at * CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(14), t * 0.22, 0)
		core.CFrame = globe.CFrame
		if rings[2] then
			rings[2].CFrame = O * at * CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(20 + 8 * math.sin(t * 0.3)), 0, math.rad(12 * math.cos(t * 0.23)))
		end
		line.TextTransparency = if t % 1.6 < 1.2 then 0 else 0.6
		lamp.Brightness = 0.75 + 0.1 * math.sin(t * 3)
	end)
end

-- ===== beacons, steam, dust, and the war outside =====
-- Keep the original stars visible until the new texture is available locally.
local function windowSky()
	local backdrop = (ship :: Model):FindFirstChild("Backdrop")
	if not backdrop then return end
	for _, panel in backdrop:GetChildren() do
		local stars = panel:FindFirstChildOfClass("SurfaceGui")
		if panel.Name ~= "Space" or not stars then continue end
		local galaxy = Instance.new("ImageLabel")
		galaxy.Name, galaxy.Size, galaxy.BackgroundTransparency = "TidelineGalaxy", UDim2.fromScale(1, 1), 1
		galaxy.Image, galaxy.ZIndex = CinematicAssets.windowSky, 2
		galaxy.Parent = stars
		local function ready()
			if not galaxy.IsLoaded then return end
			stars.PixelsPerStud = if ShipLight.lowQuality() then 4 else 8
			for _, dot in stars:GetChildren() do
				if dot:IsA("Frame") then dot.Visible = false end
			end
		end
		galaxy:GetPropertyChangedSignal("IsLoaded"):Connect(ready)
		ready()
		break
	end
end

local function machinery()
	windowSky()
	local beacons = {}
	for index = 1, 4 do
		local turn, s = Plan.pod(index)
		local p = point(Vector3.zero)
		p.CFrame = O * turn * CFrame.new(s * 9.4, 15.6, -13)
		local l = Instance.new("SpotLight")
		l.Color, l.Range, l.Angle, l.Brightness, l.Parent = AMBER, 24, 44, 1.3, p
		table.insert(beacons, { p, s, p.CFrame } :: { any })
	end
	local vents = {}
	for _, at in { V(-21, 15.5, 4), V(21, 15.5, 12), V(-12, 18, -4), V(14, 18, 20) } do
		local p = point(at)
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = "rbxasset://textures/particles/smoke_main.dds", 0, NumberRange.new(0.9, 1.7), NumberRange.new(6, 11), Vector2.new(9, 9)
		e.EmissionDirection, e.Drag, e.Rotation, e.RotSpeed = Enum.NormalId.Bottom, 2, NumberRange.new(0, 360), NumberRange.new(-40, 40)
		e.Color, e.LightInfluence = ColorSequence.new(Color3.fromRGB(215, 226, 235)), 0.8
		e.Size, e.Transparency = NumberSequence.new(0.5, 4.5), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.4, 0.8), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = p
		table.insert(vents, e)
	end
	local air = point(V(0, 8, 8))
	air.Size = V(44, 14, 60)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Rate, dust.Lifetime, dust.Speed, dust.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", if ShipLight.lowQuality() then 3 else 10, NumberRange.new(7, 11), NumberRange.new(0.1, 0.5), Vector2.new(180, 180)
	dust.Shape, dust.ShapeStyle, dust.Size, dust.LightInfluence, dust.LightEmission = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, NumberSequence.new(0.07), 1, 0.3
	dust.Color, dust.Transparency = ColorSequence.new(Color3.fromRGB(255, 236, 210)), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.5), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
	dust.Parent = air

	local planet = find("Backdrop", "Planet")
	if planet then -- the layered one takes its place in the window
		planet.Transparency = 1
		for _, l in planet:GetChildren() do
			l:Destroy()
		end
		-- Keep the horizon above the viewport crossbar at both standing and bridge height.
		local center = O * V(13, -76, -170)
		local toUs = (O * V(0, 9, -10) - center).Unit
		local sun = V(-0.62, 0.62, -0.48).Unit
		local north = (sun - toUs * sun:Dot(toUs)).Unit
		-- It spins (owner, 2026-12-30): the axis leans to one side, so new ground keeps coming over the horizon.
		local top = (Vector3.yAxis - toUs * toUs.Y).Unit
		local aside = (toUs:Cross(top) + top * 0.35).Unit
		local axis = toUs * math.cos(LEAN) + aside * math.sin(LEAN)
		local back = (-north + axis * north:Dot(axis)).Unit
		local world = PlanetLayers.hang(room, CFrame.fromMatrix(center, axis:Cross(back), axis, back), planet.Size.X * 0.54, sun, ShipLight.lowQuality(), SPIN)
		table.insert(steps, function(t)
			world.step(Workspace.CurrentCamera.CFrame.Position, t)
		end)
	end

	for _, name in { "Aboard", "Dropping" } do
		player:GetAttributeChangedSignal(name):Connect(around)
	end
	around()
	local nextVent, nextClank = 5, 9
	table.insert(steps, function(t)
		for _, b in beacons do
			b[1].CFrame = b[3] * CFrame.Angles(0, t * 2.6 * b[2], 0) * CFrame.Angles(math.rad(-22), 0, 0)
		end
		if t > nextVent then
			nextVent = t + rng:NextNumber(4, 9)
			local e = vents[rng:NextInteger(1, #vents)]
			e.Rate = 34
			task.delay(1.1, function()
				e.Rate = 0
			end)
			roomSound("ShipSteam", e.Parent)
		end
		if t > nextClank then
			nextClank = t + rng:NextNumber(5, 12)
			roomSound("ShipClank", (O * CFrame.new(rng:NextNumber(-26, 26), 14, 36)).Position)
		end
	end)
end

-- ===== the mission wall, by the armory door: your own record, on glass =====
local function missionWall()
	local glass = Instance.new("Part")
	prop(glass)
	glass.Material, glass.Color, glass.Transparency, glass.Size = Enum.Material.ForceField, CYAN, 0.15, V(15, 6.4, 0.1)
	glass.CFrame, glass.Parent = O * CFrame.lookAlong(V(-25.6, 8.4, 22.5), V(1, -0.1, 0)), room
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.Parent = Enum.NormalId.Front, 0, 1.6, Enum.SurfaceGuiSizingMode.PixelsPerStud, 50, glass
	word(gui, "MISSION LOG", UDim2.fromOffset(28, 20), 44, CYAN)
	box(gui, UDim2.new(1, -56, 0, 2), UDim2.fromOffset(28, 74), CYAN, 0.4)
	local rows = {}
	for i, name in { "LONGEST RUN", "STREAK", "XENITE", "SOLDIER LEVEL" } do
		word(gui, name, UDim2.fromOffset(28, 46 + 52 * i), 30, Color3.fromRGB(170, 215, 230))
		local value = word(gui, "", UDim2.fromOffset(-28, 46 + 52 * i), 34, AMBER)
		value.TextXAlignment = Enum.TextXAlignment.Right
		rows[i] = value
	end
	local tape = {}
	for i = 1, 40 do
		tape[i] = box(gui, UDim2.fromOffset(6, 10), UDim2.new(0.52 + 0.011 * i, 0, 0, 52), CYAN, 0.3)
		tape[i].AnchorPoint = Vector2.new(0, 0.5)
	end
	local function num(name: string): number
		return (player:GetAttribute(name) :: number?) or 0
	end
	table.insert(draws, function(t)
		local best = num("BestTime")
		rows[1].Text = if best > 0 then string.format("%d:%02d", best // 60, best % 60) else "NO RUNS YET"
		rows[2].Text = string.format("x%.1f", math.max(1, num("Streak")))
		rows[3].Text = tostring(num("Xenite"))
		rows[4].Text = tostring(math.max(1, num("Level")))
		for i, b in tape do
			b.Size = UDim2.fromOffset(6, 5 + 34 * math.abs(math.noise(i * 0.31 - t * 2.2, 4.7)) * 1.8)
		end
	end)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Parent = CYAN, 14, 1.4, point(V(-23.6, 7, 22.5))
end

-- ===== energy shields over the launch pits, runway lights to the pods, light shafts, mist =====
local function energy()
	local fields = {}
	for index = 1, 4 do
		local turn, s = Plan.pod(index)
		local field = Instance.new("Part")
		prop(field)
		field.Material, field.Color, field.Size = Enum.Material.ForceField, CYAN, V(11.4, 0.1, 13.4)
		field.CFrame, field.Parent = O * turn * CFrame.new(s * 12, -0.35, -16), room
		table.insert(fields, field)
	end
	local runway = {}
	for i = 0, 10 do -- two rows that run towards the stairs, one lamp after another
		for _, s in { -1, 1 } do
			local lamp = Instance.new("Part")
			prop(lamp)
			lamp.Material, lamp.Color, lamp.Size = Enum.Material.Neon, CYAN, V(0.16, 0.05, 1.1)
			lamp.CFrame, lamp.Parent = O * CFrame.new(s * 3.95, 0.05, 17.4 - 1.68 * i), room
			table.insert(runway, { lamp, i } :: { any })
		end
	end
	local function beam(from: Vector3, to: Vector3, w0: number, w1: number, color: Color3, clear: number)
		local p = point(from)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent, b.WorldPosition = p, p, O * to
		local shaft = Instance.new("Beam")
		shaft.Attachment0, shaft.Attachment1, shaft.FaceCamera, shaft.LightEmission, shaft.LightInfluence = a, b, true, 1, 0
		shaft.Width0, shaft.Width1, shaft.Color = w0, w1, ColorSequence.new(color)
		shaft.Transparency = NumberSequence.new(clear, 1)
		shaft.Parent = p
	end
	for _, z in { 8, -8 } do -- nested, each faint, so the shaft has no edge
		for i = 1, 5 do
			beam(V(0, 18, z), V(0, 3, z), 3 + i, 4 + 2.2 * i, Color3.fromRGB(190, 215, 255), 0.965)
		end
	end
	for index = 1, 4 do
		local turn, s = Plan.pod(index)
		for i = 1, 5 do
			beam(turn * V(s * 13, 25, -20), turn * V(s * 12, 1, -16), 2 + i, 3 + 2 * i, CYAN, 0.955)
		end
	end
	local floor = point(V(0, 0.5, 8))
	floor.Size = V(46, 0.4, 62)
	local mist = Instance.new("ParticleEmitter")
	mist.Texture, mist.Rate, mist.Lifetime, mist.Speed, mist.EmissionDirection = "rbxasset://textures/particles/smoke_main.dds", if ShipLight.lowQuality() then 0 else 5, NumberRange.new(6, 9), NumberRange.new(0.1, 0.5), Enum.NormalId.Top
	mist.Shape, mist.ShapeStyle, mist.Rotation, mist.RotSpeed = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, NumberRange.new(0, 360), NumberRange.new(-6, 6)
	mist.Acceleration, mist.Size, mist.Color, mist.LightInfluence = V(0, 0, -0.12), NumberSequence.new(5, 9), ColorSequence.new(Color3.fromRGB(150, 185, 210)), 1
	mist.Transparency, mist.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.93), NumberSequenceKeypoint.new(1, 1) }), floor
	table.insert(steps, function(t)
		for i, f in fields do
			f.Transparency = 0.1 + 0.25 * math.sin(t * 1.7 + i)
			f.Color = if ship and ship:GetAttribute("Shut" .. i) then Color3.fromRGB(255, 58, 44) else CYAN -- BayDressing says which
		end
		for _, r in runway do
			local lit = 1 - math.clamp((t * 9 - r[2]) % 15 / 5, 0, 1)
			r[1].Color = Color3.fromRGB(12, 44, 54):Lerp(CYAN, lit)
		end
	end)
end

-- ===== a hologram over each station: what it is for =====
local function signs()
	local tool = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild("PlasmaMG") :: Tool
	local pivot = tool:GetPivot()
	local show: { { BasePart | CFrame } } = {}
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local p = d:Clone()
			p:ClearAllChildren()
			prop(p)
			local rel = pivot:ToObjectSpace(d.CFrame)
			p.Material, p.Color, p.Size = Enum.Material.ForceField, AMBER, d.Size * 0.91
			p.Parent = room
			table.insert(show, { p, rel.Rotation + rel.Position * 0.91 })
		end
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Parent = AMBER, 9, 1.2, point(V(25.6, 6.12, -5.2))
	table.insert(steps, function(t)
		local at = O * CFrame.new(25.6, 6.12 + 0.12 * math.sin(t * 1.3), -5.2) * CFrame.Angles(0, 0.32 * math.sin(t * 0.55), 0) * CFrame.Angles(math.rad(8), 0, 0)
		for _, s in show do
			(s[1] :: BasePart).CFrame = at * (s[2] :: CFrame)
		end
	end)
end

-- ===== a service drone on its rounds: it hovers over the pods and crates, and scans them =====
local function drone()
	local hull, glow = find("Launch_Pits", "Release_Collar_Hull"), find("Emissive_Trim", "Emissive_Collar_Cyan")
	local core = StarterPlayer:FindFirstChild("StarterCharacter") and (StarterPlayer :: any).StarterCharacter:FindFirstChild("Suit_Backpack")
	if not (hull and glow and core) then
		return
	end
	local parts: { { BasePart | CFrame } } = {}
	local function add(src: BasePart, scale: Vector3, rel: CFrame)
		local p = src:Clone()
		for _, c in p:GetChildren() do
			if not c:IsA("SurfaceAppearance") then
				c:Destroy()
			end
		end
		prop(p)
		p.Size, p.Parent = src.Size * scale, room
		table.insert(parts, { p, rel })
	end
	add(hull, V(0.17, 0.24, 0.17), CFrame.identity)
	add(glow, V(0.135, 0.5, 0.135), CFrame.new(0, -0.12, 0))
	add(core, V(0.62, 0.4, 0.95), CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, 0, -0.1))
	local eye = point(Vector3.zero)
	local scan = Instance.new("SpotLight")
	scan.Color, scan.Range, scan.Angle, scan.Brightness, scan.Face, scan.Parent = CYAN, 18, 38, 6, Enum.NormalId.Front, eye
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Position, b.Parent = eye, V(0, 0, -7), eye
	local ray = Instance.new("Beam")
	ray.Attachment0, ray.Attachment1, ray.FaceCamera, ray.LightEmission, ray.LightInfluence, ray.Width0, ray.Width1 = a, b, true, 1, 0, 0.2, 3.6
	ray.Color, ray.Transparency, ray.Parent = ColorSequence.new(CYAN), NumberSequence.new(0.7, 1), eye
	local STOPS = { { V(-7.5, 10.5, -9), V(-12, 6, -16) }, { V(-18, 8, 15), V(-24, 1, 18) }, { V(-7.5, 10.5, 25), V(-12, 6, 32) }, { V(7.5, 11, 25), V(12, 6, 32) }, { V(18, 9, 9), V(23, 1, 16) }, { V(7.5, 11, -9), V(12, 6, -16) } }
	local LEG = 8 -- seconds a stop: 3 to fly, the rest to scan
	table.insert(steps, function(t)
		local i = math.floor(t / LEG) % #STOPS + 1
		local u = math.clamp(t % LEG / 3, 0, 1)
		u = u * u * (3 - 2 * u)
		local was, now = STOPS[(i - 2) % #STOPS + 1], STOPS[i]
		local at = was[1]:Lerp(now[1], u) + V(0.15 * math.sin(t * 1.1), 0.25 * math.sin(t * 1.9), 0.15 * math.cos(t * 0.9))
		local look = was[2]:Lerp(now[2], u) + V(1.6 * math.sin(t * 1.4), 1.2 * math.sin(t * 0.8), 0)
		local tilt = (now[1] - was[1]) * V(1, 0, 1) * (4 * u * (1 - u)) * 0.012 -- leans into the flight
		local body = O * CFrame.new(at) * CFrame.Angles(tilt.Z, t * 0.8, -tilt.X)
		for _, p in parts do
			(p[1] :: BasePart).CFrame = body * (p[2] :: CFrame)
		end
		eye.CFrame = O * CFrame.lookAt(at - V(0, 0.35, 0), look)
		scan.Brightness = 6 * u
		ray.Enabled = u > 0.5
	end)
end

-- ===== wear: what use leaves behind (Material kit v01) =====
local FILM, LEAK, DUST, GLARE = "rbxassetid://113294860693792", "rbxassetid://130265853877922", "rbxassetid://115725085616860", "rbxassetid://70547551525947"
local function wear()
	-- at: the middle, facing out of the surface
	local function decal(image: string, at: CFrame, width: number, height: number, clear: number)
		local p = Instance.new("Part")
		prop(p)
		p.Transparency, p.Size, p.CFrame = 1, V(width, height, 0.05), O * at * CFrame.new(0, 0, -0.03)
		local d = Instance.new("Decal")
		d.Texture, d.Face, d.Transparency, d.Parent = image, Enum.NormalId.Front, clear, p
		p.Parent = room
	end
	local function wall(x: number, y: number, z: number, facing: Vector3): CFrame
		return CFrame.lookAlong(V(x, y, z), facing)
	end
	local right, left, ahead = Vector3.xAxis, -Vector3.xAxis, -Vector3.zAxis
	-- flat spots, measured on the walls: water runs down from the pipes above
	decal(LEAK, wall(-28.05, 8.2, 42.6, right), 4.4, 4.6, 0.1)
	decal(LEAK, wall(28.05, 8.2, 20.3, left), 3.6, 4.6, 0.2)
	decal(LEAK, wall(-22.9, 6.8, 48.3, ahead), 2.6, 6.4, 0.05)
	decal(LEAK, wall(23.1, 6.8, 48.3, ahead), 2.6, 6.4, 0.2)
	decal(LEAK, wall(-11.2, 8.2, 47.15, ahead), 4, 4.2, 0.25)
	decal(LEAK, wall(17.6, 8.2, 47.15, ahead), 4.4, 4.4, 0.1)
	for _, s in { -1, 1 } do
		decal(LEAK, wall(s * 28.64, 6.6, 6.5, -s * right), 1.7, 3.4, 0.35)
	end
	-- dust where nobody walks: along the walls and around the crates
	for i, spot in { V(-24, 0, 24), V(24, 0, 25), V(-22, 0, 3), V(22, 0, 12), V(-12, 0, 44), V(13, 0, 44), V(-24, 0, -12), V(24, 0, -14) } do
		decal(DUST, CFrame.new(spot + V(0, 0.05, 0)) * CFrame.Angles(0, i * 1.3, 0) * CFrame.Angles(math.pi / 2, 0, 0), 11, 9, 0)
	end
	for _, x in { -15, 0, 15 } do -- the window, pane by pane
		decal(FILM, wall(x, 10.5, -33.5, Vector3.zAxis), 14.6, 14, 0.15)
	end
	for _, s in { -1, 1 } do
		decal(FILM, wall(s * 27.1, 5.3, -23.6, -s * right), 7.4, 1.4, 0.35)
	end
	for _, z in { 39.6, 24, 8, -8, -23.6 } do -- one soft flare that never quite goes out, so it doesn't blink
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed, e.LockedToPart = GLARE, 2, NumberRange.new(2), NumberRange.new(0), true
		e.Size, e.LightEmission, e.LightInfluence, e.ZOffset, e.Color = NumberSequence.new(9), 1, 0, 1.5, ColorSequence.new(Color3.fromRGB(225, 236, 255))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = point(V(0, 17.9, z))
	end
end

rack()
crew()
wear()
missionWall()
energy()
signs()
drone()
display()
hologram()
loader()
local armorer = hand(Color3.fromRGB(188, 96, 52), false)
ArmoryHall.build(room, O, steps, function(at, t, dt)
	if armorer then
		pose(armorer, at, Crew.clean(t), if t % 9 < 6.4 then 0.25 else 1, dt)
	end
end)
TurretBay.build({ room = room, origin = O, steps = steps, collar = collar })
HonorHall.build(room, O, steps)
machinery()
Dressing.install(ship :: Model, room, steps, ShipLight.lowQuality())
room.Parent = ship

-- ===== only while you are aboard =====
local hum = Instance.new("Sound")
hum.SoundId, hum.Looped, hum.Volume = "rbxassetid://9112825373", true, 0.5 -- Machine Room 3, Pro Sound Effects
local bed: AudioPlayer? = nil
local clock = 0
RunService.PreSimulation:Connect(function(dt)
	local here = (ship :: Model).Parent ~= nil
	local aboard = here and player:GetAttribute("Aboard") == true and not player:GetAttribute("Dropping")
	if aboard and not bed then
		bed = GameAudio.play(hum, { bus = "Environmental" })
	elseif not aboard and bed then
		local fading = bed
		game:GetService("TweenService"):Create(fading, TweenInfo.new(0.6), { Volume = 0 }):Play()
		task.delay(0.65, fading.Destroy, fading)
		bed = nil
	end
	if here then
		clock += dt
		for _, step in steps do
			step(clock, dt)
		end
	end
end)
