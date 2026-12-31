--!strict
-- The flash at a gun's muzzle (the attachment every gun and copy of it has), one kind for each sort of gun (Arsenal's flash):
-- Needle: a thin tongue ahead. Short: the pistol's. Fork: three tongues out of the brake, and one curl of smoke when you let go.
-- Bloom: a fat one in a burst. Rocket: that, larger, and smoke out of its back.
-- A tongue is a picture of torn gas (Sheets.FLASH_JET), another one each shot, on a beam that lies across it and turns to you round it; round the muzzle, from the front, FLASH_BURST.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local curve = Sheets.curve
local PLASMA, CORE = GunneryConfig.PlasmaColor, GunneryConfig.PlasmaCoreColor

-- prongs: { degrees off straight ahead, degrees round the barrel, studs long, how fat }. gas: which pictures. burst, puff: studs across. smoke: a wisp every so
-- many shots; 0: only once you let go. back: studs from the muzzle to the open end behind.
type Kind = { life: number, gas: { number }, prongs: { { number } }, burst: number, sparks: number, light: number, puff: number?, smoke: number, back: number? }
local KINDS: { [string]: Kind } = {
	Needle = { life = 0.055, gas = { 1, 2 }, prongs = { { 0, 0, 2.3, 1 } }, burst = 1.1, sparks = 4, light = 1.6, smoke = 3 },
	Short = { life = 0.055, gas = { 1, 2 }, prongs = { { 0, 0, 1.3, 1.1 } }, burst = 0.9, sparks = 3, light = 1.4, smoke = 3 },
	Fork = { life = 0.05, gas = { 1, 2 }, prongs = { { 0, 0, 1.1, 1.1 }, { 56, 90, 1.3, 1 }, { 56, 0, 1.15, 1 }, { 56, -90, 1.3, 1 } }, burst = 1.1, sparks = 3, light = 1.6, smoke = 0 },
	Bloom = { life = 0.085, gas = { 3, 4 }, prongs = { { 0, 0, 1.9, 1.15 } }, burst = 1.7, sparks = 9, light = 2.4, puff = 0.7, smoke = 1 },
	Rocket = { life = 0.11, gas = { 3, 4 }, prongs = { { 0, 0, 2.8, 1.2 } }, burst = 2.6, sparks = 14, light = 3, puff = 1.4, smoke = 1, back = 3.3 },
}
local LET_GO = 0.22 -- seconds without a shot

type Sheet = { beam: Beam, low: Attachment, high: Attachment }
type Prong = { gas: Sheet, heart: Sheet, off: CFrame, long: number, fat: number }
type Fx = {
	name: string, kind: Kind, muzzle: Attachment, made: { Instance }, prongs: { Prong }, star: ParticleEmitter, burst: ParticleEmitter, sparks: ParticleEmitter,
	puff: ParticleEmitter?, smoke: ParticleEmitter, rear: ParticleEmitter?, light: PointLight, shots: number, scale: number, born: number, now: number,
}
local Muzzle = {}
local all: { [Instance]: Fx } = {}
local lit: { [Fx]: true } = {}

-- A beam's picture stands across it: its left edge is on one side all along. So the beam goes across the tongue, as wide as that is long.
local function lay(s: Sheet, from: CFrame, long: number, high: number, eye: Vector3)
	local axis = from.LookVector
	local mid = from.Position + axis * long / 2
	local up = axis:Cross(eye - mid)
	up = if up.Magnitude > 0.01 then up.Unit else from.UpVector
	local turn = CFrame.fromMatrix(Vector3.zero, up, -axis)
	s.low.WorldCFrame, s.high.WorldCFrame, s.beam.Width0, s.beam.Width1 = turn + mid - up * high / 2, turn + mid + up * high / 2, long, long
end

local function sizes(fx: Fx, scale: number)
	fx.scale = scale
	local across = fx.kind.burst * scale
	fx.burst.Size, fx.star.Size = curve({ 0, across * 0.7, 1, across }), curve({ 0, across * 0.3, 1, across * 0.18 })
	if fx.puff then
		local w = fx.kind.puff :: number * scale
		fx.puff.Size = curve({ 0, w * 0.45, 0.35, w, 1, w * 0.8 })
	end
end

