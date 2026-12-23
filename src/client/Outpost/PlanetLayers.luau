--!strict
-- The enemy's planet, built the way miniature crews built one: layers with real gaps between them, so they slide past each
-- other when the camera moves. Ground, thick cloud lit from below by the fires, thin high cloud, storms, and the edge of the air.
-- The layers come from ReplicatedStorage.Assets.PlanetLayers (tests/Tools/SpaceBuild). Half balls: only the side toward
-- `at`'s up is there, with the picture's top at its -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Planet = {}
export type Planet = { step: (cam: Vector3, t: number) -> (), destroy: () -> () }

local EDGE = "rbxassetid://108382520670013" -- white at one side, fading across: FX_AirEdge
local SOFT = "rbxasset://textures/particles/smoke_main.dds"
local MADE = 100 -- studs: the radius the layers were made at
local RING = 150 -- studs: the air's edge hangs at most this near and wide, or phones cull it at its real distance
local NEAR = 34
local ARCS = 30
local INWARD = 0.35 -- the haze reaches this far in over the ground at most: seen from low down it would fill the whole planet

local rgb = Color3.fromRGB
-- The edge of the air, from the ground up, in thousandths of the planet's radius. far: its color away from the sun.
type Band = { from: number, to: number, near: Color3, far: Color3, nearA: number, farA: number, power: number, glow: number }
local BANDS: { Band } = {
	{ from = -2, to = 13, near = rgb(255, 244, 226), far = rgb(120, 190, 255), nearA = 0.9, farA = 0.34, power = 3, glow = 2 }, -- the thin bright line
	{ from = -2, to = 61, near = rgb(96, 168, 255), far = rgb(38, 96, 220), nearA = 0.85, farA = 0.3, power = 2, glow = 1.6 }, -- blue air
	{ from = 0, to = 170, near = rgb(58, 84, 220), far = rgb(24, 34, 120), nearA = 0.6, farA = 0.2, power = 2, glow = 1.1 }, -- the last of it
	{ from = -2, to = 61, near = rgb(255, 140, 62), far = rgb(255, 120, 60), nearA = 0.5, farA = 0, power = 9, glow = 1.6 }, -- sunrise, only by the sun
	{ from = 3, to = -110, near = rgb(84, 150, 255), far = rgb(34, 76, 170), nearA = 0.5, farA = 0.2, power = 2, glow = 0.9 }, -- haze over the ground at the edge
	{ from = 57, to = 66, near = rgb(96, 226, 170), far = rgb(70, 190, 140), nearA = 0.2, farA = 0.13, power = 1, glow = 1 }, -- a thin green line of its own, above a gap; it also covers the outer edge of the blue, where the picture bleeds
}

