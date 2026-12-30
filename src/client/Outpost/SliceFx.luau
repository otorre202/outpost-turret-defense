--!strict
-- What you see and hear when the sword goes through a machine: sparks thrown along the cut, molten drops, smoke and spitting wires where it
-- was cut, a current that jumps the gap while it opens, and the dust where a piece lands. Pictures only (Slicer, Scrap). A phone gets half.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Grime = require(script.Parent:WaitForChild("Grime"))
local Lightning = require(script.Parent:WaitForChild("Lightning"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local curve = Sheets.curve

local SliceFx = {}
local V, C = Vector3.new, Color3.fromRGB
local WHITE, MOLTEN, OIL, CURRENT = C(255, 244, 214), C(255, 128, 36), C(15, 14, 12), C(120, 205, 255)
local FAR = 160 -- studs: too small to see

local function some(n: number): number
	return math.max(1, math.floor(n * (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1)))
end
local function near(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude < FAR
end
local function sparks(parent: Instance, speed: number, spread: Vector2, long: number): ParticleEmitter
	return Sheets.emitter(parent, Sheets.SPARK, {
		Lifetime = NumberRange.new(long * 0.35, long), Speed = NumberRange.new(speed * 0.3, speed), SpreadAngle = spread, Size = curve({ 0, 0.34, 0.6, 0.22, 1, 0 }), Squash = NumberSequence.new(2.4), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Acceleration = V(0, -62, 0), Drag = 1.4, Color = ColorSequence.new(WHITE, MOLTEN), LightEmission = 1, LightInfluence = 0, Brightness = 4,
	})
end
local function molten(parent: Instance, size: number, speed: number, wide: number): ParticleEmitter
	local e = Grime.drops(parent, MOLTEN, size, speed, wide)
	e.Color, e.LightEmission, e.LightInfluence, e.Brightness = ColorSequence.new(WHITE, MOLTEN), 1, 0, 3
	return e
end
-- up: where it emits to. across: SpreadAngle's second number opens it square to this.
local function aimed(parent: BasePart, at: Vector3, up: Vector3, across: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Parent = parent
	a.WorldCFrame = CFrame.fromMatrix(at, up:Cross(across).Unit, up, across)
	return a
end

-- The blade goes through. normal: across the cut. on: the way it throws things, in the cut. big: 1 for a trooper, less for a piece of one.
function SliceFx.cut(at: Vector3, normal: Vector3, on: Vector3, big: number)
	if not near(at) then
		return
	end
	local flat = on - normal * on:Dot(normal)
	flat = if flat.Magnitude > 0.05 then flat.Unit else normal:Cross(if math.abs(normal.X) > 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = "SliceFx", Vector3.one * 0.1, at, 1, true, false, false, false, false, Workspace
	local a = aimed(p, at, flat, normal)
	sparks(a, 58, Vector2.new(7, 85), 0.75):Emit(some(44 * big)) -- a sheet of them, as flat as the cut
	sparks(a, 26, Vector2.new(50, 90), 1.1):Emit(some(16 * big))
	molten(a, 0.2, 24, 70):Emit(some(12 * big))
	Grime.drops(a, OIL, 0.34, 24, 65):Emit(some(14 * big))
	Sheets.emitter(a, Sheets.SMOKE_GLOW, {
		Lifetime = NumberRange.new(0.14, 0.22), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(20, 90), Rotation = NumberRange.new(0, 360), Size = NumberSequence.new(1.2 * big, 2.4 * big),
		Color = ColorSequence.new(WHITE, MOLTEN), LightEmission = 1, LightInfluence = 0, Brightness = 2, Transparency = curve({ 0, 0.2, 1, 1 }), ZOffset = 0.5,
	}):Emit(2)
	Sheets.emitter(a, Sheets.SMOKE, {
		Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(2, 8), SpreadAngle = Vector2.new(30, 90), Drag = 3.5, Acceleration = V(0.6, 2.5, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35),
		Size = NumberSequence.new(0.8 * big, 3.4 * big), Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.7, Transparency = curve({ 0, 0.55, 0.3, 0.6, 1, 1 }),
	}):Emit(some(7 * big))
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = MOLTEN, 5 + 9 * big, 4 * big * big, false, a
	TweenService:Create(light, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
	task.delay(2, p.Destroy, p)
end

-- Where it was cut. out: away from the piece. big: studs across. Returns what Scrap makes spit now and then. lit: it shines on the ground, too.
function SliceFx.stump(cap: BasePart, out: Vector3, big: number, lit: boolean): ParticleEmitter
	local a = aimed(cap, cap.Position, out, out:Cross(if math.abs(out.X) > 0.9 then Vector3.yAxis else Vector3.xAxis).Unit)
	local smoke = Sheets.emitter(a, Sheets.SMOKE, {
		Lifetime = NumberRange.new(1.1, 2), Speed = NumberRange.new(0.6, 2), SpreadAngle = Vector2.new(22, 22), Acceleration = V(0.9, 3.4, 0.3), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
		Size = curve({ 0, 0.25 * big, 0.3, 0.7 * big, 1, 1.5 * big }), Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.8, Transparency = curve({ 0, 1, 0.12, 0.5, 0.5, 0.72, 1, 1 }), Rate = some(11),
	})
	local drip, oil = molten(a, 0.15, 6, 45), Grime.drops(a, OIL, 0.22, 8, 30)
	drip.Rate, oil.Rate = some(16), some(15)
	task.delay(0.8, function()
		drip.Rate = 0
	end)
	task.delay(1.7, function()
		oil.Rate = 0
	end)
	task.delay(2.2, function()
		smoke.Rate = some(4)
	end)
	task.delay(5, function()
		smoke.Rate = 0
	end)
	if lit then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = MOLTEN, 6, 1.4, false, a
		TweenService:Create(light, TweenInfo.new(1.6), { Brightness = 0 }):Play()
		task.delay(1.6, light.Destroy, light)
	end
	return sparks(a, 17, Vector2.new(55, 55), 0.55)
end

-- What still smoulders inside one that fell in one piece.
function SliceFx.wisp(chest: BasePart)
	local smoke = Sheets.emitter(chest, Sheets.SMOKE, {
		Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(0.4, 1.4), SpreadAngle = Vector2.new(25, 25), Acceleration = V(0.8, 2.8, 0.3), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
		Size = curve({ 0, 0.4, 1, 2 }), Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.8, Transparency = curve({ 0, 1, 0.15, 0.6, 1, 1 }), Rate = some(5),
	})
	task.delay(2.8, function()
		smoke.Rate = 0
	end)
end

function SliceFx.spit(from: ParticleEmitter)
	from:Emit(some(5 + math.random(5)))
	if math.random() < 0.5 then
		SoundRecipes.play("ScrapSpits", from.Parent)
	end
end

-- The current jumps from one half to the other, as long as they are close enough.
function SliceFx.arc(one: BasePart, two: BasePart)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = "SliceArc", Vector3.one * 0.1, one.Position, 1, true, false, false, false, false, Workspace
	local bolts = { Lightning.new(p, 4, 0.045, CURRENT), Lightning.new(p, 3, 0.03, CURRENT) }
	local began, next = os.clock(), 0
	local loop: RBXScriptConnection
	loop = RunService.PreRender:Connect(function()
		local t = os.clock() - began
		local gap = (one.Position - two.Position).Magnitude
		if t > 0.5 or gap > 4.5 or not (one.Parent and two.Parent) then
			loop:Disconnect()
			p:Destroy()
			return
		end
		if t >= next then
			next = t + 0.05
			for _, bolt in bolts do
				local off = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.5
				bolt.strike(one.Position + off, two.Position - off, 0.15 + 0.12 * gap)
				bolt.show(0.9 * (1 - t / 0.5))
			end
		end
	end)
end

-- A piece comes down. big: studs across. hard: 0 to 1.
function SliceFx.land(at: Vector3, big: number, hard: number)
	if big < 0.7 or not near(at) then
		return
	end
	SoundRecipes.play("ScrapLands", at, hard * math.clamp(big / 3, 0.4, 1.2))
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = "SliceDust", Vector3.one * 0.1, at - V(0, big * 0.2, 0), 1, true, false, false, false, false, Workspace
	Sheets.emitter(p, Sheets.SMOKE, {
		Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(2, 7 * hard + 2), SpreadAngle = Vector2.new(80, 80), Drag = 4, Rotation = NumberRange.new(0, 360), Size = NumberSequence.new(0.3 * big, 0.95 * big),
		Color = ColorSequence.new(C(166, 142, 118)), LightInfluence = 1, Transparency = curve({ 0, 0.55, 1, 1 }),
	}):Emit(some(4))
	task.delay(0.9, p.Destroy, p)
end

return SliceFx
