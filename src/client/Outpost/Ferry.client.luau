--!strict
-- The ride home as you see it: the blue smoke where it lands, with a marker that waits on the edge of the screen; the craft itself, for
-- everybody, from the server's clock (server/Ferry, FerryRules); and for whoever sits on it the film: up over the beach, into the evening,
-- and under the Long Watch. The real soldiers wait under the ground meanwhile; the ones on the seats are copies (Dummy).
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local CinematicAssets = require(Shared.Config:WaitForChild("CinematicAssets"))
local Cine = require(Shared:WaitForChild("Rules"):WaitForChild("Cine"))
local CinematicGrade = require(Shared.Rules:WaitForChild("CinematicGrade"))
local DropFilm = require(Shared.Rules:WaitForChild("DropFilm"))
local Rules = require(Shared.Rules:WaitForChild("FerryRules"))
local ArmorRules = require(Shared.Rules:WaitForChild("ArmorRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local CineCamera = require(script.Parent:WaitForChild("CineCamera"))
local Dummy = require(script.Parent:WaitForChild("Dummy"))
local GuardianLook = require(script.Parent:WaitForChild("GuardianLook"))
local PlanetLayers = require(script.Parent:WaitForChild("PlanetLayers"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))
local SkipButton = require(script.Parent:WaitForChild("SkipButton"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local jolt = require(script.Parent:WaitForChild("Jolt"))

local state = ReplicatedStorage:WaitForChild("GameState")
local player = Players.LocalPlayer
local V, turn, smooth = Vector3.new, CFrame.Angles, Cine.smooth
local CYAN = Color3.fromRGB(70, 225, 255)
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local FLY, HANG = math.rad(6), math.rad(68) -- how far its engines point down
local WARM, COOL = Color3.fromRGB(255, 212, 178), Color3.fromRGB(170, 200, 255)
local solid = RaycastParams.new()
solid.FilterType, solid.FilterDescendantsInstances, solid.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain, Workspace:WaitForChild("OutpostArena") }, true
local WASH_FROM = 30 -- studs up: lower than this it stirs the ground

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

-- ===== where it lands: a ring on the ground, a blue smoke you can see from anywhere
local zone = Instance.new("Part")
zone.Name, zone.Transparency, zone.Size, zone.CastShadow = "PickupZone", 1, Vector3.one, false
still(zone)
local ring = Ring.new(zone, 0.5, CYAN)
ring.move(Rules.REACH)
local flare = Instance.new("Attachment")
flare.Position, flare.Parent = V(11, 0.6, 9), zone -- beside it, out of the way of the craft
local smoke = Instance.new("ParticleEmitter")
smoke.Texture, smoke.Rate, smoke.Lifetime, smoke.Speed, smoke.SpreadAngle = PUFF, 0, NumberRange.new(5, 8), NumberRange.new(9, 13), Vector2.new(7, 7)
smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 5), NumberSequenceKeypoint.new(1, 15) })
smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 1) })
smoke.Color, smoke.LightInfluence, smoke.LightEmission = ColorSequence.new(Color3.fromRGB(70, 190, 235), Color3.fromRGB(120, 170, 200)), 0.55, 0.15
smoke.Rotation, smoke.RotSpeed, smoke.Acceleration, smoke.Drag, smoke.Parent = NumberRange.new(0, 360), NumberRange.new(-25, 25), V(1.6, 0.5, 0.8), 0.15, flare
local spit = Instance.new("ParticleEmitter") -- the flare itself burns
spit.Texture, spit.Rate, spit.Lifetime, spit.Speed, spit.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.3, 0.6), NumberRange.new(4, 9), Vector2.new(35, 35)
spit.Size, spit.Color, spit.LightEmission, spit.LightInfluence, spit.Acceleration, spit.Parent = NumberSequence.new(0.35, 0), ColorSequence.new(CYAN), 1, 0, V(0, -14, 0), flare
local glow = Instance.new("PointLight")
glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Parent = CYAN, 26, 0, false, flare

