--!strict
-- The Long Watch at work: deck crew, live screens, guns on their boards, the landing zone as a hologram, steam, and the enemy's planet
-- turning below. All of it on this client only, inside the ship's model, so it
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
local GunProp = require(script.Parent:WaitForChild("GunProp"))
local HonorHall = require(script.Parent:WaitForChild("HonorHall"))
local ShowRoom = require(script.Parent:WaitForChild("ShowRoom"))
local TurretBay = require(script.Parent:WaitForChild("TurretBay"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio")) :: any
local player = Players.LocalPlayer
local V = Vector3.new
local CYAN, AMBER = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)

local ship = Workspace:WaitForChild("LongWatch", 60) :: Model?
if not ship or not ship:GetAttribute("OwnLight") then
	return
end
local lamps = ship:WaitForChild("Lamps")
local shipKit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("ShipKit") -- pieces the boxes and the drone are made of (tests/Tools/LongWatchBuild)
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
-- ===== what you hear =====
local function roomOf(at: Vector3): string
	return Plan.room(O:PointToObjectSpace(at))
end
-- From another room it comes through the wall: a third of it.
local function roomSound(name: string, at: Instance | Vector3)
	if player:GetAttribute("Aboard") and not player:GetAttribute("Dropping") then
		local place = if typeof(at) == "Vector3" then at else (at :: BasePart).Position
		SoundRecipes.play(name, at, if roomOf(place) == roomOf(Workspace.CurrentCamera.CFrame.Position) then 1 else 0.33)
	end
end
-- She hums around you for as long as you are aboard, and every room has its own share of it: her engines, the air in the ducts, machines.
local MIX: { [string]: { number } } = {
	deck = { 1, 1, 1 }, armory = { 0.5, 1.7, 0.3 }, workshop = { 0.7, 0.7, 1.6 }, passage = { 0.8, 1.4, 0.3 }, hall = { 0.45, 0.35, 0 },
}
local machines = Instance.new("Sound")
machines.SoundId, machines.Looped, machines.Volume = "rbxassetid://9112825373", true, 0.5 -- Machine Room 3, Pro Sound Effects
local function around(): (boolean, number) -> ()
	local layers: { { player: AudioPlayer, full: number, share: number } } = {}
	return function(aboard, dt)
		if not aboard then
			for _, l in layers do
				game:GetService("TweenService"):Create(l.player, TweenInfo.new(0.8), { Volume = 0 }):Play()
				task.delay(0.85, l.player.Destroy, l.player)
			end
			table.clear(layers)
			return
		end
		if #layers == 0 then
			local sounds = SoundRecipes.play("ShipRoom").players
			table.insert(sounds, GameAudio.play(machines, { bus = "Environmental" }))
			for i, p in sounds do
				layers[i] = { player = p, full = p.Volume, share = 0 }
			end
		end
		local mix = MIX[roomOf(Workspace.CurrentCamera.CFrame.Position)]
		for i, l in layers do
			l.share += (mix[i] - l.share) * math.min(1, dt * 1.6)
			l.player.Volume = l.full * l.share
		end
	end
end

-- ===== each room's lamps, only while you can see them =====
local SEEN: { [string]: (at: Vector3) -> boolean } = {
	deck = function(at) return at.X < 62 end,
	armory = function(at) return at.X < 2 end,
	workshop = function(at) return at.X > -2 and at.X < 66 end,
	passage = function(at) return at.X > 24 end,
	hall = function(at) return at.X > 30 end,
}
local function houseLights()
	local groups: { { seen: (at: Vector3) -> boolean, on: boolean, lights: { Light } } } = {}
	for name, seen in SEEN do
		local list = {}
		for _, d in lamps:WaitForChild(name):GetDescendants() do
			if d:IsA("Light") then
				table.insert(list, d)
			end
		end
		table.insert(groups, { seen = seen, on = true, lights = list })
	end
	table.insert(steps, function()
		local at = O:PointToObjectSpace(Workspace.CurrentCamera.CFrame.Position)
		for _, g in groups do
			local on = g.seen(at)
			if on ~= g.on then
				g.on = on
				for _, l in g.lights do
					l.Enabled = on
				end
			end
		end
	end)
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
	GunProp("AR01", room, 1.15).place(O * CFrame.new(25.9, 4.32, -9.7) * CFrame.Angles(0, math.rad(8), math.rad(-90)))
	local smith = hand(Color3.fromRGB(176, 128, 88), false)
	local weld = lamps:FindFirstChild("Weld") :: BasePart?
	local sparks = weld and weld:FindFirstChildOfClass("ParticleEmitter")
	local arc = Instance.new("PointLight")
	arc.Color, arc.Range, arc.Brightness, arc.Parent = Color3.fromRGB(170, 215, 255), 13, 0, weld
	if weld then
		weld.CFrame = O * CFrame.new(25.4, 4.6, -9.9)
	end
	local burning = false
	table.insert(steps, function(t, dt)
		if smith then
			pose(smith, CFrame.new(23.35, 0, -10.1) * CFrame.Angles(0, -math.pi / 2, 0), Crew.weld(t), if Crew.welding(t) then 0 else 1, dt)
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

	-- a technician at the port console
	local tech = hand(Color3.fromRGB(120, 180, 205), false)
	-- the deck chief, by the stairs to the forward pods
	local chief = hand(Color3.fromRGB(255, 196, 70), false)
	local armorer = hand(Color3.fromRGB(188, 96, 52), false)
	if armorer then -- all of him at once: nobody moves him until you come near, and the joints alone don't bring the rest along
		local model = armorer.root.Parent :: Model
		model:PivotTo(O * ArmoryHall.POST * CFrame.new(0, DropActor.reach(Crew.clean(0)), 0) * armorer.root.CFrame:ToObjectSpace(model:GetPivot()))
		pose(armorer, ArmoryHall.POST, Crew.clean(0), 0, 1)
	end
	local calling = 0
	table.insert(steps, function(t, dt)
		if tech then
			pose(tech, CFrame.new(-23.3, 0, -23) * CFrame.Angles(0, math.pi / 2, 0), Crew.type(t), 0, dt)
		end
		if armorer and (O:PointToObjectSpace(Workspace.CurrentCamera.CFrame.Position)).X < -8 then
			pose(armorer, ArmoryHall.POST, Crew.clean(t), if t % 9 < 6.4 then 0.25 else 1, dt)
		end
		if chief then
			local char = player.Character
			local near = char and (char:GetPivot().Position - O.Position).Magnitude < 40
			calling += ((if near and t % 11 < 3.4 then 1 else 0) - calling) * math.min(1, dt * 5)
			pose(chief, CFrame.new(-16.5, 0, -6.6) * CFrame.Angles(0, math.rad(207), 0), Crew.beckon(t, calling), 1, dt)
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

-- A smaller brother of the crates he sets them on.
local function smaller(kind: number): Box
	local scale = BOXES[kind][1] :: Vector3
	local box: Box = { parts = {}, size = CRATE * scale }
	for _, src in shipKit:GetChildren() do
		if src:IsA("BasePart") and src.Name:match("^Crate_") then
			local p = src:Clone()
			prop(p)
			local rel = src:GetAttribute("Seat") :: CFrame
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
		boxes[kind] = smaller(kind)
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
-- the four pods, ready to go
local function pods(parent: Frame): Draw
	word(parent, "PODS", UDim2.fromOffset(8, 5), 17, CYAN)
	local bars = {}
	for i = 1, 4 do
		word(parent, "0" .. i, UDim2.new(0, 10, 0, 6 + 22 * i), 16, CYAN)
		for k = 1, 8 do
			table.insert(bars, { box(parent, UDim2.fromOffset(9, 12), UDim2.new(0, 28 + 12 * k, 0, 8 + 22 * i), CYAN), k + i * 2 } :: { any })
		end
	end
	local ready = word(parent, "READY", UDim2.new(0, 10, 1, -24), 18, AMBER)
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
-- your own record
local function missions(parent: Frame): Draw
	word(parent, "MISSION LOG", UDim2.fromOffset(14, 10), 30, CYAN)
	box(parent, UDim2.new(1, -28, 0, 2), UDim2.fromOffset(14, 48), CYAN, 0.4)
	local rows = {}
	for i, name in { "LONGEST RUN", "STREAK", "XENITE", "SOLDIER LEVEL" } do
		word(parent, name, UDim2.fromOffset(14, 20 + 42 * i), 25, Color3.fromRGB(170, 215, 230))
		local value = word(parent, "", UDim2.fromOffset(-14, 18 + 42 * i), 28, AMBER)
		value.TextXAlignment = Enum.TextXAlignment.Right
		rows[i] = value
	end
	local function num(name: string): number
		return (player:GetAttribute(name) :: number?) or 0
	end
	return function()
		local best = num("BestTime")
		rows[1].Text = if best > 0 then string.format("%d:%02d", best // 60, best % 60) else "NO RUNS YET"
		rows[2].Text = string.format("x%.1f", math.max(1, num("Streak")))
		rows[3].Text = tostring(num("Xenite"))
		rows[4].Text = tostring(math.max(1, num("Level")))
	end
end
local draws: { Draw } = {}
local kit = ShowRoom.new(room, O)
local function display()
	local function screen(face: Face, x: number, y: number, z: number, to: Vector3, wide: number, tall: number, px: number)
		table.insert(draws, face(kit.glass(V(x, y, z), to, wide, tall, px)))
	end
	for s, faces in { [-1] = { radar, pods, signal("COMMS") }, [1] = { signal("REACTOR"), radar, pods } } do -- the consoles by the window
		for i, face in faces do
			screen(face, s * 27.47, 3.47, -19.2 - 1.9 * i, V(-s, 0, 0), 1.7, 1.45, 100)
		end
	end
	screen(weapon, 47.55, 4.65, -5.26, V(0, 0, 1), 1.7, 1.1, 88) -- over the workshop's bench
	screen(missions, -26.6, 5.6, 47.08, V(0, 0, -1), 3.8, 2.2, 110)
	screen(signal("HULL AND ENGINES"), 26.6, 5.6, 47.08, V(0, 0, -1), 3.8, 2.2, 80)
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

-- ===== the landing zone, over the map table =====
local function hologram()
	local at = CFrame.new(Plan.map)
	local plate = point(Vector3.zero)
	plate.Size, plate.CFrame = V(5, 1.3, 0.05), O * at * CFrame.new(-0.6, 5.1, 0) * CFrame.Angles(0, -math.pi / 2 - 0.3, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.Parent = Enum.NormalId.Front, 0, 1.6, Enum.SurfaceGuiSizingMode.PixelsPerStud, 72, plate
	local title = word(gui, "LANDING ZONE", UDim2.new(), 44, CYAN)
	title.TextXAlignment = Enum.TextXAlignment.Center
	local line = word(gui, "ENEMY HELD", UDim2.fromOffset(0, 50), 28, Color3.fromRGB(255, 100, 84))
	line.TextXAlignment = Enum.TextXAlignment.Center
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Parent = CYAN, 11, point((at * CFrame.new(0, 3.6, 0)).Position)
	local halo = shipKit:FindFirstChild("Emissive_Collar_Cyan") :: BasePart? -- a ring of light that reads the ground, up and down
	local ring = halo and halo:Clone()
	if ring then
		prop(ring)
		ring.Size, ring.Transparency, ring.Parent = ring.Size * V(0.36, 0.25, 0.36), 0.35, room
	end
	table.insert(steps, function(t)
		line.TextTransparency = if t % 1.6 < 1.2 then 0 else 0.6
		lamp.Brightness = 1.3 + 0.15 * math.sin(t * 3)
		if ring then
			ring.CFrame = O * at * CFrame.new(0, 3.2 + 0.55 * math.sin(t * 0.9), 0)
		end
	end)
end

-- ===== steam, dust, and the war outside =====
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
	local vents = {}
	for _, at in { V(-21, 15.5, 4), V(21, 15.5, 12), V(-10, 20, 2), V(10, 20, 15) } do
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

	local backdrop = (ship :: Model):FindFirstChild("Backdrop")
	local planet = backdrop and backdrop:FindFirstChild("Planet") :: BasePart?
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

	local nextVent, nextClank = 5, 9
	table.insert(steps, function(t)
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
			roomSound("ShipClank", (O * CFrame.new(rng:NextNumber(-26, 58), 14, 20)).Position) -- on the deck, or in the workshop
		end
	end)
end

-- ===== a service drone on its rounds: it hovers over the pods and crates, and scans them =====
local function drone()
	local hull, glow = shipKit:FindFirstChild("Release_Collar_Hull") :: BasePart?, shipKit:FindFirstChild("Emissive_Collar_Cyan") :: BasePart?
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
		scan.Brightness = 3.5 * u
		ray.Enabled = u > 0.5
	end)
end

houseLights()
crew()
drone()
display()
hologram()
loader()
ArmoryHall.build(room, O)
TurretBay.build(room, ship :: Model, steps)
HonorHall.build(room, ship :: Model, ShipLight.lowQuality(), steps)
machinery()
Dressing.install(ship :: Model, room, steps, ShipLight.lowQuality())
room.Parent = ship

-- ===== only while you are aboard =====
local hear = around()
local clock = 0
RunService.PreSimulation:Connect(function(dt)
	local here = (ship :: Model).Parent ~= nil
	hear(here and player:GetAttribute("Aboard") == true and not player:GetAttribute("Dropping"), dt)
	if here then
		clock += dt
		for _, step in steps do
			step(clock, dt)
		end
	end
end)
