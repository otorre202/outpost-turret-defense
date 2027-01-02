--!strict
-- The hall of honor: the six suits as statues larger than life, each on its pedestal under its own lamp. What you own is lit; what you don't
-- stands in the dark with a rim of its own light, and the next one breathes. On the steps at the far end, before the golden wings, the
-- last. Next to the first: you, in gold. E at a plate opens the suits (WristMenu).
-- Where: Rules/HallPlan. The hall itself and its lamps are part of the ship (tests/Tools/LongWatchBuild).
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
local GOLD, ICE = RGB(222, 168, 82), RGB(150, 196, 255)
local BIG, BIGGEST = 1.12, 1.42 -- how much larger than life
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

-- ship.Lamps.hall: SuitKey and Niche by who stands there, Apex for the last. ship.Lamps.passage: Pass_ and its X.
function HonorHall.build(room: Model, model: Model, low: boolean, steps: { Step })
	local ship = model:GetPivot()
	local lamps = model:WaitForChild("Lamps")
	local hall = Instance.new("Model")
	hall.Name, hall.Parent = "HonorHall", room
	local kit = ShowRoom.new(hall, ship)
	local function lamp(name: string): { light: Light, full: number }?
		local p = lamps.hall:FindFirstChild(name)
		local light = p and p:FindFirstChildWhichIsA("Light")
		return light and { light = light, full = light.Brightness }
	end

	-- light from above, through the eye of the dome, and dust in it
	local air = kit.part("Air", V(26, 18, 26), CFrame.new(Plan.CENTER + V(0, 10, 0)), ShowRoom.DARK)
	air.Transparency = 1
	local up, down, shaft = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	up.Parent, down.Parent, up.Position, down.Position = air, air, V(0, 12, 0), V(0, -9.5, 0)
	shaft.Attachment0, shaft.Attachment1, shaft.FaceCamera, shaft.LightEmission, shaft.LightInfluence, shaft.Width0, shaft.Width1 = up, down, true, 1, 0, 9, 17
	shaft.Color, shaft.Transparency, shaft.Parent = ColorSequence.new(ICE), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.88), NumberSequenceKeypoint.new(0.6, 0.96), NumberSequenceKeypoint.new(1, 1) }), air
	local dust = Instance.new("ParticleEmitter")
	dust.Texture, dust.Rate, dust.Lifetime, dust.Speed, dust.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", if low then 5 else 14, NumberRange.new(7, 12), NumberRange.new(0.1, 0.4), Vector2.new(180, 180)
	dust.Size, dust.Color, dust.LightEmission, dust.LightInfluence = NumberSequence.new(0.09), ColorSequence.new(RGB(255, 214, 150)), 1, 0
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Enabled, dust.Parent = false, air

	-- ===== who stands in it =====
	local suitAt: { [number]: number } = {}
	for tier, k in Plan.SUITS do
		suitAt[k] = tier
	end
	type Place = { k: number, tier: number?, keys: { { light: Light, full: number } }, rim: Light, name: TextLabel, line: TextLabel, note: TextLabel, prompt: ProximityPrompt }
	local places: { Place } = {}
	for _, k in { Plan.YOU, table.unpack(Plan.SUITS) } do
		local tier, stand, last = suitAt[k], Plan.stand(k), k == 0
		local suit = tier and ArmorRules.LIST[tier]
		local keys = {}
		for _, name in if last then { "Apex_Key", "Apex_Wall" } else { `SuitKey_{if tier then "S" .. tier else "YOU"}`, `Niche_{if tier then "S" .. tier else "YOU"}` } do
			table.insert(keys, lamp(name) :: any)
		end
		local tall = if last then 8 else 6.3
		local rim = kit.light("SpotLight", CFrame.lookAt(stand * V(0, tall + 1, 2), stand * V(0, tall * 0.45, 0)), if suit then suit.light else GOLD, 13, 5, 90)
		local plate = stand * (if last then CFrame.new(0, -1, -4.6) else CFrame.new(0, -0.62, -2.5))
		local back = kit.glass(plate.Position, (plate.Rotation * CFrame.new(0, 0.7, -1)).Position, 2.9, 1.16, 90)
		local function line(size: number, color: Color3, y: number, font: Font): TextLabel
			local t = kit.text(back, "", font, size, color, UDim2.fromOffset(6, y), UDim2.new(1, -12, 0, size + 4))
			t.TextXAlignment = Enum.TextXAlignment.Center
			return t
		end
		local spot = Instance.new("Attachment")
		spot.Parent = back.Parent and (back.Parent :: any).Parent
		spot.WorldPosition = ship * (plate * V(0, 2.4, 0)) -- where you look when you stand at it
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = "Look closer", 0, 8, false, spot
		prompt.Triggered:Connect(function()
			if WristMenu.suit then
				WristMenu.suit(tier or ArmorRules.shown(player))
			end
		end)
		table.insert(places, {
			k = k, tier = tier, keys = keys, rim = rim, prompt = prompt,
			name = line(36, ShowRoom.PALE, 4, ShowRoom.DISPLAY), line = line(21, RGB(196, 216, 228), 43, ShowRoom.BODY), note = line(25, ShowRoom.GOLD, 70, ShowRoom.DISPLAY),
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
				p.name.TextSize = if #p.name.Text > 13 then 26 else 36
				p.prompt.ObjectText, lit[p.k] = "Your suits", 1
				continue
			end
			local tier = p.tier :: number
			p.name.Text, p.line.Text, p.prompt.ObjectText = suit.word, `Armor {suit.armor}`, suit.word
			lit[p.k] = if tier <= best then 1 elseif tier == best + 1 then 0.5 else 0
			p.note.Text = if tier == ArmorRules.shown(player) then "YOU WEAR IT" elseif tier <= best then "YOURS" elseif level < suit.level then `LEVEL {suit.level}` else `{ShopRules.number(suit.points)} POINTS` .. (if suit.xenite > 0 then `  {suit.xenite} XENITE` else "")
			p.note.TextSize = if #p.note.Text > 15 then 19 else 25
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

	local way: { { at: number, part: BasePart, light: Light, on: boolean, full: number } } = {}
	for _, p in lamps.passage:GetChildren() do
		local x = p.Name:match("^Pass_(.+)$")
		local light = p:FindFirstChildWhichIsA("Light")
		if x and light then
			table.insert(way, { at = tonumber(x) :: number, part = p, light = light, on = false, full = light.Brightness })
		end
	end
	table.insert(steps, function(t)
		local camera = Workspace.CurrentCamera
		local at = camera and ship:PointToObjectSpace(camera.CFrame.Position) or Vector3.zero
		dust.Enabled = at.X > 55
		if at.X < 20 then
			return -- you can't see in from there
		end
		for _, l in way do -- the passage lights up before you
			local on = if at.Z > 20 then 1 - math.clamp((math.abs(at.X - l.at) - 5) / 9, 0, 1) else 0
			l.light.Brightness = l.full * (0.4 + 0.6 * on)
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
			for _, key in p.keys do
				key.light.Brightness = key.full * (if share == 1 then 1 elseif share == 0.5 then 0.4 + 0.2 * breath else 0.25)
			end
			p.rim.Brightness = if share == 0 then 2.4 else 5 * breath
		end
	end)
end

return HonorHall
