--!strict
-- Something bursting, in layers: flash, fireball, jets, sparks, dust along the ground, soot with the fire's light in it, pale smoke, embers, and
-- what it leaves on the ground. The mortar's, the grenade's and the launcher's plasma, or fire. How it behaves in time: BlastRules.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ring = require(script.Parent:WaitForChild("Ring"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local Grime = require(script.Parent:WaitForChild("Grime"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("BlastRules"))

local V, R3 = Vector3.new, Color3.fromRGB
local emitter, curve = Sheets.emitter, Sheets.curve
local AROUND = Vector2.new(8, 180) -- with Right for its way out: a flat ring
local PEAK = 14 -- the light's Brightness
local CALM = 0.5 -- plasma's share of a fire's flash, light and sparks: a short, tight burst, not a blue bonfire (owner, 2026-12-25)
local BUSY = 3 -- this many at once: the rest go without the fine layers

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }

local flare = Instance.new("ColorCorrectionEffect") -- the whole view, for two frames
flare.Name, flare.Enabled, flare.Parent = "BlastFlare", false, Lighting
local flared, active = 0, 0
local marks: { BasePart } = {}

local function ghost(name: string, size: Vector3, at: CFrame): Part -- carries lights and emitters, never in the way
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = name, size, at, 1, true, false, false, false, false, Workspace
	return p
end

local function point(spot: Part, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position, a.Parent = at, spot
	return a
end

-- The body of it standing on the ground, its foot at `at`: fire that ends as soot, or plasma that ends as thin vapour. width: studs across when it is full.
local function body(spot: Part, at: Vector3, width: number, turn: number, hot: boolean?, veil: number)
	local life, sizes = 1.1, {}
	for _, u in { 0, 0.02, 0.05, 0.08, 0.12, 0.17, 0.24, 0.35, 0.6, 1 } do
		table.insert(sizes, u)
		table.insert(sizes, width * Rules.size(u * life) * (1 + 0.12 * u))
	end
	Sheets.film(point(spot, at + V(0, width * (Rules.START / 2 - 0.04), 0)), if hot then Sheets.FIREBALL else Sheets.PLASMA, life, {
		Size = curve(sizes), Speed = NumberRange.new(Rules.lift(width)), Drag = Rules.DRAG, SpreadAngle = Vector2.zero, Acceleration = V(0, if hot then 60 else 20, 0), Rotation = NumberRange.new(turn), LightInfluence = 0, ZOffset = 1.5,
		LightEmission = if hot then 0.04 else 0.24, Brightness = if hot then 1 else 1.12,
		Color = ColorSequence.new(if hot then { ColorSequenceKeypoint.new(0, R3(255, 246, 232)), ColorSequenceKeypoint.new(0.4, R3(255, 240, 224)), ColorSequenceKeypoint.new(0.62, R3(196, 186, 178)), ColorSequenceKeypoint.new(1, R3(160, 154, 150)) } else { ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)) }), -- the fire's own colours, then soot no brighter than the smoke's
	}, (if hot then 0.04 else 0.14) + 0.32 * veil, if hot then 0.81 else 0.67)
end

-- Smoke as thick as these numbers say, or thinner the closer it is to your eyes: you have to see who is shooting at you.
local function smoky(points: { number }, veil: number): NumberSequence
	for i = 2, #points, 2 do
		points[i] = 1 - (1 - points[i]) * (1 - Rules.VEIL * veil)
	end
	return curve(points)
end

