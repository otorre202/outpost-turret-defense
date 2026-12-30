--!strict
-- The flash at a gun's muzzle (the attachment every gun and copy of it has), one kind for each sort of gun (Arsenal's flash):
-- Needle: a thin tongue ahead. Short: the pistol's. Fork: three prongs out of the brake, and one curl of smoke when you let go.
-- Bloom: a round burst and a ring that opens. Rocket: that, larger, and smoke out of its back.
-- Prongs and ring are beams, so they are sharp at any distance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local curve = Sheets.curve
local PLASMA, CORE = GunneryConfig.PlasmaColor, GunneryConfig.PlasmaCoreColor

-- prongs: { degrees off straight ahead, degrees round the barrel, studs long, studs wide }. star, puff, ring: studs across. smoke: a wisp every so
-- many shots; 0: only once you let go. back: studs from the muzzle to the open end behind.
type Kind = { life: number, prongs: { { number } }, star: number, sparks: number, light: number, puff: number?, ring: number?, smoke: number, back: number? }
local KINDS: { [string]: Kind } = {
	Needle = { life = 0.05, prongs = { { 0, 0, 1.7, 0.2 } }, star = 0.32, sparks = 4, light = 1.6, smoke = 3 },
	Short = { life = 0.05, prongs = { { 0, 0, 0.85, 0.17 } }, star = 0.28, sparks = 3, light = 1.4, smoke = 3 },
	Fork = { life = 0.045, prongs = { { 0, 0, 0.55, 0.16 }, { 56, 90, 0.8, 0.17 }, { 56, 0, 0.7, 0.16 }, { 56, -90, 0.8, 0.17 } }, star = 0.36, sparks = 3, light = 1.6, smoke = 0 },
	Bloom = { life = 0.085, prongs = { { 0, 0, 0.9, 0.28 } }, star = 0.5, sparks = 9, light = 2.4, puff = 0.85, ring = 1.3, smoke = 1 },
	Rocket = { life = 0.1, prongs = { { 0, 0, 1.2, 0.36 } }, star = 0.7, sparks = 14, light = 3, puff = 1.4, ring = 2, smoke = 1, back = 3.3 },
}
local LET_GO = 0.22 -- seconds without a shot

local BELLY = 0.28 -- a prong is widest this far along, like a flame

type Prong = { mid: Attachment, tip: Attachment, beams: { Beam }, off: CFrame, long: number, wide: number }
type Fx = {
	name: string, kind: Kind, muzzle: Attachment, made: { Instance }, prongs: { Prong }, points: { Attachment }, arcs: { Beam }, star: ParticleEmitter, sparks: ParticleEmitter,
	puff: ParticleEmitter?, smoke: ParticleEmitter, rear: ParticleEmitter?, light: PointLight, shots: number, scale: number, born: number, now: number,
}
local Muzzle = {}
local all: { [Instance]: Fx } = {}
local lit: { [Fx]: true } = {}

local function beam(from: Attachment, to: Attachment, colors: ColorSequence, bright: number): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.FaceCamera, b.LightEmission, b.LightInfluence, b.Brightness, b.Color, b.Enabled, b.Parent = from, to, true, 1, 0, bright, colors, false, to
	return b
end

local function sizes(fx: Fx, scale: number)
	fx.scale = scale
	fx.star.Size = curve({ 0, fx.kind.star * scale, 1, fx.kind.star * 0.6 * scale })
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
	local function point(): Attachment
		local a = Instance.new("Attachment")
		a.Name, a.Parent = "FlashPoint", holder
		table.insert(made, a)
		return a
	end
	local prongs, points, arcs = {}, {}, {}
	for i, p in kind.prongs do
		local mid, tip = point(), point()
		local root, flame, heart = beam(muzzle, mid, ColorSequence.new(core, color), 1.2), beam(mid, tip, ColorSequence.new(color), 1.2), beam(muzzle, tip, ColorSequence.new(Color3.new(1, 1, 1), core), 2)
		root.Transparency, flame.Transparency, heart.Transparency = NumberSequence.new(0.25), curve({ 0, 0.25, 0.6, 0.4, 1, 0.9 }), curve({ 0, 0, 0.5, 0.2, 0.8, 1, 1, 1 })
		prongs[i] = { mid = mid, tip = tip, beams = { root, flame, heart }, off = CFrame.Angles(0, 0, math.rad(p[2])) * CFrame.Angles(math.rad(p[1]), 0, 0), long = p[3], wide = p[4] }
	end
	if kind.ring then
		for i = 1, 4 do
			points[i] = point()
		end
		for i = 1, 4 do
			local b = beam(points[i], points[i % 4 + 1], ColorSequence.new(core:Lerp(color, 0.7)), 1.6)
			b.Segments = 12
			arcs[i] = b
		end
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
		name = name, kind = kind, muzzle = muzzle, made = made, prongs = prongs, points = points, arcs = arcs, light = light, rear = rear, shots = 0, scale = 0, born = 0, now = 1,
		star = Sheets.emitter(muzzle, Sheets.SPARK, {
			Name = "Flash", LockedToPart = true, Lifetime = NumberRange.new(0.04, 0.06), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), Color = hot, LightEmission = 1, LightInfluence = 0, Brightness = 1.6, Transparency = curve({ 0, 0.15, 1, 0.7 }),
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
	local at, thin = fx.muzzle.CFrame, 1 - u * u
	for _, p in fx.prongs do
		local long, wide = p.long * fx.now * (0.75 + 0.25 * u), p.wide * fx.now * thin
		p.mid.CFrame, p.tip.CFrame = at * p.off * CFrame.new(0, 0, -long * BELLY), at * p.off * CFrame.new(0, 0, -long)
		local root, flame, heart = p.beams[1], p.beams[2], p.beams[3]
		root.Width0, root.Width1, flame.Width0, flame.Width1, heart.Width0, heart.Width1 = wide * 0.35, wide, wide, 0, wide * 0.4, 0
	end
	if fx.kind.ring then
		local r = fx.kind.ring / 2 * fx.now * (0.3 + 0.7 * math.sqrt(u))
		for i, a in fx.points do
			local turn = i * math.pi / 2
			a.CFrame = at * CFrame.new(math.cos(turn) * r, math.sin(turn) * r, -0.15 - 0.3 * u) * CFrame.Angles(0, 0, turn + math.pi / 2)
		end
		for _, b in fx.arcs do
			b.CurveSize0, b.CurveSize1, b.Width0, b.Width1, b.Transparency = r * 0.5523, r * 0.5523, 0.07 * fx.now * thin, 0.07 * fx.now * thin, NumberSequence.new(0.25 + 0.75 * u)
		end
	end
end

local function show(fx: Fx, on: boolean)
	for _, p in fx.prongs do
		for _, b in p.beams do
			b.Enabled = on
		end
	end
	for _, b in fx.arcs do
		b.Enabled = on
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
	fx.star:Emit(1)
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