-- sun: unit, toward it.
function Planet.hang(parent: Instance, at: CFrame, radius: number, sun: Vector3, low: boolean): Planet
	local set = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("PlanetLayers")
	local holder = Instance.new("Folder")
	holder.Name = "PlanetLayers"
	local shells: { { part: BasePart, height: number, turn: number } } = {}
	for _, l in { { "Ground", 1, 0 }, { "Cloud", 1.011, 0.12 }, { "High", 1.024, 0.3 } } :: { { any } } do
		if l[1] ~= "High" or not low then
			local p = (set:FindFirstChild(l[1]) :: BasePart):Clone()
			p.Size *= radius * l[2] / MADE
			p.Parent = holder
			table.insert(shells, { part = p, height = radius * l[2], turn = l[3] })
		end
	end

	local ring = Instance.new("Part")
	ring.Name, ring.Transparency, ring.Size = "Air", 1, Vector3.one
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Parent = holder
	-- each band is a ring of curved beams: { its corners }, set out in the ring's own plane with the sun at +Y
	local bands: { { band: Band, beams: { Beam }, points: { Attachment } } } = {}
	for i, band in BANDS do
		if low and (i == 3 or i == 6) then
			continue
		end
		local points, beams = {}, {}
		for k = 1, ARCS do
			local a = Instance.new("Attachment")
			a.Parent, points[k] = ring, a
		end
		for k = 1, ARCS do
			local b = Instance.new("Beam")
			b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed = EDGE, Enum.TextureMode.Stretch, 1, 0
			b.FaceCamera, b.Segments, b.LightEmission, b.LightInfluence, b.Brightness = false, 8, 1, 0, band.glow -- facing the lens, two arcs overlap where they meet
			b.Attachment0, b.Attachment1 = points[k], points[k % ARCS + 1]
			local function lit(j: number): number
				return math.max(0, math.cos((j - 1) / ARCS * 2 * math.pi)) ^ band.power
			end
			local n0, n1 = lit(k), lit(k + 1)
			b.Color = ColorSequence.new(band.far:Lerp(band.near, n0), band.far:Lerp(band.near, n1))
			b.Transparency = NumberSequence.new(1 - (band.farA + (band.nearA - band.farA) * n0), 1 - (band.farA + (band.nearA - band.farA) * n1))
			b.Parent, beams[k] = ring, b
		end
		table.insert(bands, { band = band, beams = beams, points = points })
	end

	-- lightning in the clouds, and hits on the ground
	local storm = Instance.new("Part")
	storm.Name, storm.Transparency, storm.Size = "Storm", 1, Vector3.one * 0.05
	storm.Anchored, storm.CanCollide, storm.CanQuery, storm.CanTouch = true, false, false, false
	storm.Parent = holder
	local function flasher(color: ColorSequence, size: number, life: NumberRange, bright: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed, e.LightEmission, e.LightInfluence, e.Brightness = SOFT, 0, life, NumberRange.new(0), 1, 0, bright
		e.Color, e.Rotation = color, NumberRange.new(0, 360)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(0.2, size), NumberSequenceKeypoint.new(1, size * 1.2) })
		e.Transparency, e.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.35, 0.65), NumberSequenceKeypoint.new(0.45, 0.3), NumberSequenceKeypoint.new(1, 1) }), storm
		return e
	end
	local bolt = flasher(ColorSequence.new(rgb(196, 206, 255)), radius * 0.05, NumberRange.new(0.14, 0.4), 2)
	local hit = flasher(ColorSequence.new(rgb(255, 214, 150), rgb(255, 96, 40)), radius * 0.016, NumberRange.new(0.3, 0.8), 4)
	local rng, nextFlash = Random.new(), 0
	holder.Parent = parent

	local wide, reach = -1, RING -- a thousandth of the radius on the ring; the ring's radius
	local function step(cam: Vector3, t: number)
		local off = cam - at.Position
		local d, dir = off.Magnitude, off.Unit
		for i, s in shells do -- each a hair nearer the lens than the one below, so they always draw in order
			s.part.CFrame = at * CFrame.Angles(0, math.rad(s.turn * t), 0) * CFrame.new(0, s.height / 2, 0) * CFrame.Angles(0, math.pi, 0) + dir * (i - 1) * radius * 0.0015
		end
		-- the visible edge of a ball is a circle nearer the camera than its middle: hang ours where it covers that
		local far = math.sqrt(math.max(1, d * d - radius * radius)) -- to the edge
		local up = sun - dir * sun:Dot(dir)
		-- in front of the highest clouds (their clear parts hide a beam too), also where the haze reaches furthest in, or it
		-- ends in a hard line there; but never nearer than NEAR, where the pod is
		local inner, top = math.atan((1 - INWARD) * radius / far), radius * 1.03
		local clouds = d * math.cos(inner) - math.sqrt(math.max(0, top * top - (d * math.sin(inner)) ^ 2))
		local want = math.min(RING, math.max(NEAR, 0.95 * clouds * math.cos(inner)) * radius / far)
		local k = want * d * d / (far * far) / 1000
		local changed = math.abs(k - wide) > wide * 0.02 or math.abs(want - reach) > reach * 0.02
		if changed then
			wide, reach = k, want
		end
		ring.CFrame = CFrame.lookAt(cam - dir * reach * far / radius, cam, if up.Magnitude > 1e-3 then up.Unit else at.LookVector)
		if changed then
			for _, b in bands do
				local from = b.band.from * k
				local width = math.max((b.band.to - b.band.from) * k, -INWARD * reach - from)
				local r = reach + from + width / 2
				local bend = 4 / 3 * math.tan(math.pi / 2 / ARCS) * r
				for j, a in b.points do
					local w = (j - 1) / ARCS * 2 * math.pi
					a.CFrame = CFrame.fromMatrix(Vector3.new(math.sin(w), math.cos(w), 0) * r, Vector3.new(math.cos(w), -math.sin(w), 0), Vector3.zAxis * math.sign(width)) -- turned over, it fades inward
				end
				for _, m in b.beams do
					m.Width0, m.Width1 = math.abs(width), math.abs(width)
					m.CurveSize0, m.CurveSize1 = bend, bend
				end
			end
		end
		if t > nextFlash then
			local ground = rng:NextNumber() < 0.35
			nextFlash = t + rng:NextNumber(0.05, if low then 0.7 else 0.35)
			local tilt = math.acos(math.min(1, radius / d)) * rng:NextNumber(0.1, 0.9) -- somewhere this side of the edge
			local around = rng:NextNumber(0, 2 * math.pi)
			local face = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, 0, around) * CFrame.Angles(tilt, 0, 0)
			storm.CFrame = CFrame.new(at.Position + face.LookVector * radius * (if ground then 1.003 else 1.016))
			if ground then hit:Emit(1) else bolt:Emit(1) end
		end
	end
	return { step = step, destroy = function()
		holder:Destroy()
	end }
end

return Planet
