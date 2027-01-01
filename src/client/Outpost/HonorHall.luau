--!strict
-- The hall of honor: the way in off the hangar, the domed hall, and in it the six suits as statues larger than life, each in its niche under its
-- own lamp. What you own is lit; what you don't stands in the dark with a rim of its own light, and the next one breathes. On the steps
-- at the far end, before a golden sun, the last. Next to the first: you, in gold. E at a plate opens the suits (WristMenu).
-- Where: Rules/HallPlan. Kit: Assets.HallKit (blender Hall_Kit_v01, installed by tests/Tools/HallBuild).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local Plan = require(Shared.Rules:WaitForChild("HallPlan"))
local DropActor = require(Shared.Rules:WaitForChild("DropActor"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local SwordKit = require(Shared:WaitForChild("SwordKit"))
local Dummy = require(script.Parent:WaitForChild("Dummy"))
local ShowRoom = require(script.Parent:WaitForChild("ShowRoom"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local WristMenu = require(script.Parent:WaitForChild("WristMenu"))

local HonorHall = {}
local player = Players.LocalPlayer
local V, turn, RGB = Vector3.new, CFrame.Angles, Color3.fromRGB
local GOLD, WARM, ICE = RGB(222, 168, 82), RGB(255, 226, 184), RGB(150, 196, 255)
local LIT = RGB(255, 214, 160) -- on the front: the hangar's own light is cyan
local BIG, BIGGEST = 1.55, 2 -- how much larger than life
local NEAR = 62 -- studs from the middle: nobody sees it from further off
local SEES = 42 -- and from the door, in the hangar
local PROUD: DropActor.Pose = {
	Waist = V(3, 0, 0), Neck = V(4, 0, 0), LeftHip = V(3, 0, -7), RightHip = V(3, 0, 7), LeftKnee = V(-2, 0, 0), RightKnee = V(-2, 0, 0), LeftAnkle = V(0, 0, 7), RightAnkle = V(0, 0, -7),
	LeftShoulder = V(-4, 0, -13), RightShoulder = V(-4, 0, 13), LeftElbow = V(20, 0, 0), RightElbow = V(20, 0, 0),
}

type Step = (t: number, dt: number) -> ()

-- A soldier in this suit, set in stone: posed, then nothing on him moves any more. sword: he leans on it with both hands. metal: cast in one.
local function statue(room: Instance, tier: number, feet: CFrame, big: number, sword: boolean?, metal: Color3?): Model?
	while not room:IsDescendantOf(Workspace) do -- his joints only move in there
		task.wait()
	end
	local d = Dummy.new(room, true, tier)
	if not d then
		return nil
	end
	local root = d.root
	d.model.Name = "Statue"
	d.model:PivotTo(feet * CFrame.new(0, DropActor.reach(PROUD), 0) * root.CFrame:ToObjectSpace(d.model:GetPivot())) -- all of him: the joints only pull
	Dummy.pose(d.joints, PROUD)
	task.wait(0.5)
	if sword then
		local hilt = root.CFrame * CFrame.new(0, -0.95, -1.12) * turn(-math.pi / 2, 0, 0) -- between his feet, its point in the stone
		for side, along in { Right = 0, Left = 0.8 } do
			local arm = GunRig.getArm(d.model, side)
			if arm then
				local at = hilt * CFrame.new(0, 0, along)
				local up = -(at.Position - root.CFrame * V(if side == "Right" then 1.2 else -1.2, 1.2, 0)).Unit
				GunRig.solveArm(arm, CFrame.fromMatrix(at.Position, at.LookVector:Cross(up).Unit, up), root.CFrame:VectorToWorldSpace(V(if side == "Right" then 1 else -1, -0.7, 0.3)))
			end
		end
		task.wait(0.5)
		local blade = SwordKit.build(ArmorRules.LIST[tier].light)
		for _, p in blade:GetChildren() do
			local weld = p:FindFirstChildOfClass("Weld")
			if weld then
				(p :: BasePart).CFrame = hilt * weld.C0
				weld:Destroy()
			end
			p.Parent = d.model
		end
	end
	for _, p in d.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CastShadow = true, true
			if metal and p.Transparency < 1 then
				p.Material, p.Color, p.Reflectance = Enum.Material.Metal, metal, 0.12
				if p:IsA("MeshPart") then
					p.TextureID = ""
				end
			end
		end
	end
	for _, c in d.model:GetDescendants() do
		if c:IsA("Constraint") or c:IsA("Weld") or c:IsA("WeldConstraint") or c:IsA("Motor6D") or metal and c:IsA("SurfaceAppearance") then
			c:Destroy()
		end
	end
	d.model.PrimaryPart = nil -- or that part is the pivot
	d.model.WorldPivot = feet
	d.model:ScaleTo(big)
	d.model:PivotTo(feet)
	return d.model
end

function HonorHall.build(room: Model, ship: CFrame, steps: { Step })
	local kitFolder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("HallKit", 20)
	if not kitFolder then
		return
	end
	local hall = Instance.new("Model")
	hall.Name, hall.Parent = "HonorHall", room
	local kit = ShowRoom.new(hall, ship)
	local function put(name: string, at: CFrame): { [string]: BasePart }
		local made = {}
		for _, src in kitFolder:GetChildren() do
			local thing, kind = src.Name:match("^(%a+)_(%a+)$")
			if thing == name and src:IsA("BasePart") then
				local p = src:Clone()
				p.CFrame, p.Parent = ship * at * (src:GetAttribute("Seat") :: CFrame), hall
				made[kind] = p
			end
		end
		return made
	end

	-- ===== the way in =====
	local way, middle = Plan.WAY, CFrame.new(Plan.CENTER)
	put("Front", CFrame.new(Plan.FRONT, 0, Plan.CENTER.Z))
	local function write(words: string, size: number, wide: number, tall: number, at: Vector3) -- at: from the front's middle
		local face = kit.part("Hall sign", V(wide, tall, 0.02), CFrame.new(V(Plan.FRONT, 0, Plan.CENTER.Z) + at) * turn(0, math.pi / 2, 0), ShowRoom.DARK)
		face.Transparency = 1
		local word = kit.text(kit.face(face, 2), words, ShowRoom.DISPLAY, size, GOLD, UDim2.new(), UDim2.fromScale(1, 1))
		word.TextXAlignment, word.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
	end
	write("HALL OF HONOR", 42, 7, 1.3, V(-1.24, 11.02, 0))
	write("EARNED IN\nTHE FIELD", 17, 2.5, 1.3, V(0.18, 2.62, -7.22))
	kit.part("Hall sill", V(2.4, 0.04, way.wide + 0.2), CFrame.new(way.from + 0.6, 0.02, Plan.CENTER.Z), GOLD).Material = Enum.Material.DiamondPlate
	local door = { -- these burn while you can see the door from the hangar
		kit.light("SpotLight", CFrame.lookAt(V(Plan.FRONT - 9, 6.5, Plan.CENTER.Z - 2.6), V(Plan.FRONT, 9.6, Plan.CENTER.Z - 2.6)), LIT, 20, 6, 95),
		kit.light("SpotLight", CFrame.lookAt(V(Plan.FRONT - 4, 9.6, Plan.CENTER.Z - 7.2), V(Plan.FRONT + 0.3, 5, Plan.CENTER.Z - 7.2)), LIT, 14, 6, 70),
	}
	local lamps: { { at: number, part: BasePart, light: Light, on: boolean } } = {}
	local x = way.to - 7 * way.bay
	while x < way.to - 1 do
		local lamp = put("Pass", CFrame.new(x, 0, Plan.CENTER.Z)).Lamp
		local light = kit.light("PointLight", CFrame.new(x + 2.9, 7.6, Plan.CENTER.Z), WARM, 12, 0) -- under its trough
		table.insert(door, light)
		table.insert(lamps, { at = x + 2.5, part = lamp, light = light, on = false })
		x += way.bay
	end

	-- ===== the hall =====
	local suitAt: { [number]: number } = {}
	for tier, k in Plan.SUITS do
		suitAt[k] = tier
	end
	local glows: { [number]: BasePart } = {}
	for k = 0, 11 do
		local side = Plan.side(k)
		put("Rib", side)
		put("Vault", side)
		if k == 6 then
			put("Gate", side)
		elseif k ~= 0 and (suitAt[k] or k == Plan.YOU) then
			glows[k] = put("Niche", side).Glow
			local ground = kit.part("Niche floor", V(4, 0.04, 8), side * CFrame.new(Plan.APOTHEM + 2.3, -0.01, 0), RGB(19, 21, 27))
			ground.Material = Enum.Material.SmoothPlastic
		else
			put("Bay", side)
		end
	end
	for _, k in Plan.BANNERS do
		put("Banner", Plan.side(k))
		kit.light("SpotLight", CFrame.lookAt(Plan.side(k) * V(13, 1, 0), Plan.side(k) * V(20, 9, 0)), WARM, 18, 1.6, 50)
	end
	for _, name in { "Floor", "Eye", "Dais" } do
		put(name, middle)
	end
	glows[0] = put("Sun", middle).Glow

	-- light from above, through the eye, and dust in it
	local eye = kit.light("SpotLight", CFrame.new(Plan.CENTER + V(0, 27, 0)) * turn(-math.pi / 2, 0, 0), ICE, 40, 5, 46)
	eye.Shadows = not kit.low
	local up, down, shaft = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	up.Parent, down.Parent = eye.Parent, eye.Parent
	up.WorldPosition, down.WorldPosition = ship * (Plan.CENTER + V(0, 27, 0)), ship * (Plan.CENTER + V(0, 0.5, 0))
	shaft.Attachment0, shaft.Attachment1, shaft.FaceCamera, shaft.LightEmission, shaft.LightInfluence, shaft.Width0, shaft.Width1 = up, down, true, 1, 0, 9, 17
	shaft.Color, shaft.Transparency, shaft.Parent = ColorSequence.new(ICE), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(0.6, 0.95), NumberSequenceKeypoint.new(1, 1) }), eye.Parent
	local air = kit.part("Air", V(26, 18, 26), CFrame.new(Plan.CENTER + V(0, 10, 0)), ShowRoom.DARK)
	air.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Rate, dust.Lifetime, dust.Speed, dust.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", if kit.low then 5 else 14, NumberRange.new(7, 12), NumberRange.new(0.1, 0.4), Vector2.new(180, 180)
	dust.Size, dust.Color, dust.LightEmission, dust.LightInfluence = NumberSequence.new(0.09), ColorSequence.new(RGB(255, 214, 150)), 1, 0
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Enabled, dust.Parent = false, air
	for _, k in { 2, 4, 8, 10 } do -- so the vault doesn't drown
		kit.light("PointLight", Plan.side(k) * CFrame.new(11, 15, 0), RGB(140, 170, 215), 22, 0.9)
	end

	-- ===== who stands in it =====
	type Place = { k: number, tier: number?, key: Light, rim: Light, name: TextLabel, line: TextLabel, note: TextLabel, prompt: ProximityPrompt }
	local places: { Place } = {}
	for _, k in { Plan.YOU, table.unpack(Plan.SUITS) } do
		local tier, stand, last = suitAt[k], Plan.stand(k), k == 0
		local suit = tier and ArmorRules.LIST[tier]
		local ground = stand * CFrame.new(0, -Plan.TOP, 0)
		local plinth = put("Plinth", ground)
		plinth.Glow.Color = if suit then suit.light else GOLD
		if last then -- his feet are further apart
			for _, p in plinth do
				p.Size *= V(1.3, 1, 1.3)
			end
		end
		glows[k].Color = if suit then suit.light else GOLD
		local tall = if last then 11 else 8.6
		local from = stand * V(0, tall + 4, -9)
		local key = kit.light("SpotLight", CFrame.lookAt(from, stand * V(0, tall * 0.52, 0)), WARM, 26, 8, if last then 52 else 44)
		key.Shadows = not kit.low
		local rim = kit.light("SpotLight", CFrame.lookAt(stand * V(0, tall + 1.5, 3), stand * V(0, tall * 0.45, 0)), if suit then suit.light else GOLD, 16, 5, 90)
		local plate = Plan.plate(k)
		put("Plaque", plate)
		local card = kit.part("Plate", V(3.3, 1.3, 0.02), plate * CFrame.new(-0.16, 2.41, 0) * turn(0, math.pi / 2, 0) * turn(math.rad(60), 0, 0), ShowRoom.DARK)
		local gui = kit.face(card, 1.1)
		gui.PixelsPerStud = 90
		local function line(size: number, color: Color3, y: number, font: Font): TextLabel
			local t = kit.text(gui, "", font, size, color, UDim2.fromOffset(6, y), UDim2.new(1, -12, 0, size + 4))
			t.TextXAlignment = Enum.TextXAlignment.Center
			return t
		end
		local spot = Instance.new("Attachment")
		spot.Parent = card
		spot.WorldPosition = ship * (plate * V(1.6, 4.4, 0)) -- where you look when you stand at it
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = "Look closer", 0, 9, false, spot
		prompt.Triggered:Connect(function()
			if WristMenu.suit then
				WristMenu.suit(tier or ArmorRules.shown(player))
			end
		end)
		table.insert(places, {
			k = k, tier = tier, key = key, rim = rim, prompt = prompt,
			name = line(40, ShowRoom.PALE, 6, ShowRoom.DISPLAY), line = line(23, RGB(196, 216, 228), 50, ShowRoom.BODY), note = line(27, GOLD, 80, ShowRoom.DISPLAY),
		})
		if suit then
			task.spawn(statue, hall, tier :: number, ship * stand, if last then BIGGEST else BIG, last)
		end
	end

	-- you, in gold, in what you wear
	local mine: Model? = nil
	local making = 0
	local function me()
		making += 1
		local this = making
		local cast = statue(hall, ArmorRules.shown(player), ship * Plan.stand(Plan.YOU), BIG, false, GOLD)
		if this ~= making then
			if cast then
				cast:Destroy()
			end
			return
		end
		if mine then
			mine:Destroy()
		end
		mine = cast
	end
	local lit: { [number]: number } = {} -- 1 yours, 0.5 next, 0 not yet
	local function tell()
		local best, level = ArmorRules.tier(player:GetAttribute("SuitTier")), (player:GetAttribute("Level") or 1) :: number
		for _, p in places do
			local suit = p.tier and ArmorRules.LIST[p.tier]
			if not suit then
				p.name.Text, p.line.Text, p.note.Text = string.upper(player.DisplayName), `Level {level} {ArmorRules.LIST[best].word:lower()}`, "YOUR PLACE"
				p.name.TextSize = if #p.name.Text > 13 then 28 else 40
				p.prompt.ObjectText, lit[p.k] = "Your suits", 1
				continue
			end
			local tier = p.tier :: number
			p.name.Text, p.line.Text, p.prompt.ObjectText = suit.word, `Armor {suit.armor}`, suit.word
			lit[p.k] = if tier <= best then 1 elseif tier == best + 1 then 0.5 else 0
			p.note.Text = if tier == ArmorRules.shown(player) then "YOU WEAR IT" elseif tier <= best then "YOURS" elseif level < suit.level then `LEVEL {suit.level}` else `{ShopRules.number(suit.points)} POINTS` .. (if suit.xenite > 0 then `  {suit.xenite} XENITE` else "")
			p.note.TextSize = if #p.note.Text > 15 then 20 else 27
			p.note.TextColor3 = if tier <= best then ShowRoom.GREEN else ShowRoom.GOLD
		end
	end
	for _, name in { "SuitTier", "SuitShown", "Level" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			tell()
			if name ~= "Level" then
				me()
			end
		end)
	end
	tell()
	task.spawn(me)

	-- ===== only while somebody is near =====
	local here: boolean?, seen: boolean? = nil, nil
	local lights: { Light } = {}
	for _, p in places do
		if p.k == 0 then -- you see the last one from the hangar, at the end of the passage
			table.insert(door, p.key)
			table.insert(door, p.rim)
		end
	end
	for _, d in hall:GetDescendants() do
		if d:IsA("Light") and not table.find(door, d) then
			table.insert(lights, d)
		end
	end
	table.insert(steps, function(t)
		local camera = Workspace.CurrentCamera
		local at = camera and ship:PointToObjectSpace(camera.CFrame.Position) or Vector3.zero
		local near = (at - Plan.CENTER).Magnitude < NEAR
		local sees = near or (at - V(way.from, 0, Plan.CENTER.Z)).Magnitude < SEES
		if sees ~= seen then
			seen = sees
			for _, l in door do
				l.Enabled = sees
			end
		end
		if near ~= here then
			here, dust.Enabled = near, near
			for _, l in lights do
				l.Enabled = near
			end
		end
		if not sees then
			return
		end
		for _, l in lamps do -- the passage lights up before you
			local on = 1 - math.clamp((math.abs(at.X - l.at) - 5) / 9, 0, 1)
			l.part.Transparency, l.light.Brightness = 0.5 - 0.5 * on, 0.45 + 1.15 * on
			if (on > 0.5) ~= l.on then
				l.on = on > 0.5
				if l.on then
					SoundRecipes.play("HallLamp", l.part)
				end
			end
		end
		for _, p in places do
			local share = lit[p.k]
			local breath = if share == 0.5 then 0.55 + 0.45 * math.sin(t * 1.6) else 1
			p.key.Brightness = if share == 1 then 8 elseif share == 0.5 then 1.6 + 1.6 * breath else 0.7
			p.rim.Brightness = if share == 0 then 2.4 else 5 * breath
			glows[p.k].Transparency = if share == 0 then 0.7 else 0.35 * (1 - breath)
		end
	end)
end

return HonorHall
