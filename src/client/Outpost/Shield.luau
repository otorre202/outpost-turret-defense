--!strict
-- The FF-04 Breakwater's plasma: the lightning at its ball, the dome, and the flash where a bolt hits it. Looks only; ShieldRules and
-- the server decide what gets through. Used by Turret.client, OutpostSound, Placing.client and the ship's TurretBay.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShieldRules = require(Shared:WaitForChild("Rules"):WaitForChild("ShieldRules"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))

local Shield = {}
local CYAN, WHITE, RED = Color3.fromRGB(70, 225, 255), Color3.fromRGB(210, 250, 255), Color3.fromRGB(255, 70, 58)
local GROW, SHUT = 0.7, 0.35 -- seconds
local MOTE = "rbxasset://textures/particles/smoke_main.dds" -- this small it is a soft dot; the sparkle one is a star and looks like snow

-- An empty shell of energy, 2 studs across. half: only the top, standing on its rim.
function Shield.shell(half: boolean?): MeshPart
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local src = (if half then assets:WaitForChild("PlanetLayers"):WaitForChild("Ground") else assets:WaitForChild("Planet")) :: MeshPart -- round without corners, unlike a Ball part
	local p = src:Clone()
	p:ClearAllChildren()
	p.Name, p.TextureID, p.Material, p.Color, p.Transparency = "Dome", "", Enum.Material.ForceField, CYAN, 0
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size = if half then Vector3.new(2, 1, 2) else Vector3.one * 2
	return p
end

-- Lightning from the ball to the arms and the core, and a bolt inside the glass: straight pieces between points that keep jumping.
-- Call the result every frame.
function Shield.arcs(look: TurretLook.Look): (boolean) -> ()
	local ball, size = look.ball :: BasePart, look.scale
	local bolts, jump = {}, 0
	local function bolt(from: Vector3, to: Vector3, joints: number)
		local points, beams = {}, {}
		for i = 0, joints do
			local p = Instance.new("Attachment")
			p.Position, p.Parent = from:Lerp(to, i / joints) * size, ball
			points[i] = p
		end
		for i = 1, joints do
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1, b.FaceCamera, b.Segments, b.LightEmission, b.LightInfluence = points[i - 1], points[i], true, 1, 1, 0
			b.Color, b.Width0, b.Width1, b.Brightness, b.Parent = ColorSequence.new(WHITE:Lerp(CYAN, 0.45)), 0.11 * size, 0.11 * size, 2.5, ball
			beams[i] = b
		end
		table.insert(bolts, { from = from, to = to, points = points, beams = beams, joints = joints })
	end
	for _, tip in TurretLook.TIPS do
		bolt(tip.Unit * TurretLook.BALL * 0.45, tip, if tip.X == 0 then 4 else 6)
	end
	bolt(Vector3.new(0, -2.1, 0), Vector3.new(0, -3.8, 0), 5)
	return function(on: boolean)
		local fresh = os.clock() > jump
		if fresh then
			jump = os.clock() + 0.04 + math.random() * 0.05
		end
		for _, it in bolts do
			for _, b in it.beams do
				b.Enabled = on
			end
			for i = 1, if on and fresh then it.joints - 1 else 0 do
				it.points[i].Position = (it.from:Lerp(it.to, i / it.joints) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.42) * size
			end
		end
	end
end

-- Motes of plasma: dots that float up the dome's skin and inside it, and slivers that rise round the generator.
local function motes(parent: Instance, middle: Vector3): { { e: ParticleEmitter, rate: number } }
	local function field(size: Vector3, at: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Transparency = "Motes", size, CFrame.new(at), 1
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Parent = true, false, false, false, parent
		return p
	end
	local function emitter(on: BasePart, shape: Enum.ParticleEmitterShape, size: number, life: NumberRange): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.LightEmission, e.LightInfluence, e.Brightness = MOTE, 0, 1, 0, 3
		e.Shape, e.EmissionDirection, e.Lifetime = shape, Enum.NormalId.Top, life
		e.Color = ColorSequence.new(CYAN)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, size, size * 0.5), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = on
		return e
	end
	local R = ShieldRules.RADIUS
	local skin = emitter(field(Vector3.one * R * 2, middle), Enum.ParticleEmitterShape.Sphere, 0.12, NumberRange.new(2.5, 5))
	skin.ShapeStyle, skin.ShapePartial, skin.ShapeInOut = Enum.ParticleEmitterShapeStyle.Surface, 0.5, Enum.ParticleEmitterShapeInOut.Outward -- the upper half
	skin.Speed, skin.Acceleration = NumberRange.new(0.05, 0.2), Vector3.new(0.1, 0.45, 0)
	local loose = emitter(field(Vector3.new(R * 1.5, 4, R * 1.5), middle + Vector3.new(0, 2.5, 0)), Enum.ParticleEmitterShape.Cylinder, 0.08, NumberRange.new(3, 6))
	loose.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	loose.Speed, loose.SpreadAngle, loose.Acceleration = NumberRange.new(0.3, 1.1), Vector2.new(35, 35), Vector3.new(0.15, 0.25, 0.1)
	local column = emitter(field(Vector3.new(7, 5, 7), middle + Vector3.new(0, 3.5, 0)), Enum.ParticleEmitterShape.Cylinder, 0.17, NumberRange.new(1, 2.2))
	column.ShapeStyle, column.Speed, column.SpreadAngle = Enum.ParticleEmitterShapeStyle.Volume, NumberRange.new(1.2, 3.2), Vector2.new(6, 6)
	column.Orientation, column.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(-1.1) -- negative: long, not wide
	return { { e = skin, rate = 130 }, { e = loose, rate = 45 }, { e = column, rate = 34 } }