local function dress(muzzle: Attachment, name: string, color: Color3, core: Color3): Fx
	for _, old in muzzle:GetChildren() do
		if old:IsA("ParticleEmitter") or old:IsA("PointLight") and old.Name == "FlashLight" then
			old:Destroy() -- the stock flame and smoke that came with the model
		end
	end
	local kind, holder, made = KINDS[name], muzzle.Parent :: Instance, {}
	local front, hot = Enum.NormalId.Front, ColorSequence.new(core, color)
	local tinted = ColorSequence.new(core:Lerp(color, 0.7), color)
	local function point(): Attachment
		local a = Instance.new("Attachment")
		a.Name, a.Parent = "FlashPoint", holder
		table.insert(made, a)
		return a
	end
	local function sheet(tint: Color3, bright: number): Sheet
		local b, low, high = Instance.new("Beam"), point(), point()
		b.Attachment0, b.Attachment1, b.FaceCamera, b.LightEmission, b.LightInfluence, b.Brightness, b.Color, b.Enabled = low, high, false, 1, 0, bright, ColorSequence.new(tint), false
		b.TextureMode, b.TextureLength, b.TextureSpeed, b.Segments, b.Parent = Enum.TextureMode.Stretch, 1, 0, 1, low
		return { beam = b, low = low, high = high }
	end
	local prongs = {}
	for i, p in kind.prongs do
		prongs[i] = { gas = sheet(color, 2.4), heart = sheet(core:Lerp(Color3.new(1, 1, 1), 0.5), 1.8), off = CFrame.Angles(0, 0, math.rad(p[2])) * CFrame.Angles(math.rad(p[1]), 0, 0), long = p[3], fat = p[4] }
	end
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = "FlashLight", color, 13, 0, false, muzzle
	local smoke = {
		Name = "Smoke", EmissionDirection = front, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(15, 15), Drag = 2, Acceleration = Vector3.new(0.3, 1.6, 0.1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Size = curve({ 0, 0.12, 1, 0.75 }), Color = ColorSequence.new(Color3.fromRGB(200, 215, 225)), LightInfluence = 0.8, Transparency = curve({ 0, 1, 0.15, 0.78, 1, 1 }),
	}
	local rear: ParticleEmitter? = nil
	if kind.back then
		local open = point()
		open.CFrame = muzzle.CFrame * CFrame.new(0, 0, kind.back)
		rear = Sheets.emitter(open, Sheets.SMOKE, {
			EmissionDirection = Enum.NormalId.Back, Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(9, 24), SpreadAngle = Vector2.new(16, 16), Drag = 5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Size = curve({ 0, 0.4, 0.3, 1.8, 1, 3 }), Color = ColorSequence.new(Color3.fromRGB(190, 180, 170)), LightInfluence = 1, Transparency = curve({ 0, 0.35, 0.3, 0.6, 1, 1 }),
		})
	end
	local fx: Fx = {
		name = name, kind = kind, muzzle = muzzle, made = made, prongs = prongs, light = light, rear = rear, shots = 0, scale = 0, born = 0, now = 1,
		star = Sheets.emitter(muzzle, Sheets.SPARK, {
			Name = "Flash", LockedToPart = true, Lifetime = NumberRange.new(0.04, 0.06), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), Color = hot, LightEmission = 1, LightInfluence = 0, Brightness = 1.6, Transparency = curve({ 0, 0.15, 1, 0.7 }),
		}),
		burst = Sheets.emitter(muzzle, Sheets.FLASH_BURST, {
			Name = "Burst", LockedToPart = true, Lifetime = NumberRange.new(kind.life, kind.life * 1.3), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), Color = tinted, LightEmission = 1, LightInfluence = 0, Brightness = 1.7, Transparency = curve({ 0, 0.1, 0.5, 0.35, 1, 1 }),
		}),
		sparks = Sheets.emitter(muzzle, Sheets.SPARK, {
			Name = "PlasmaSparks", EmissionDirection = front, Lifetime = NumberRange.new(0.08, 0.2), Speed = NumberRange.new(10, 26), SpreadAngle = Vector2.new(16, 16), Size = curve({ 0, 0.1, 1, 0 }), Squash = NumberSequence.new(2), Orientation = Enum.ParticleOrientation.VelocityParallel, Color = hot, LightEmission = 1, LightInfluence = 0, Brightness = 3,
		}),
		puff = if kind.puff then Sheets.emitter(muzzle, Sheets.SMOKE_GLOW, {
			LockedToPart = true, EmissionDirection = front, Lifetime = NumberRange.new(0.07, 0.11), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(40, 40), Rotation = NumberRange.new(0, 360), Color = hot, LightEmission = 1, LightInfluence = 0, Brightness = 2, Transparency = curve({ 0, 0.1, 0.5, 0.4, 1, 1 }),
		}) else nil,
		smoke = Sheets.emitter(muzzle, Sheets.SMOKE, smoke),
	}
	return fx
