--!strict
-- Fire and the black smoke over it, for the enemy's vehicles and what is left of them.
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Burning = {}
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local FLAME = "rbxasset://textures/particles/fire_main.dds"

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end
-- size: studs across the fire. Neither burns yet: set their Rate.
function Burning.emitters(parent: Instance, size: number): (ParticleEmitter, ParticleEmitter)
	return emitter(parent, FLAME, {
		Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(size, size * 2), SpreadAngle = Vector2.new(18, 18), Rotation = NumberRange.new(-25, 25), RotSpeed = NumberRange.new(-30, 30),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.7), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, size * 0.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 96), Color3.fromRGB(226, 74, 20)), LightEmission = 1, LightInfluence = 0, Brightness = 3,
	}), emitter(parent, PUFF, {
		Lifetime = NumberRange.new(1.8, 3.4), Speed = NumberRange.new(size, size * 1.8), SpreadAngle = Vector2.new(16, 16), Acceleration = Vector3.new(2, 3, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
		Size = NumberSequence.new(size * 0.8, size * 3), Color = ColorSequence.new(Color3.fromRGB(34, 32, 34)), LightInfluence = 0.8,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) }),
	})
end

-- A fire on the ground that goes out by itself.
function Burning.leave(at: Vector3, size: number, seconds: number)
	local fire = Instance.new("Part")
	fire.Name, fire.Size, fire.Transparency, fire.CastShadow, fire.CFrame = "Burn", Vector3.new(size * 0.8, 1, size * 0.8), 1, false, CFrame.new(at)
	fire.Anchored, fire.CanCollide, fire.CanQuery, fire.CanTouch, fire.Parent = true, false, false, false, Workspace
	local flame, smoke = Burning.emitters(fire, size)
	flame.Rate, smoke.Rate = 14, 9
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = Color3.fromRGB(255, 140, 60), 30, 3, fire
	task.delay(seconds, function()
		flame.Rate, smoke.Rate, glow.Enabled = 0, 0, false
	end)
	Debris:AddItem(fire, seconds + 4)
end

return Burning