end

-- The dome over a generator. up: it stands. share: the health it has left.
function Shield.dome(parent: Instance, middle: Vector3): (dt: number, up: boolean, share: number) -> ()
	local shell, light = Shield.shell(), Instance.new("PointLight")
	shell.CFrame, shell.Transparency, shell.Parent = CFrame.new(middle), 1, parent
	light.Color, light.Range, light.Brightness = CYAN, 26, 0
	light.Parent = shell
	local bits, plenty, tint = motes(parent, middle), if ShipLight.lowQuality() then 0.4 else 1, -1
	local open, shut, low = 0, 0, ShieldRules.LOW
	return function(dt, up, share)
		if up then
			if open == 0 then
				bits[1].e:Emit(math.floor(160 * plenty)) -- it opens in a shower of them
			end
			open = math.min(1, open + dt / GROW)
			for _, bit in bits do
				bit.e.Rate = bit.rate * plenty
			end
		elseif open > 0 then
			shut = math.min(1, shut + dt / SHUT)
			for _, bit in bits do
				bit.e.Rate = 0
			end
		else
			return
		end
		local wide = 1 - (1 - open) ^ 3
		shell.Size = Vector3.one * 2 * ShieldRules.RADIUS * (wide + 0.12 * shut)
		local t = os.clock()
		local fail = if share < low then math.max(0, math.noise(t * 9, 3)) * 1.5 * (1 - share / low) else 0
		shell.Transparency = math.clamp(0.12 + 0.06 * math.sin(t * 2.2) + fail + shut, 0, 1)
		shell.Color = RED:Lerp(CYAN, math.clamp((share - 0.12) / 0.6, 0, 1))
		light.Color, light.Brightness = shell.Color, (1 - shell.Transparency) * 0.9 * wide
		local step = math.floor(share * 12) -- the motes turn with the dome, a step at a time
		if step ~= tint then
			tint = step
			for _, bit in bits do
				bit.e.Color = ColorSequence.new(shell.Color)
			end
		end
	end
end

-- ===== bolts on the dome =====
type Flash = { pad: BasePart, rings: { Ring.Ring }, light: PointLight, age: number }
local flashes: { Flash } = {}
local LIFE, MOST = 0.45, 10
local nextFlash, heard = 1, 0

local function newFlash(): Flash
	local pad, light = Instance.new("Part"), Instance.new("PointLight")
	pad.Name, pad.Size, pad.Transparency = "DomeFlash", Vector3.one * 0.1, 1
	pad.Anchored, pad.CanCollide, pad.CanQuery, pad.CanTouch = true, false, false, false
	light.Color, light.Range, light.Brightness, light.Parent = CYAN, 14, 0, pad
	pad.Parent = Workspace
	return { pad = pad, rings = { Ring.new(pad, 0.5, CYAN, 0), Ring.new(pad, 0.18, WHITE, 0) }, light = light, age = LIFE }
end

-- at: on the dome. middle: the dome's.
function Shield.flash(at: Vector3, middle: Vector3)
	local f = flashes[nextFlash] or newFlash()
	flashes[nextFlash] = f
	nextFlash = nextFlash % MOST + 1
	local out = (at - middle).Unit
	f.pad.CFrame = CFrame.lookAt(at, at + out, if math.abs(out.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis) * CFrame.Angles(-math.pi / 2, 0, 0) -- its rings lie on the dome
	f.age = 0
	if os.clock() - heard > 0.09 then
		heard = os.clock()
		SoundRecipes.play("ShieldHit", at)
	end
end

RunService.Heartbeat:Connect(function(dt)
	for _, f in flashes do
		if f.age < LIFE then
			f.age += dt
			local u = math.clamp(f.age / LIFE, 0, 1)
			f.rings[1].move(0.3 + 3 * math.sqrt(u))
			f.rings[2].move(0.15 + 1.5 * math.sqrt(u))
			for _, ring in f.rings do
				ring.fade((1 - u) ^ 1.5)
			end
			f.light.Brightness = 5 * (1 - u)
		end
	end
end)

return Shield