-- A puff of soot, and the fire's light in it: two pictures that fly as one.
local function soot(spot: Part, radius: number, side: number, veil: number)
	local life, turn, up = (2.5 + math.random()) * (1 - 0.5 * veil), math.random(0, 359), radius * (0.5 + 0.35 * math.random())
	local at = point(spot, V(math.cos(side) * radius * 0.45, radius * (0.35 + 0.35 * math.random()), math.sin(side) * radius * 0.45))
	local from, to = radius * (0.75 + 0.3 * math.random()), radius * (1.7 + 0.5 * math.random())
	local same = {
		Lifetime = NumberRange.new(life), Speed = NumberRange.new(up), Drag = 1.25, SpreadAngle = Vector2.zero, Acceleration = V(2, 0, 0.5), Rotation = NumberRange.new(turn), RotSpeed = NumberRange.new(if turn > 180 then 9 else -9),
		Size = curve({ 0, from, 0.25, from + (to - from) * 0.6, 1, to }),
	}
	local dark, lit = emitter(at, Sheets.SMOKE, same), emitter(at, Sheets.SMOKE_GLOW, same)
	dark.Color, dark.LightInfluence, dark.Transparency = ColorSequence.new(Sheets.SOOT), 0.5, smoky({ 0, 1, 0.14, 0.32, 0.6, 0.55, 1, 1 }, veil)
	lit.Color, lit.LightEmission, lit.LightInfluence, lit.Brightness, lit.ZOffset = ColorSequence.new(R3(255, 140, 55), R3(255, 70, 20)), 1, 0, 1.2, 0.3
	lit.Transparency = smoky({ 0, 1, 0.085, 0.23, 0.21, 0.82, 0.32, 1, 1, 1 }, veil)
	dark:Emit(1)
	lit:Emit(1)
end

-- The burn on the ground, and the cracks in it that still glow. Lies on the slope.
local function scorch(at: Vector3, up: Vector3, radius: number, color: Color3, hot: boolean?)
	local spot = ghost("Scorch", V(1, 1, 1), CFrame.lookAlong(at, up:Cross(if math.abs(up.X) > 0.9 then Vector3.zAxis else Vector3.xAxis), up))
	local flat = { Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Rotation = NumberRange.new(math.random(0, 359)), ZOffset = 0.8 }
	local burn, glow = emitter(point(spot, V(0, 0.15, 0)), Sheets.SCORCH, flat), emitter(point(spot, V(0, 0.2, 0)), Sheets.SCORCH_GLOW, flat)
	burn.Lifetime, burn.Size, burn.LightInfluence, burn.Transparency = NumberRange.new(28), NumberSequence.new(radius * 2.2), 1, curve({ 0, 0, 0.88, 0.1, 1, 1 })
	glow.Lifetime, glow.Size, glow.LightInfluence, glow.LightEmission, glow.Brightness = NumberRange.new(1.8), NumberSequence.new(radius * 1.7), 0, 1, 1.1
	glow.Color, glow.Transparency = ColorSequence.new(color, if hot then R3(150, 35, 5) else R3(43, 86, 175)), curve({ 0, 0.1, 0.3, 0.45, 1, 1 })
	burn:Emit(1)
	glow:Emit(1)
	table.insert(marks, spot)
	if #marks > Rules.SCORCHES then
		table.remove(marks, 1):Destroy()
	end
	task.delay(28, function()
		local i = table.find(marks, spot)
		if i then
			table.remove(marks, i)
			spot:Destroy()
		end
	end)
end

