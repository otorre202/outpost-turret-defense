--!strict
-- Something bursting: the flash, the ring over the ground, the sparks and the smoke. The mortar's and the launcher's plasma, or fire.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ring = require(script.Parent:WaitForChild("Ring"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local PLASMA = { Color3.fromRGB(70, 225, 255), Color3.fromRGB(225, 250, 255) }
local FIRE = { Color3.fromRGB(255, 128, 40), Color3.fromRGB(255, 238, 205) }
local V = Vector3.new

local function ghost(name: string, size: Vector3): Part -- carries lights and beams, never in the way
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, size, 1, true, false, false, false, false
	return p
end

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- radius: studs the ring runs out to. afar: you watch it from above, so the sound is flat and nothing shakes.
-- hot: burning, not plasma.
return function(at: Vector3, radius: number, afar: boolean?, hot: boolean?)
	local look = if hot then FIRE else PLASMA
	local color, core = look[1], look[2]
	local spot = ghost("MortarHit", V(5, 1, 5))
	spot.CFrame, spot.Parent = CFrame.new(at + V(0, 0.6, 0)), Workspace
	local ball = Instance.new("Part")
	ball.Shape, ball.Material, ball.Color, ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch, ball.CastShadow = Enum.PartType.Ball, Enum.Material.Neon, core, true, false, false, false, false
	ball.Size, ball.CFrame, ball.Parent = V(1, 1, 1), spot.CFrame, spot
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = color, 46, 14, spot
	local wave = Ring.new(spot, 1.1, color)
	emitter(spot, "rbxasset://textures/particles/sparkles_main.dds", { -- thin streaks, thrown up and out
		Size = NumberSequence.new(1.1, 0), Squash = NumberSequence.new(2.2), Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(0.35, 1), Speed = NumberRange.new(28, 70),
		SpreadAngle = Vector2.new(75, 75), Acceleration = V(0, -90, 0), Color = ColorSequence.new(core, color), LightEmission = 1, LightInfluence = 0,
	}):Emit(40)
	emitter(spot, "rbxasset://textures/particles/smoke_main.dds", {
		Size = NumberSequence.new(4, 15), Lifetime = NumberRange.new(1.2, 2.6), Speed = NumberRange.new(8, 26), SpreadAngle = Vector2.new(70, 70), Drag = 3, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
		Color = ColorSequence.new(Color3.fromRGB(92, 82, 78)), LightInfluence = 1, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) }),
	}):Emit(26)
	SoundRecipes.play("MortarHit", if afar then nil else at, if afar then 0.6 else 1)
	if not afar then
		jolt(1.3, at, 110)
	end
	local born = os.clock()
	local loop
	loop = RunService.Heartbeat:Connect(function()
		local t = os.clock() - born
		local u = math.min(t / 0.28, 1)
		ball.Size = Vector3.one * (2 + (if hot then radius * 0.9 else 11) * math.sqrt(u))
		ball.Transparency = u
		ball.Color = core:Lerp(color, u)
		light.Brightness = 14 * math.exp(-t * 7)
		wave.move(2 + (radius - 2) * math.sqrt(math.min(t / 0.4, 1)))
		wave.fade(0.9 * (1 - math.min(t / 0.5, 1)))
		if t > 3.4 then
			loop:Disconnect()
			spot:Destroy()
		end
	end)
end