end

-- u: 0 as it fires, 1 when it is over
local function draw(fx: Fx, u: number)
	local at, eye = fx.muzzle.WorldCFrame, (workspace.CurrentCamera :: Camera).CFrame.Position
	for _, p in fx.prongs do
		local long = p.long * fx.now * (0.7 + 0.3 * math.sqrt(u)) -- it shoots out, and goes out
		local from, high = at * p.off * CFrame.new(0, 0, 0.02 * long), long * 0.5 * p.fat
		lay(p.gas, from, long, high, eye)
		lay(p.heart, from, long * 0.6, high * 0.6, eye)
		p.gas.beam.Transparency, p.heart.beam.Transparency = NumberSequence.new(u * u), NumberSequence.new(0.15 + 0.85 * u)
	end
end

local function show(fx: Fx, on: boolean)
	for _, p in fx.prongs do
		p.gas.beam.Enabled, p.heart.beam.Enabled = on, on
	end
end

-- size: under 1 at your eye, where it must not hide the target. color, core: not ours.
function Muzzle.fire(muzzle: Attachment, name: string, size: number, color: Color3?, core: Color3?)
	local fx = all[muzzle]
	if not fx or fx.name ~= name or fx.light.Parent ~= muzzle then
		if fx then
			lit[fx] = nil
			for _, it in fx.made do
				it:Destroy()
			end
		end
		fx = dress(muzzle, name, color or PLASMA, core or CORE)
		all[muzzle] = fx
		muzzle.Destroying:Once(function()
			local last = all[muzzle]
			if last then
				all[muzzle], lit[last] = nil, nil
			end
		end)
	end
	if math.abs(size - fx.scale) > 0.1 then
		sizes(fx, size)
	end
	local kind = fx.kind
	fx.shots += 1
	fx.now, fx.born = size * (0.85 + 0.3 * math.random()), os.clock()
	if #fx.prongs > 1 then -- a little round the barrel, another way each time
		local turn = math.rad(24 * math.random() - 12)
		for i, p in kind.prongs do
			fx.prongs[i].off = CFrame.Angles(0, 0, math.rad(p[2]) + turn) * CFrame.Angles(math.rad(p[1]), 0, 0)
		end
	end
	for _, p in fx.prongs do
		local texture = Sheets.FLASH_JET[kind.gas[math.random(#kind.gas)]]
		p.gas.beam.Texture, p.heart.beam.Texture = texture, texture
	end
	fx.star:Emit(1)
	fx.burst:Emit(1)
	fx.sparks:Emit(math.ceil(kind.sparks * size))
	if fx.puff then
		fx.puff:Emit(3)
	end
	if fx.rear then
		fx.rear:Emit(12)
	end
	if kind.smoke > 0 and fx.shots % kind.smoke == 0 then
		fx.smoke:Emit(1)
	elseif kind.smoke == 0 then
		local mine, it = fx.shots, fx
		task.delay(LET_GO, function()
			if it.shots == mine then
				it.smoke:Emit(3)
			end
		end)
	end
	fx.light.Brightness = kind.light * (0.4 + 0.6 * size)
	draw(fx, 0)
	show(fx, true)
	lit[fx] = true
end

-- Hot gas out of a part of the gun in your hands (a spent cell, ReloadTakes).
function Muzzle.vent(part: BasePart)
	local e = Sheets.emitter(part, Sheets.SMOKE, {
		Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(0.6, 2.2), SpreadAngle = Vector2.new(50, 50), Drag = 3, Acceleration = Vector3.new(0, 2.5, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
		Size = curve({ 0, 0.12, 1, 0.8 }), Color = ColorSequence.new(Color3.fromRGB(205, 215, 222)), LightInfluence = 0.6, Transparency = curve({ 0, 0.45, 1, 1 }),
	})
	e:Emit(14)
	task.delay(1.2, e.Destroy, e)
end

RunService.PreRender:Connect(function()
	for fx in lit do
		local u = (os.clock() - fx.born) / fx.kind.life
		if u >= 1 or not fx.muzzle.Parent then
			lit[fx] = nil
			fx.light.Brightness = 0
			show(fx, false)
		else
			draw(fx, u)
		end
	end
end)

return Muzzle
