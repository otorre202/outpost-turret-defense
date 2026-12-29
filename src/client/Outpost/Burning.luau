--!strict
-- Fire and the black smoke over it, for the enemy's vehicles and what is left of them.
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local Burning = {}
local HIGH = 12 -- seconds a tall column's smoke climbs: about 150 studs
local FLAME = "rbxasset://textures/particles/fire_main.dds"
local emitter, curve = Sheets.emitter, Sheets.curve
local HEAT = ColorSequence.new(Color3.fromRGB(255, 150, 60), Color3.fromRGB(255, 80, 24))

-- The fire's light in the lowest smoke.
local function glow(parent: Instance, size: number): ParticleEmitter
	return emitter(parent, Sheets.SMOKE_GLOW, {
		Lifetime = NumberRange.new(1.2, 1.8), Speed = NumberRange.new(size, size * 1.6), SpreadAngle = Vector2.new(10, 10), Rotation = NumberRange.new(-30, 30), Size = NumberSequence.new(size, size * 2.4), Color = HEAT, LightEmission = 1, LightInfluence = 0, ZOffset = 0.5,
		Transparency = curve({ 0, 1, 0.2, 0.45, 1, 1 }),
	})
end

-- size: studs across the fire. Neither burns yet: set their Rate.
function Burning.emitters(parent: Instance, size: number): (ParticleEmitter, ParticleEmitter)
	return emitter(parent, FLAME, {
		Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(size, size * 2), SpreadAngle = Vector2.new(18, 18), Rotation = NumberRange.new(-25, 25), RotSpeed = NumberRange.new(-30, 30),
		Size = curve({ 0, size * 0.7, 0.3, size, 1, size * 0.2 }), Transparency = curve({ 0, 0.5, 0.2, 0.15, 1, 1 }),
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 96), Color3.fromRGB(226, 74, 20)), LightEmission = 1, LightInfluence = 0, Brightness = 3,
	}), emitter(parent, Sheets.SMOKE, {
		Lifetime = NumberRange.new(2.2, 3.6), Speed = NumberRange.new(size, size * 1.8), SpreadAngle = Vector2.new(16, 16), Acceleration = Vector3.new(2, 3, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
		Size = NumberSequence.new(size * 0.9, size * 3), Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.5, Transparency = curve({ 0, 0.6, 0.12, 0.2, 0.6, 0.35, 1, 0.9 }),
	})
end

-- Smoke and a little fire behind a piece that flies off. Gone from the air in about two seconds.
function Burning.trail(part: BasePart, size: number, seconds: number)
	local at = Instance.new("Attachment")
	at.Parent = part
	local smoke = emitter(at, Sheets.SMOKE, {
		Lifetime = NumberRange.new(1.4, 2.1), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
		Size = NumberSequence.new(size * 0.9, size * 2.6), Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.5, Transparency = curve({ 0, 0.1, 0.4, 0.25, 1, 0.9 }), Rate = 34,
	})
	local flame = Burning.emitters(at, size * 0.7)
	flame.Rate, flame.Lifetime = 40, NumberRange.new(0.2, 0.45)
	task.delay(seconds, function()
		smoke.Rate, flame.Rate = 0, 0
	end)
end

-- A fire on the ground that goes out by itself. tall: its smoke stands high over the field.
function Burning.leave(at: Vector3, size: number, seconds: number, tall: boolean?)
	local fire = Instance.new("Part")
	fire.Name, fire.Size, fire.Transparency, fire.CastShadow, fire.CFrame = "Burn", Vector3.new(size * 0.8, 1, size * 0.8), 1, false, CFrame.new(at)
	fire.Anchored, fire.CanCollide, fire.CanQuery, fire.CanTouch, fire.Parent = true, false, false, false, Workspace
	local flame, smoke = Burning.emitters(fire, size)
	local lit = glow(fire, size)
	flame.Rate, smoke.Rate, lit.Rate = 14, 4, 5
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = Color3.fromRGB(255, 140, 60), 30, 3, fire
	local column = if tall then emitter(fire, Sheets.SMOKE, {
		Lifetime = NumberRange.new(HIGH * 0.8, HIGH), Speed = NumberRange.new(12, 15), SpreadAngle = Vector2.new(4, 4), Acceleration = Vector3.new(0.7, 0, 0.2), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10), Rate = 5,
		Size = curve({ 0, size * 1.1, 0.3, size * 2.8, 1, size * 5.5 }), Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.5, Transparency = curve({ 0, 0.6, 0.05, 0.08, 0.6, 0.2, 1, 0.9 }),
	}) else nil
	local roar = SoundRecipes.play("Fire", fire, size / 7, 0.8)
	task.delay(seconds, function()
		SoundRecipes.fade(roar, 1.5)
		flame.Rate, smoke.Rate, lit.Rate, light.Enabled = 0, 0, 0, false
		if column then
			column.Rate = 0
		end
	end)
	Debris:AddItem(fire, seconds + if tall then HIGH else 4)
end

return Burning