local sign = Instance.new("ScreenGui")
sign.Name, sign.ResetOnSpawn, sign.ScreenInsets, sign.Enabled = "PickupSign", false, Enum.ScreenInsets.None, false
sign.Parent = player:WaitForChild("PlayerGui")
local words = Instance.new("TextLabel")
words.BackgroundTransparency, words.Size, words.TextSize, words.TextColor3, words.TextStrokeTransparency = 1, UDim2.fromOffset(200, 24), 18, CYAN, 0.4
words.FontFace = Fonts.display()
words.AnchorPoint, words.Parent = Vector2.new(0.5, 0.5), sign

local level = 0 -- opens over a second and closes over a second
local marking: RBXScriptConnection? = nil
local function mark(dt: number)
	local open = typeof(state:GetAttribute("PickupAt")) == "Vector3"
	level = math.clamp(level + (if open then dt else -dt), 0, 1)
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - zone.Position).Magnitude else math.huge
	local visibility = math.clamp((distance - 9) / 25, 0.08, 1)
	smoke.LocalTransparencyModifier, spit.LocalTransparencyModifier = 1 - visibility, 1 - visibility
	smoke.Rate, spit.Rate, glow.Brightness = if open then 9 else 0, if open then 30 else 0, 2.2 * visibility * level * (0.85 + 0.15 * math.noise(os.clock() * 9))
	ring.fade(0.7 * level * (1 + 0.2 * math.sin(os.clock() * 3)))
	sign.Enabled = open and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and camera ~= nil and distance > 15
	if camera and sign.Enabled then
		local at = Marker.place(camera:WorldToViewportPoint(zone.Position + V(0, 9, 0)), camera.ViewportSize, Vector2.new(110, 70))
		words.Position = UDim2.fromOffset(at.X, at.Y)
		words.Text = string.format("RIDE HOME  %d m", math.floor(distance * 0.28 + 0.5)) -- a stud is 0.28 m
	end
	if level == 0 and not open and marking then
		marking:Disconnect()
		marking = nil
		task.delay(8, function() -- the last of the smoke
			if not marking then
				zone.Parent = nil
			end
		end)
	end
end
local function zoned()
	local at = state:GetAttribute("PickupAt")
	if typeof(at) == "Vector3" then
		zone.CFrame, zone.Parent = CFrame.new(at), Workspace
		if player:GetAttribute("Aboard") == false then
			SoundRecipes.play("PickupFlare", zone)
		end
		marking = marking or RunService.Heartbeat:Connect(mark)
	end
end
state:GetAttributeChangedSignal("PickupAt"):Connect(zoned)
zoned()

-- ===== the film's frame: bars, black, and everything else on the screen out of the way
type Bars = { bars: (share: number) -> (), black: (share: number) -> (), release: () -> () }
local function frame(): Bars
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "FerryFilm", true, false, 50
	local function plate(): any
		local f = Instance.new("Frame")
		f.BackgroundColor3, f.BorderSizePixel, f.Parent = Color3.new(), 0, gui
		return f
	end
	local bars = {}
	for _, y in { 0, 1 } do
		local bar = plate()
		bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(0, y), UDim2.fromScale(0, y), UDim2.fromScale(1, 0)
		table.insert(bars, bar)
	end
	local dip = plate()
	dip.Size, dip.ZIndex, dip.BackgroundTransparency = UDim2.fromScale(1, 1), 5, 1
	local hidden = {}
	for _, other in player.PlayerGui:GetChildren() do
		if other:IsA("ScreenGui") and other.Enabled and other ~= sign then -- the sign looks after itself
			other.Enabled = false
			table.insert(hidden, other)
		end
	end
	local touch = GuiService.TouchControlsEnabled
	GuiService.TouchControlsEnabled = false
	gui.Parent = player.PlayerGui
	return {
		bars = function(share)
			for _, bar in bars do
				bar.Size = UDim2.fromScale(1, 0.09 * share)
			end
		end,
		black = function(share)
			dip.BackgroundTransparency = 1 - share
		end,
		release = function()
			for _, other in hidden do
				other.Enabled = true
			end
			GuiService.TouchControlsEnabled = touch
			gui:Destroy()
		end,
	}
end

