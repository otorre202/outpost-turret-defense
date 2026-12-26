--!strict
-- Something heavy hitting the ground: dirt thrown up, a skirt of dust along the sand, sparks off the hull, the heat of its shield
-- through the dust, and haze that hangs about. The drop pods and the turrets' pods. The caller has the sound, the shake and the light.
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local curve = Sheets.curve
local C = Color3.fromRGB

-- base: an upright part on the ground; they live and die with it, or go after a while. radius: studs, about the width of the thing.
-- few: 0 to 1, for weak devices. mark: leaves a burn (flat ground only). each: is told every emitter, to slow it down with the film.
return function(base: BasePart, radius: number, few: number, mark: boolean?, each: ((ParticleEmitter) -> ())?)
	local all: { ParticleEmitter } = {}
	local function throw(texture: string, count: number, props: { [string]: any })
		local e = Sheets.emitter(base, texture, props)
		if each then
			each(e)
		end
		table.insert(all, e)
		e:Emit(math.max(1, math.floor(count * few)))
	end
	local r = radius
	throw(Sheets.SMOKE, 15, { -- the dirt it throws up
		Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(r * 1.2, r * 4), SpreadAngle = Vector2.new(48, 48), Drag = 3, Acceleration = Vector3.new(0, -12, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
		Size = curve({ 0, r * 0.25, 0.25, r * 0.55, 1, r * 0.8 }), Color = ColorSequence.new(C(150, 118, 88), C(172, 148, 122)), LightInfluence = 0.85, Transparency = curve({ 0, 0.05, 0.35, 0.3, 1, 1 }),
	})
	throw(Sheets.SMOKE, 24, { -- the skirt that runs out along the sand
		EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(7, 180), Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(r * 2.2, r * 3.8), Drag = 3.6, Acceleration = Vector3.new(0.6, 1.2, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
		Size = curve({ 0, r * 0.18, 0.3, r * 0.42, 1, r * 0.62 }), Color = ColorSequence.new(C(196, 164, 132)), LightInfluence = 1, Transparency = curve({ 0, 0.15, 0.4, 0.45, 1, 1 }),
	})
	throw(Sheets.SMOKE_GLOW, 5, { -- the shield is still hot
		Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(r * 0.5, r * 1.4), SpreadAngle = Vector2.new(75, 75), Drag = 3, Rotation = NumberRange.new(0, 360),
		Size = curve({ 0, r * 0.3, 1, r * 0.6 }), Color = ColorSequence.new(C(255, 170, 85), C(255, 80, 25)), LightEmission = 1, LightInfluence = 0, Brightness = 1.1, ZOffset = 0.3, Transparency = curve({ 0, 0.2, 0.4, 0.6, 1, 1 }),
	})
	throw(Sheets.SPARK, 34, {
		Lifetime = NumberRange.new(0.4, 1.1), Speed = NumberRange.new(r * 2.5, r * 6), SpreadAngle = Vector2.new(66, 66), Acceleration = Vector3.new(0, -55, 0), Drag = 0.6, Size = curve({ 0, 0.34, 1, 0 }), Squash = NumberSequence.new(2.1), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Color = ColorSequence.new(C(255, 214, 150), C(255, 100, 30)), LightEmission = 1, LightInfluence = 0, Brightness = 2.5,
	})
	throw(Sheets.SMOKE, 6, { -- what hangs there after
		Lifetime = NumberRange.new(2.6, 3.8), Speed = NumberRange.new(1, r * 0.5), SpreadAngle = Vector2.new(80, 80), Drag = 1, Acceleration = Vector3.new(0.9, 0.8, 0.3), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8),
		Size = curve({ 0, r * 0.5, 1, r * 1.3 }), Color = ColorSequence.new(C(186, 162, 138)), LightInfluence = 1, Transparency = curve({ 0, 1, 0.15, 0.68, 0.6, 0.82, 1, 1 }),
	})
	if mark then
		local flat = { Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Rotation = NumberRange.new(0, 360), ZOffset = 0.6 }
		local burn, glow = table.clone(flat) :: any, table.clone(flat) :: any
		burn.Lifetime, burn.Size, burn.LightInfluence, burn.Transparency = NumberRange.new(20), NumberSequence.new(r * 1.9), 1, curve({ 0, 0.1, 0.85, 0.2, 1, 1 })
		glow.Lifetime, glow.Size, glow.LightInfluence, glow.LightEmission, glow.Color, glow.Transparency = NumberRange.new(1.8), NumberSequence.new(r * 1.6), 0, 1, ColorSequence.new(C(255, 130, 45), C(180, 30, 0)), curve({ 0, 0.15, 0.4, 0.55, 1, 1 })
		throw(Sheets.SCORCH, 1, burn)
		throw(Sheets.SCORCH_GLOW, 1, glow)
	end
	task.delay(if mark then 20 else 6, function()
		for _, e in all do
			e:Destroy()
		end
	end)
end
