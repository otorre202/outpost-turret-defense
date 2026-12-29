--!strict
-- Where a bolt ends: a splash of its plasma, sparks off the surface, a glowing spot that cools, and dust in the color of the ground.
-- What the enemy fires hits harder: a trooper's bolt kicks the ground up, a gunship's is a small shell. Close by, you feel it.
-- On armour more sparks and no dust. A fixed number of them, used in turn, because guns fire all the time.
-- And its sound: a thud, a ring off metal, a splash. A body has its own (RobotSpawner's STRUCK).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local Grime = require(script.Parent:WaitForChild("Grime"))
local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local curve = Sheets.curve

-- Yours, a trooper's, a gunship's. scale: of the pictures. shake: studs, up to `felt` studs away.
type Weight = { scale: number, sparks: number, dust: number, glow: number, range: number, light: number, cue: string?, shake: number, felt: number }
local WEIGHTS: { Weight } = {
	{ scale = 1, sparks = 6, dust = 2, glow = 0.7, range = 9, light = 1.6, shake = 0, felt = 1 },
	{ scale = 1.8, sparks = 12, dust = 5, glow = 1.3, range = 13, light = 1.8, cue = "BoltHit", shake = 0.22, felt = 20 },
	{ scale = 3.6, sparks = 22, dust = 6, glow = 2.4, range = 22, light = 3, cue = "ShipBoltHit", shake = 0.8, felt = 60 },
}

local MANY, FAR = 12, 220 -- at once; studs away: too small to see
local ENEMIES = { ActiveRobots = true, EnemyArmor = true, EnemyAir = true }
local WHITE = Color3.new(1, 1, 1)
local METAL = { [Enum.Material.Metal] = true, [Enum.Material.DiamondPlate] = true, [Enum.Material.CorrodedMetal] = true }

-- Pro Sound Effects' Roblox library, like SoundRecipes.
local HEARD = 90 -- studs away
-- Each peaks near 0.2 at 15 studs, like a hit on a body there.
type Voice = { set: Takes.Set, volume: number, pitch: number }
local GROUND: Voice = { volume = 0.15, pitch = 1.15, set = Takes.new({ -- Rock Hit Dirt Impact 12, 3, 4, 7 and 11
	{ id = 9118598240, loud = 0.221 }, { id = 9118597103, loud = 0.132 }, { id = 9118597117, loud = 0.072 }, { id = 9118597462, loud = 0.088 }, { id = 9118598018, loud = 0.047 },
}) }
local PLATE: Voice = { volume = 0.3, pitch = 1.6, set = Takes.new({ -- Metal File Cabinet Body Impact 13, Metal Impacts Hard Clanking Hits 12 and 11, Metal Plate Impact Manhole Hit 2: high
	{ id = 9125668371, from = 0.15, loud = 0.238 }, { id = 9116711303, loud = 0.236 }, { id = 9116711279, from = 0.07, loud = 0.184 }, { id = 9116751108, loud = 0.215 },
}) }
local WATER: Voice = { volume = 1, pitch = 1.2, set = Takes.new({ -- Puddle Stomps 3, 5, 2 and 6
	{ id = 9117946641, loud = 0.008 }, { id = 9117946851, loud = 0.006 }, { id = 9117946658, from = 0.03, loud = 0.01 }, { id = 9117946863, from = 0.02, loud = 0.008 },
}) }
for _, v in { GROUND, PLATE, WATER } do
	Takes.hold(v.set.clips)
end

type Spot = { part: Part, splash: ParticleEmitter, sparks: ParticleEmitter, spot: ParticleEmitter, dust: ParticleEmitter, clods: ParticleEmitter, oil: ParticleEmitter, light: PointLight, used: number }
local spots: { { Spot } }, turn = { {}, {}, {} }, { 0, 0, 0 } -- for each weight its own

local function make(w: Weight): Spot
	local k = w.scale
	local function big(points: { number }): NumberSequence
		for i = 2, #points, 2 do
			points[i] *= k
		end
		return curve(points)
	end
	local part = Instance.new("Part") -- its top is where the surface faces
	part.Name, part.Size, part.Transparency, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = "Impact", Vector3.one * 0.05, 1, true, false, false, false, false
	part.Parent = Workspace
	local at = Instance.new("Attachment")
	at.Parent = part
	local light = Instance.new("PointLight")
	light.Shadows, light.Enabled, light.Parent = false, false, at
	return {
		part = part, light = light, used = 0,
		clods = Grime.drops(at, Color3.new(), 0.2 * k ^ 0.6, 17 * k ^ 0.6, 38), oil = Grime.drops(at, Color3.fromRGB(15, 14, 12), 0.24, 20, 34),
		splash = Sheets.emitter(at, Sheets.SMOKE_GLOW, {
			Lifetime = NumberRange.new(0.16, 0.24), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(35, 35), Rotation = NumberRange.new(0, 360), Size = big({ 0, 0.4, 0.25, 1.1, 1, 1.4 }),
			LightEmission = 1, LightInfluence = 0, Brightness = 2.4, Transparency = curve({ 0, 0.05, 0.4, 0.35, 1, 1 }), ZOffset = 0.4,
		}),
		sparks = Sheets.emitter(at, Sheets.SPARK, {
			Lifetime = NumberRange.new(0.14, 0.42), Speed = NumberRange.new(14 * k ^ 0.5, 40 * k ^ 0.5), SpreadAngle = Vector2.new(62, 62), Size = curve({ 0, 0.3 * k ^ 0.5, 1, 0 }), Squash = NumberSequence.new(2.2), Orientation = Enum.ParticleOrientation.VelocityParallel,
			Acceleration = Vector3.new(0, -70, 0), Drag = 2, LightEmission = 1, LightInfluence = 0, Brightness = 3,
		}),
		spot = Sheets.emitter(at, Sheets.SCORCH_GLOW, {
			Lifetime = NumberRange.new(w.glow), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Rotation = NumberRange.new(0, 360), Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Size = NumberSequence.new(1.3 * k),
			LightEmission = 1, LightInfluence = 0, Brightness = 1.5, Transparency = curve({ 0, 0.1, 0.4, 0.5, 1, 1 }), ZOffset = 0.1,
		}),
		dust = Sheets.emitter(at, Sheets.SMOKE, {
			Lifetime = NumberRange.new(0.35 * k ^ 0.3, 0.7 * k ^ 0.3), Speed = NumberRange.new(3 * k, 9 * k), SpreadAngle = Vector2.new(24, 24), Drag = 4, Acceleration = Vector3.new(0.6, -1, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
			Size = big({ 0, 0.3, 0.3, 0.9, 1, 1.5 }), LightInfluence = 1, Transparency = curve({ 0, 0.45, 0.3, 0.65, 1, 1 }),
		}),
	}
end

-- enemy: 1 a trooper's, 2 a gunship's. nil: ours.
return function(hit: RaycastResult, color: Color3, enemy: number?)
	local camera = Workspace.CurrentCamera
	local far = if camera then (camera.CFrame.Position - hit.Position).Magnitude else math.huge
	if far > FAR then
		return
	end
	local own = Players.LocalPlayer.Character
	local soft = enemy ~= nil and own ~= nil and hit.Instance:IsDescendantOf(own) -- in your own face: it must not blind you (Hurt does the rest)
	local kind = if enemy and not soft then enemy + 1 else 1
	local w = WEIGHTS[kind]
	turn[kind] = turn[kind] % MANY + 1
	local s = spots[kind][turn[kind]] or make(w)
	spots[kind][turn[kind]] = s
	local up = hit.Normal
	s.part.CFrame = CFrame.lookAlong(hit.Position + up * 0.06, up:Cross(if math.abs(up.X) > 0.9 then Vector3.zAxis else Vector3.xAxis), up)
	local thing: Instance? = hit.Instance
	local armour, body, robot = false, false, false
	while thing and thing ~= Workspace do
		body = body or thing:FindFirstChildOfClass("Humanoid") ~= nil
		if ENEMIES[thing.Name] then
			armour, robot = true, thing.Name == "ActiveRobots"
			break
		end
		thing = thing.Parent
	end
	local wet = hit.Material == Enum.Material.Water
	if far < HEARD and not body then
		local v = if wet then WATER elseif armour or METAL[hit.Material] then PLATE else GROUND
		Takes.play(v.set, { at = s.part, volume = v.volume, pitch = v.pitch, spread = 0.08, every = 0.06 })
	end
	if w.cue and not body and far < 160 then
		SoundRecipes.play(w.cue, s.part)
	end
	if w.shake > 0 then
		jolt(w.shake, hit.Position, w.felt)
	end
	local share = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1
	local hot = ColorSequence.new(WHITE:Lerp(color, 0.25), color)
	s.splash.Color, s.sparks.Color, s.spot.Color = ColorSequence.new(color:Lerp(WHITE, 0.3), color), hot, ColorSequence.new(color)
	s.splash:Emit(if soft then 1 else 2)
	s.sparks:Emit(math.ceil((if armour then math.max(12, w.sparks) else w.sparks) * share))
	if not armour then
		s.spot:Emit(1)
		local tint = if wet then WHITE elseif hit.Instance:IsA("Terrain") then Workspace.Terrain:GetMaterialColor(hit.Material):Lerp(WHITE, 0.35) else (hit.Instance :: BasePart).Color:Lerp(Color3.fromRGB(170, 165, 158), 0.6)
		s.dust.Color = ColorSequence.new(tint)
		s.dust:Emit(math.ceil(w.dust * share))
		if hit.Instance:IsA("Terrain") and not wet then
			s.clods.Color = ColorSequence.new(tint:Lerp(Color3.new(), 0.5))
			s.clods:Emit(math.ceil(w.dust * 1.6 * share))
		end
	elseif robot then
		s.oil:Emit(math.ceil(5 * share))
		if math.random() < 0.3 and far < 90 then
			Grime.puddle(hit.Position + up * 1.5, 0.9 + math.random())
		end
	end
	s.light.Color, s.light.Range, s.light.Brightness, s.light.Enabled = color, w.range, if soft then 0.8 else w.light, true
	s.used += 1
	local mine = s.used
	task.delay(if kind == 3 then 0.12 else 0.07, function()
		if s.used == mine then
			s.light.Enabled = false
		end
	end)
end
