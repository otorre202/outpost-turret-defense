--!strict
-- Where a bolt ends: a splash of its plasma, sparks off the surface, a glowing spot that cools, and dust in the color of the ground.
-- On armour more sparks and no dust. A fixed number of them, used in turn, because guns fire all the time.
-- And its sound: a thud, a ring off metal, a splash. A body has its own (RobotSpawner's EnemyHit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio", 10)) :: any
local curve = Sheets.curve

local MANY, FAR = 14, 220 -- at once; studs away: too small to see
local ENEMIES = { ActiveRobots = true, EnemyArmor = true, EnemyAir = true }
local WHITE = Color3.new(1, 1, 1)
local METAL = { [Enum.Material.Metal] = true, [Enum.Material.DiamondPlate] = true, [Enum.Material.CorrodedMetal] = true }

-- Pro Sound Effects' Roblox library, like SoundRecipes. from: where the hit is in the clip, in milliseconds (GetWaveformAsync).
type Voice = { clips: { Sound }, volume: number, pitch: number }
local function voice(ids: { number }, volume: number, pitch: number, from: number?): Voice
	local clips = {}
	for i, id in ids do
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s:SetAttribute("StartMs", from or 0)
		clips[i] = s
	end
	return { clips = clips, volume = volume, pitch = pitch }
end
local HEARD = 90 -- studs away
-- Each peaks near 0.2 at 15 studs, like EnemyHit there; your own shot is 0.5.
local GROUND = voice({ 9118598240, 9118597467, 9118597103 }, 0.18, 1.15) -- Rock Hit Dirt Impact 12, 6 and 3
local PLATE = voice({ 9125668371 }, 0.3, 1.7, 150) -- Metal File Cabinet Body Impact 13, high
local WATER = voice({ 9117946641, 9117946851 }, 1, 1.2) -- Puddle Stomps 3 and 5
task.spawn(function()
	local all = {}
	for _, v in { GROUND, PLATE, WATER } do
		table.move(v.clips, 1, #v.clips, #all + 1, all)
	end
	ContentProvider:PreloadAsync(all)
end)

type Spot = { part: Part, splash: ParticleEmitter, sparks: ParticleEmitter, spot: ParticleEmitter, dust: ParticleEmitter, light: PointLight, used: number }
local spots: { Spot }, turn = {}, 0

local function make(): Spot
	local part = Instance.new("Part") -- its top is where the surface faces
	part.Name, part.Size, part.Transparency, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = "Impact", Vector3.one * 0.05, 1, true, false, false, false, false
	part.Parent = Workspace
	local at = Instance.new("Attachment")
	at.Parent = part
	local light = Instance.new("PointLight")
	light.Shadows, light.Enabled, light.Parent = false, false, at
	return {
		part = part, light = light, used = 0,
		splash = Sheets.emitter(at, Sheets.SMOKE_GLOW, {
			Lifetime = NumberRange.new(0.16, 0.24), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(35, 35), Rotation = NumberRange.new(0, 360), Size = curve({ 0, 0.4, 0.25, 1.1, 1, 1.4 }),
			LightEmission = 1, LightInfluence = 0, Brightness = 2.4, Transparency = curve({ 0, 0.05, 0.4, 0.35, 1, 1 }), ZOffset = 0.4,
		}),
		sparks = Sheets.emitter(at, Sheets.SPARK, {
			Lifetime = NumberRange.new(0.14, 0.42), Speed = NumberRange.new(14, 40), SpreadAngle = Vector2.new(62, 62), Size = curve({ 0, 0.3, 1, 0 }), Squash = NumberSequence.new(2.2), Orientation = Enum.ParticleOrientation.VelocityParallel,
			Acceleration = Vector3.new(0, -70, 0), Drag = 2, LightEmission = 1, LightInfluence = 0, Brightness = 3,
		}),
		spot = Sheets.emitter(at, Sheets.SCORCH_GLOW, {
			Lifetime = NumberRange.new(0.7), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Rotation = NumberRange.new(0, 360), Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Size = NumberSequence.new(1.3),
			LightEmission = 1, LightInfluence = 0, Brightness = 1.5, Transparency = curve({ 0, 0.1, 0.4, 0.5, 1, 1 }), ZOffset = 0.1,
		}),
		dust = Sheets.emitter(at, Sheets.SMOKE, {
			Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(3, 9), SpreadAngle = Vector2.new(24, 24), Drag = 4, Acceleration = Vector3.new(0.6, -1, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
			Size = curve({ 0, 0.3, 0.3, 0.9, 1, 1.5 }), LightInfluence = 1, Transparency = curve({ 0, 0.45, 0.3, 0.65, 1, 1 }),
		}),
	}
end

return function(hit: RaycastResult, color: Color3, soft: boolean?) -- soft: a shot at you, it must not blind you
	local camera = Workspace.CurrentCamera
	local far = if camera then (camera.CFrame.Position - hit.Position).Magnitude else math.huge
	if far > FAR then
		return
	end
	turn = turn % MANY + 1
	local s = spots[turn] or make()
	spots[turn] = s
	local up = hit.Normal
	s.part.CFrame = CFrame.lookAlong(hit.Position + up * 0.06, up:Cross(if math.abs(up.X) > 0.9 then Vector3.zAxis else Vector3.xAxis), up)
	local thing: Instance? = hit.Instance
	local armour, body = false, false
	while thing and thing ~= Workspace do
		body = body or thing:FindFirstChildOfClass("Humanoid") ~= nil
		if ENEMIES[thing.Name] then
			armour = true
			break
		end
		thing = thing.Parent
	end
	local wet = hit.Material == Enum.Material.Water
	if far < HEARD and not body then
		local v = if wet then WATER elseif armour or METAL[hit.Material] then PLATE else GROUND
		GameAudio.play(v.clips[math.random(#v.clips)], { at = s.part, volume = v.volume, pitch = v.pitch * (0.92 + math.random() * 0.16), cooldown = 0.06 })
	end
	local share = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1
	local hot = ColorSequence.new(WHITE:Lerp(color, 0.25), color)
	s.splash.Color, s.sparks.Color, s.spot.Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color), hot, ColorSequence.new(color)
	s.splash:Emit(if soft then 1 else 2)
	s.sparks:Emit(math.ceil((if armour then 12 else 6) * share))
	if not armour then
		s.spot:Emit(1)
		local tint = if wet then WHITE elseif hit.Instance:IsA("Terrain") then Workspace.Terrain:GetMaterialColor(hit.Material):Lerp(WHITE, 0.35) else (hit.Instance :: BasePart).Color:Lerp(Color3.fromRGB(170, 165, 158), 0.6)
		s.dust.Color = ColorSequence.new(tint)
		s.dust:Emit(math.ceil(2 * share))
	end
	s.light.Color, s.light.Range, s.light.Brightness, s.light.Enabled = color, 9, if soft then 0.8 else 1.6, true
	s.used += 1
	local mine = s.used
	task.delay(0.07, function()
		if s.used == mine then
			s.light.Enabled = false
		end
	end)
end
