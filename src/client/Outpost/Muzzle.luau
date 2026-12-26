--!strict
-- The flash at a gun's muzzle (the attachment every gun and copy of it has): a small white-hot star, tongues of plasma forward, sparks, and a thin
-- wisp of smoke. fire(muzzle, share): share under 1 for a fast gun, or one at your eye, which must not blind you. color, core: not ours.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local GunneryConfig = require(ReplicatedStorage:WaitForChild("GunneryConfig"))
local curve = Sheets.curve
local PLASMA, CORE = GunneryConfig.PlasmaColor, GunneryConfig.PlasmaCoreColor

local Muzzle = {}
type Fx = { star: ParticleEmitter, tongues: ParticleEmitter, sparks: ParticleEmitter, smoke: ParticleEmitter, light: PointLight, shots: number }
local made: { [Instance]: Fx } = {}
setmetatable(made :: any, { __mode = "k" })

local function dress(muzzle: Attachment, color: Color3, core: Color3): Fx
	for _, old in muzzle:GetChildren() do
		if old:IsA("ParticleEmitter") or old:IsA("PointLight") and old.Name == "FlashLight" then
			old:Destroy() -- the stock flame and smoke that came with the model
		end
	end
	local front = Enum.NormalId.Front
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = "FlashLight", color, 13, 0, false, muzzle
	return {
		light = light, shots = 0,
		star = Sheets.emitter(muzzle, Sheets.SPARK, {
			Name = "Flash", LockedToPart = true, Lifetime = NumberRange.new(0.04, 0.06), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), Size = curve({ 0, 0.34, 1, 0.2 }), Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0, Brightness = 1.6, Transparency = curve({ 0, 0.25, 1, 0.7 }),
		}),
		tongues = Sheets.emitter(muzzle, Sheets.SMOKE_GLOW, {
			LockedToPart = true, EmissionDirection = front, Lifetime = NumberRange.new(0.06, 0.1), Speed = NumberRange.new(5, 12), SpreadAngle = Vector2.new(10, 10), Rotation = NumberRange.new(0, 360), Size = curve({ 0, 0.22, 0.4, 0.62, 1, 0.35 }), Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0, Brightness = 2.2, Transparency = curve({ 0, 0.1, 0.5, 0.35, 1, 1 }),
		}),
		sparks = Sheets.emitter(muzzle, Sheets.SPARK, {
			Name = "PlasmaSparks", EmissionDirection = front, Lifetime = NumberRange.new(0.08, 0.2), Speed = NumberRange.new(10, 26), SpreadAngle = Vector2.new(16, 16), Size = curve({ 0, 0.1, 1, 0 }), Squash = NumberSequence.new(2), Orientation = Enum.ParticleOrientation.VelocityParallel, Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0, Brightness = 3,
		}),
		smoke = Sheets.emitter(muzzle, Sheets.SMOKE, {
			Name = "Smoke", EmissionDirection = front, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(15, 15), Drag = 2, Acceleration = Vector3.new(0.3, 1.6, 0.1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Size = curve({ 0, 0.12, 1, 0.75 }), Color = ColorSequence.new(Color3.fromRGB(200, 215, 225)), LightInfluence = 0.8, Transparency = curve({ 0, 1, 0.15, 0.78, 1, 1 }),
		}),
	}
end

function Muzzle.fire(muzzle: Attachment, share: number, color: Color3?, core: Color3?)
	local fx = made[muzzle]
	if not fx or fx.light.Parent ~= muzzle then
		fx = dress(muzzle, color or PLASMA, core or CORE)
		made[muzzle] = fx
	end
	fx.star:Emit(1)
	fx.tongues:Emit(math.ceil(3 * share))
	fx.sparks:Emit(math.ceil(7 * share))
	fx.shots += 1
	if share > 0.5 or fx.shots % 3 == 0 then -- a fast gun must not smoke up its own sights
		fx.smoke:Emit(1)
	end
	local mine = fx.shots
	fx.light.Brightness = 1 + 1.6 * share
	task.delay(0.05, function()
		if fx.shots == mine then
			fx.light.Brightness = 0
		end
	end)
end

return Muzzle