-- radius: studs the ring runs out to. afar: you watch it from above, so it sounds as loud as from close by and nothing shakes.
-- hot: burning, not plasma.
return function(at: Vector3, radius: number, afar: boolean?, hot: boolean?, plasmaGrenade: boolean?)
	local down = Workspace:Raycast(at + V(0, 3, 0), V(0, -3 - radius * 0.6, 0), ground)
	local floor = if down then down.Position else at -- in the air there is no dust, no ring and no burn
	local spot = ghost("Blast", V(5, 1, 5), CFrame.new(floor))
	active += 1
	local fine = active <= BUSY
	local few = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1
	local function some(n: number): number
		return math.ceil(n * few)
	end
	local force = if hot then 1 elseif plasmaGrenade then 0.68 else CALM
	local color, core = if hot then R3(255, 128, 40) else R3(70, 225, 255), if hot then R3(255, 238, 205) else R3(225, 250, 255)

	-- the first frame
	emitter(point(spot, V(0, radius * 0.3, 0)), Sheets.SPARK, {
		Lifetime = NumberRange.new(0.07), Size = NumberSequence.new(radius * 1.9 * force, radius * 0.85 * force), Speed = NumberRange.new(0), Rotation = NumberRange.new(math.random(0, 359)), Color = ColorSequence.new(core), LightEmission = 1, LightInfluence = 0, Brightness = 6 * force, ZOffset = 3,
	}):Emit(2)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Parent = math.clamp(radius * 4, 30, 120), PEAK * force, core, point(spot, V(0, math.min(5, radius * 0.4), 0))
	local camera = Workspace.CurrentCamera
	local veil = if camera then Rules.veil((camera.CFrame.Position - at).Magnitude, radius) else 0
	if hot and camera and not afar and radius >= 10 and os.clock() - flared > 1.5 and not GuiService.ReducedMotionEnabled and (camera.CFrame.Position - at).Magnitude < 60 then
		flared = os.clock()
	end

	-- the body
	local side = math.random() * math.pi * 2
	local foot = if down then 0 else -radius * 0.7
	for i = 0, if fine and radius >= 8 and veil < 0.5 and hot then 2 else 0 do
		task.delay(0.065 * i, function()
			local way = side + i * (1.6 + math.random())
			local off = V(math.cos(way), 0, math.sin(way)) * (if i == 0 then 0 else radius * (0.35 + 0.16 * math.random())) + V(0, foot, 0)
			local share, turn = if i == 0 then 1 else 0.75 - 0.15 * i, if i == 0 then math.random(-9, 9) else (if i == 1 then 1 else -1) * math.random(12, 30)
			body(spot, off, radius * Rules.coreScale(hot == true, veil) * share, turn, hot, veil)
		end)
	end

	-- The grenade's ion front expands off the casing even on an airborne impact.
	if plasmaGrenade and fine then
		emitter(point(spot, at - floor + V(0, 0.35, 0)), Sheets.SPARK, {
			Lifetime = NumberRange.new(0.12, 0.23), Speed = NumberRange.new(radius * 4, radius * 6),
			SpreadAngle = Vector2.new(100, 100), Drag = 4, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = curve({ 0, 0.24, 0.18, 0.46, 1, 0 }), Squash = NumberSequence.new(2.4),
			Color = ColorSequence.new(core, R3(50, 155, 255)), LightInfluence = 0, LightEmission = 1, Brightness = 3,
		}):Emit(some(14))
	end

	-- what flies out of it: a few streaks to one side, then sparks at three speeds
	local lean = CFrame.Angles(0, side, 0)
	for i = 1, some(4 * force) do
		local out = point(spot, V(0, radius * 0.25, 0))
		out.CFrame = CFrame.new(out.Position) * lean * CFrame.Angles(0, math.rad(math.random(-60, 60)), 0) * CFrame.Angles(math.rad(-math.random(35, 80)), 0, 0)
		emitter(out, Sheets.SPARK, {
			Lifetime = NumberRange.new(0.16, 0.24), Size = NumberSequence.new(radius * 0.3, 0), Squash = NumberSequence.new(2.6), Orientation = Enum.ParticleOrientation.VelocityParallel, Speed = NumberRange.new(radius * 6, radius * 9), Drag = 6, SpreadAngle = Vector2.new(4, 4),
			Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0, Brightness = 3, ZOffset = 1,
		}):Emit(2)
	end
	for _, group in { { 5, 30, 0.75 }, { 9, 60, 0.6 }, { 10, 110, 0.4 } } do
		emitter(spot, Sheets.SPARK, {
			Lifetime = NumberRange.new(group[3] * 0.6, group[3]), Size = NumberSequence.new(0.9, 0), Squash = NumberSequence.new(2), Orientation = Enum.ParticleOrientation.VelocityParallel, Speed = NumberRange.new(group[2] * 0.8, group[2] * 1.2), SpreadAngle = Vector2.new(80, 80),
			Acceleration = V(0, -90, 0), Drag = 1, Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0, Brightness = 2,
		}):Emit(some(group[1] * force))
	end

	-- what it does to the ground
	local wave = if down then Ring.new(spot, 1.1, if hot then R3(214, 190, 164) else color) else nil
	if down then
		emitter(point(spot, V(0, 1.2, 0)), Sheets.SMOKE, {
			EmissionDirection = Enum.NormalId.Right, SpreadAngle = AROUND, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(radius * 2, radius * 3.6), Drag = 4.5, Acceleration = V(0.8, 0.6, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12),
			Size = curve({ 0, radius * 0.25, 0.3, radius * 0.6, 1, radius * 0.95 }), Color = ColorSequence.new(R3(214, 176, 146)), LightInfluence = 1, Transparency = smoky({ 0, 0.55, 0.15, 0.4, 0.6, 0.76, 1, 1 }, veil),
		}):Emit(some(if hot and radius >= 10 then 12 elseif plasmaGrenade then 6 else 9)) -- the skirt around its foot
		if fine and down.Material ~= Enum.Material.Water then
			Grime.crater(down.Position, down.Normal, radius, down.Material)
		end
		if radius >= 8 and down.Material ~= Enum.Material.Water then
			scorch(down.Position, down.Normal, radius * (if hot then 1 else 0.7), color, hot)
		end
	end

	-- what stays in the air
	task.delay(Rules.SMOKE, function()
		if hot then
			local count = if fine then some(if radius >= 10 and veil < 0.5 then 5 else 3) else 2
			for i = 1, count do
				task.delay((i - 1) * 0.046, soot, spot, radius, side + i * 2.4, veil)
			end
		end
		if fine then
			local toCamera = if camera then (camera.CFrame.Position - at).Unit else Vector3.zAxis
			local behind = math.max(0, -Lighting:GetSunDirection():Dot(toCamera)) ^ 3 -- the sun behind it: it glows
			emitter(point(spot, V(0, radius * 0.7, 0)), Sheets.SMOKE, {
				Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(radius * 0.7, radius * 1.3), Drag = 2, SpreadAngle = Vector2.new(85, 85), Acceleration = V(3.5, 1, 0.8), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
				Size = curve({ 0, radius * 0.5, 1, radius * 1.3 }), Color = ColorSequence.new(if hot then R3(255, 244, 230) else R3(190, 228, 255)), LightInfluence = 0.8, LightEmission = 0.12 + 0.2 * behind, Transparency = smoky({ 0, 1, 0.12, 0.72, 0.6, 0.82, 1, 1 }, veil),
			}):Emit(some(5 * force))
			emitter(point(spot, V(0, radius * 0.5, 0)), Sheets.SPARK, {
				Lifetime = NumberRange.new(2, 3.4), Speed = NumberRange.new(2, radius * 0.5), Drag = 1, SpreadAngle = Vector2.new(90, 90), Acceleration = V(1.6, 2.2, 0.5), Size = curve({ 0, 0.32, 0.7, 0.26, 1, 0 }), Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0, Brightness = 2.5,
			}):Emit(some(12 * force))
		end
	end)

	local heard = at
	if afar and camera then -- as loud from anywhere, but from where it is
		local eye = camera.CFrame.Position
		heard = eye + (at - eye).Unit * 16
	end
	SoundRecipes.play(if radius < 9 then "BlastSmall" elseif radius < 15 then "BlastMid" else "BlastBig", heard)
	if not afar then
		jolt((0.08 * radius + 0.4) * (if hot then 1 else 0.7), at, 110)
	end
	local born = os.clock()
	local bright = flared >= born - 0.02
	local loop
	loop = RunService.PreRender:Connect(function()
		local t = os.clock() - born
		local share, heat = Rules.light(t)
		if plasmaGrenade then
			share = Rules.pulse(t)
		end
		light.Brightness, light.Color = PEAK * force * share, if hot then heat else core:Lerp(color, math.min(1, t * 5))
		if bright then
			flare.Enabled, flare.Brightness = t < 0.2, 0.14 * math.clamp(1 - (t - 0.034) / 0.166, 0, 1)
			bright = t < 0.2
		end
		if wave then
			local rush = if plasmaGrenade then 0.055 else 0.09
			wave.move(radius * (0.3 + 1.1 * (1 - math.exp(-t / rush))))
			wave.fade(0.75 * (1 - math.min(t / 0.27, 1)))
		end
		if t > 5 then
			loop:Disconnect()
			spot:Destroy()
			active -= 1
		end
	end)
end