-- ===== the light: the map's evening, warmer; then space, with its own sun. Everything it changes, it puts back.
type Light = { shot: (id: string) -> (), sun: Vector3, release: () -> () }
local KEPT = { "Ambient", "OutdoorAmbient", "Brightness", "ColorShift_Top", "ColorShift_Bottom", "EnvironmentSpecularScale", "EnvironmentDiffuseScale", "ExposureCompensation", "ClockTime", "GeographicLatitude" }
local function light(): Light
	local kept = {}
	for _, k in KEPT do
		kept[k] = (Lighting :: any)[k]
	end
	local air, map = Lighting:FindFirstChildOfClass("Atmosphere"), Lighting:FindFirstChildOfClass("Sky")
	local density, haze = if air then air.Density else 0, if air then air.Haze else 0
	local grade, bloom = Instance.new("ColorCorrectionEffect"), Instance.new("BloomEffect")
	grade.Name, grade.Parent = "FerryGrade", Lighting
	bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold, bloom.Parent = "FerryBloom", 0.7, 28, 1.2, Lighting
	local dof: DepthOfFieldEffect? = nil
	if not ShipLight.lowQuality() then
		local d = Instance.new("DepthOfFieldEffect")
		d.Name, d.Enabled, d.InFocusRadius, d.FarIntensity, d.NearIntensity, d.Parent = "FerryFocus", false, 9, 0.14, 0.1, Lighting
		dof = d
	end
	local own = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local owned = own ~= nil and own ~= dof and own.Enabled
	if own and own ~= dof then
		own.Enabled = false
	end
	local stars: Sky? = nil
	local faces = CinematicAssets.sky
	if faces.Bk ~= "" then
		local sky = Instance.new("Sky")
		sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt, sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = faces.Bk, faces.Dn, faces.Ft, faces.Lf, faces.Rt, faces.Up
		sky.SkyboxOrientation = V(0, 110, 0)
		sky.CelestialBodiesShown, sky.StarCount, sky.SunAngularSize, sky.MoonTextureId = true, 0, 5, ""
		stars = sky
	end
	local space = CinematicGrade.shot("exit", 0)
	local sun = space.sun :: CinematicGrade.Sun
	Lighting.ClockTime, Lighting.GeographicLatitude = sun.clock, sun.latitude
	local toSun = Lighting:GetSunDirection()
	Lighting.ClockTime, Lighting.GeographicLatitude = kept.ClockTime, kept.GeographicLatitude
	local now = ""
	return {
		sun = toSun,
		shot = function(id)
			if dof then
				dof.Enabled = id == "ride" or id == "board"
				dof.FocusDistance = if id == "ride" then 9 else 17
			end
			if id == now then
				return
			end
			now = id
			local g = if id == "home" then space else CinematicGrade.shot("live", 0)
			grade.Brightness, grade.Contrast, grade.Saturation, grade.TintColor = g.brightness, g.contrast, g.saturation, g.tint
			if id == "home" then
				for k, v in g.space :: any do
					(Lighting :: any)[k] = v
				end
				Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(104, 120, 148), Color3.fromRGB(104, 120, 148) -- the planet's light on their undersides
				Lighting.ClockTime, Lighting.GeographicLatitude = sun.clock, sun.latitude
				Lighting.ExposureCompensation = kept.ExposureCompensation + g.exposure
				if air then
					air.Density, air.Haze = 0, 0
				end
				if stars then
					if map then
						map.Parent = nil
					end
					stars.Parent = Lighting
				end
			end
		end,
		release = function()
			for k, v in kept do
				(Lighting :: any)[k] = v
			end
			if air then
				air.Density, air.Haze = density, haze
			end
			if stars then
				stars:Destroy()
				if map then
					map.Parent = Lighting
				end
			end
			for _, e in { grade, bloom, dof } :: { Instance? } do
				if e then
					e:Destroy()
				end
			end
			if own and owned then
				own.Enabled = true
			end
		end,
	}
end

-- ===== the craft
type Rider = { dummy: Dummy.Dummy, since: number, seat: number }
local flying: { [Instance]: () -> () } = {}

local function add(folder: Instance)
	if folder.Name ~= "Ferry" or flying[folder] then
		return
	end
	local spot, born = folder:GetAttribute("Spot"), folder:GetAttribute("Born")
	if typeof(spot) ~= "Vector3" or typeof(born) ~= "number" then
		return
	end
	local ground = Rules.ground(spot)
	local low = ShipLight.lowQuality()
	local look = GuardianLook(nil)
	local model = look.model
	model.Name = "FerryLook"
	-- Only the local camera can walk under the keel. Cache panels once per arrival.
	local hull: { BasePart } = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(hull, part)
		end
	end
	local fading = false

	-- its seats, and who is in them
	local seats: { BasePart } = {}
	local source = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("DropCapsule"):FindFirstChild("Seat", true)
	for i = 1, Rules.SEATS do
		if source and source:IsA("BasePart") then
			local p = source:Clone()
			for _, c in p:GetChildren() do
				if not c:IsA("SurfaceAppearance") then
					c:Destroy()
				end
			end
			still(p)
			p.Parent = model
			seats[i] = p
		end
	end
	local riders: { [number]: Rider } = {}
	local film: { (dt: number, t: number, w: number, ship: CFrame) -> () } = {} -- one at most: yours

	-- the dust it stirs up, and its landing light
	local floor = Instance.new("Part")
	floor.Name, floor.Transparency, floor.Size = "Wash", 1, V(9, 0.4, 9)
	still(floor)
	floor.Parent = model
	local wash = Instance.new("ParticleEmitter")
	wash.Texture, wash.Rate, wash.Lifetime, wash.Speed = PUFF, 0, NumberRange.new(1.1, 2), NumberRange.new(20, 34)
	wash.EmissionDirection, wash.SpreadAngle, wash.Drag, wash.Acceleration = Enum.NormalId.Right, Vector2.new(6, 180), 1.6, V(0, 0.8, 0) -- it stays low: whoever climbs aboard has to see the craft
	wash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	wash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.8), NumberSequenceKeypoint.new(1, 1) })
	wash.Color, wash.LightInfluence, wash.Rotation, wash.RotSpeed, wash.Parent = ColorSequence.new(Color3.fromRGB(150, 122, 100)), 1, NumberRange.new(0, 360), NumberRange.new(-40, 40), floor
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Color, lamp.Range, lamp.Angle, lamp.Brightness, lamp.Shadows, lamp.Parent = Enum.NormalId.Bottom, Color3.fromRGB(215, 238, 255), 45, 70, 0, not low, look.heart
	model.Parent = Workspace

	local drive = SoundRecipes.play("GuardianDrive", look.heart, 1.2, 2)
	folder:GetAttributeChangedSignal("Born"):Connect(function() -- a pause is over
		born = folder:GetAttribute("Born") :: number
	end)

	local passed: { [string]: boolean } = {}
	local function once(name: string, recipe: string, at: number, t: number)
		if t >= at and not passed[name] then
			passed[name] = true
			if t < at + 1 then -- not for somebody who joined after it
				SoundRecipes.play(recipe, look.heart)
			end
		end
	end
	local hidden = false
	local step = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			born += dt
			return
		end
		local t = Workspace:GetServerTimeNow() - born
		local leaves = folder:GetAttribute("Leaves") :: number?
		local w = if leaves then t - leaves else math.min(-0.01, t - Rules.COMES - 90)
		local ship = ground * Rules.at(t, leaves)
		local far = film[1] == nil and (t < Rules.COMES - Rules.FLIES or w > Rules.T.space) -- not here yet, or out of sight
		if far ~= hidden then
			hidden = far
			model.Parent = if far then nil else Workspace
		end
		if film[1] and w >= Rules.T.space then
			film[1](dt, t, w, ship)
			return
		end
		local hover = Rules.hover(t, leaves)
		ship *= CFrame.new(0, 0.16 * hover * math.sin(t * 1.9), 0) * turn(0.008 * math.sin(t * 1.2), 0, 0.012 * hover * math.sin(t * 1.4))
		look.place(ship, FLY + (HANG - FLY) * hover, 0, 0.5 * math.sin(t * 0.4), 1)
		for i, p in seats do
			p.CFrame = ship * Rules.seat(i)
		end
		for _, r in riders do
			r.dummy.root.CFrame = ship * Rules.soldier(t - r.since, r.seat)
			Dummy.pose(r.dummy.joints, Rules.pose(t - r.since, w, r.seat))
		end
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else ship.Position
		local under = camera ~= nil and not film[1] and not far and (eye - ship.Position).Magnitude < 22
		if under or fading then
			for _, panel in hull do
				local d = panel.CFrame:PointToObjectSpace(eye):Abs() - panel.Size * 0.5
				local gap = math.max(d.X, d.Y, d.Z)
				panel.LocalTransparencyModifier = if under then 0.92 * math.clamp(1 - gap / 3, 0, 1) else 0
			end
			fading = under
		end
		local up = ship.Position.Y - spot.Y
		local near = math.clamp(1 - up / WASH_FROM, 0, 1)
		floor.CFrame = CFrame.new(ship.X, spot.Y + 0.6, ship.Z) * turn(0, 0, 0)
		wash.Rate = (if low then 10 else 22) * near * (if w > 0 then 1.6 else 1)
		lamp.Brightness = (if under then 1.6 else 5) * near
		jolt(0.12 * near + 0.03, ship.Position, 90)
		once("over", "GuardianPass", Rules.COMES - Rules.FLIES * 0.62, t)
		once("brake", "FerryBrake", Rules.COMES - 3.4, t)
		once("ready", "FerryReady", Rules.COMES - 0.3, t)
		if leaves then
			once("lift", "FerryLift", leaves, t)
			once("away", "GuardianPass", leaves + 1.1, t)
		end
		if film[1] then
			film[1](dt, t, w, ship)
		end
	end)

	-- ===== your own film
	local ending: (() -> ())? = nil
	local function play(seat: number)
		local shown, lit, rig = frame(), light(), CineCamera.take()
		local skipped: number? = nil
		local skip = SkipButton(function()
			if not skipped then
				skipped = os.clock()
				Net.fire("RideDone")
			end
		end)
		local line = Instance.new("TextLabel") -- while it waits for the others
		line.BackgroundTransparency, line.FontFace, line.TextSize, line.TextColor3, line.TextStrokeTransparency = 1, Fonts.display(), 22, CYAN, 0.6
		line.AnchorPoint, line.Position, line.Size, line.Text, line.Parent = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0.9, -34), UDim2.fromOffset(500, 30), "", skip
		local key, fill = Instance.new("Part"), Instance.new("PointLight") -- on him, from the evening's side; and in space on the back of the craft
		key.Name, key.Transparency, key.Size = "FilmKey", 1, Vector3.one
		still(key)
		fill.Shadows, fill.Parent, key.Parent = false, key, model
		local cut, nearer = "", Vector3.zero
		local stage: CFrame? = nil
		local set: Folder? = nil
		local planet: PlanetLayers.Planet? = nil
		local opened = os.clock()
		film[1] = function(dt, t, w, ship)
			local shot = Rules.shot(w, seat)
			local at = ship
			if shot.frame == "stage" then
				if not stage then -- the set for the last shot: DropFilm's, seen from behind
					local s = DropFilm.stage(lit.sun, Vector3.zero)
					local f = Instance.new("Folder")
					f.Name = "FerrySet"
					planet = PlanetLayers.hang(f, s * CFrame.new(Rules.PLANET) * turn(math.rad(42), 0, 0), DropFilm.PLANET_RADIUS, lit.sun, low)
					local mother = ReplicatedStorage.Assets:WaitForChild("LongWatchExterior"):Clone() :: Model
					mother:PivotTo(s * DropFilm.ship("left"))
					mother.Parent, f.Parent = f, Workspace
					set, stage = f, s
					wash.Rate, lamp.Brightness = 0, 0
				end
				at = (stage :: CFrame) * Rules.home(w)
				look.place(at, FLY, 0, 0, 1)
				for i, p in seats do
					p.CFrame = at * Rules.seat(i)
				end
				for _, r in riders do
					r.dummy.root.CFrame = at * Rules.soldier(t - r.since, r.seat)
					Dummy.pose(r.dummy.joints, Rules.pose(t - r.since, w, r.seat))
				end
			end
			local base = if shot.frame == "ground" then ground elseif shot.frame == "craft" then ship else stage :: CFrame
			local cf = base * shot.cf
			local basis = if shot.look then CFrame.lookAt(cf.Position, at.Position - V(0, 0.09 * (at.Position - cf.Position).Magnitude, 0)).Rotation else cf.Rotation
			if shot.id ~= cut then -- a new shot: never from behind or inside a hill, a crate or a wreck
				cut, nearer = shot.id, Vector3.zero
				if shot.frame == "ground" and not shot.look then
					local from = spot + V(0, 7, 0)
					local seen = Workspace:Raycast(from, cf.Position - from, solid)
					nearer = if seen then (from - cf.Position).Unit * ((cf.Position - seen.Position).Magnitude + 1.5) else nearer
				end
			end
			cf += nearer
			key.CFrame = at * (if shot.frame == "stage" then CFrame.new(-16, 20, 34) else CFrame.new(Rules.side(seat) * 13.5, 6.5, Rules.seat(seat).Z - 7))
			fill.Color, fill.Range, fill.Brightness = if shot.frame == "stage" then COOL else WARM, if shot.frame == "stage" then 60 else 22, if shot.id == "away" then 0 elseif shot.frame == "stage" then 2.2 else 1.2
			local now = Workspace:GetServerTimeNow()
			cf = rig.apply({ id = shot.id, pos = cf.Position, look = at.Position, basis = basis, mm = shot.mm, hand = shot.hand, rough = shot.id == "ride", focus = at.Position }, now, dt)
			lit.shot(shot.id)
			if planet then
				planet.step(cf.Position, w)
			end
			local waits = if w < 0 then folder:GetAttribute("Leaves") :: number? else nil
			line.Text = if waits and waits - t > Rules.CLIMB + 0.2 then `WAITING FOR YOUR SQUAD  {math.ceil(waits - t)}` else ""
			shown.bars(smooth(0, 0.6, os.clock() - opened))
			-- opens from black, dips on the way out of the air, ends in black
			shown.black(math.max(1 - smooth(0.02, 0.35, os.clock() - opened), 1 - smooth(0, 0.42, math.abs(w - Rules.T.space)), smooth(Rules.T.black - 0.5, Rules.T.black, w), if skipped then math.min(1, (os.clock() - skipped) / 0.15) else 0))
		end
		ending = function()
			ending = nil
			table.clear(film)
			skip:Destroy()
			key:Destroy()
			if set then
				set:Destroy()
			end
			lit.release()
			shown.release()
			rig.release(Vector3.zAxis * -1)
		end
	end
	local function seated(i: number)
		local id = folder:GetAttribute("Seat" .. i)
		if typeof(id) ~= "number" or riders[i] then
			return
		end
		local who = Players:GetPlayerByUserId(id)
		local dummy = Dummy.new(model, true, if who then ArmorRules.shown(who) else 1)
		if dummy then
			riders[i] = { dummy = dummy, since = folder:GetAttribute(`Seat{i}At`) :: number, seat = i }
			SoundRecipes.play("Aboard", look.heart)
		end
		if id == player.UserId then
			play(i)
		end
	end
	for i = 1, Rules.SEATS do
		folder:GetAttributeChangedSignal("Seat" .. i):Connect(function()
			seated(i)
		end)
		task.spawn(seated, i)
	end
	local home = player:GetAttributeChangedSignal("Riding"):Connect(function()
		if not player:GetAttribute("Riding") and ending then
			ending()
		end
	end)

	flying[folder] = function()
		home:Disconnect()
		step:Disconnect()
		if ending then
			ending()
		end
		SoundRecipes.fade(drive, 0.8)
		model:Destroy()
	end
end

local air = Workspace:WaitForChild("FriendlyAir")
air.ChildAdded:Connect(add)
air.ChildRemoved:Connect(function(folder)
	local stop = flying[folder]
	flying[folder] = nil
	if stop then
		stop()
	end
end)
for _, folder in air:GetChildren() do
	task.spawn(add, folder)
end
