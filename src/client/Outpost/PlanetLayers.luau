--!strict
-- The enemy's planet, built the way miniature crews built one: layers with real gaps between them, so they slide past each
-- other when the camera moves. Ground, thick cloud lit from below by the fires, thin high cloud, storms, and the edge of the air.
-- The layers come from ReplicatedStorage.Assets.PlanetLayers (tests/Tools/SpaceBuild). Half balls: only the side toward
-- `at`'s up is there, with the picture's top at its -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Planet = {}
export type Planet = { step: (cam: Vector3, t: number) -> (), destroy: () -> () }

local EDGE = "rbxassetid://91016117681737" -- smooth alpha falloff to both sides of the limb
local SOFT = "rbxasset://textures/particles/smoke_main.dds"
local MERIDIAN = math.rad(135) -- frame the launch corridor between the two fault lines
local MADE = 100 -- studs: the radius the layers were made at
local RING = 150 -- studs: the air's edge hangs at most this near and wide, or phones cull it at its real distance
local NEAR = 34
local ARCS = 30
local DUSTY = Color3.fromRGB(255, 218, 170)
local INWARD = 0.35 -- the haze reaches this far in over the ground at most: seen from low down it would fill the whole planet

local rgb = Color3.fromRGB
-- The edge of the air, from the ground up, in thousandths of the planet's radius. far: its color away from the sun.
type Band = { from: number, to: number, near: Color3, far: Color3, nearA: number, farA: number, power: number, glow: number }
local BANDS: { Band } = {
	{ from = -7, to = 9, near = rgb(255, 244, 226), far = rgb(214, 196, 160), nearA = 0.72, farA = 0.22, power = 4, glow = 1.3 },
	{ from = -30, to = 38, near = rgb(240, 190, 122), far = rgb(150, 112, 70), nearA = 0.62, farA = 0.24, power = 3, glow = 1.05 },
	{ from = -78, to = 88, near = rgb(176, 122, 72), far = rgb(84, 66, 46), nearA = 0.44, farA = 0.14, power = 2, glow = 0.95 },
	{ from = -19, to = 23, near = rgb(255, 158, 86), far = rgb(255, 120, 60), nearA = 0.31, farA = 0, power = 10, glow = 1.1 },
	{ from = -118, to = 32, near = rgb(226, 190, 136), far = rgb(116, 96, 70), nearA = 0.35, farA = 0.14, power = 2, glow = 0.95 },
}

-- sun: unit, toward it. spin: degrees a second round at's up. For a planet you see turning, lean that well away from the lens: then the
-- ground streams past, and the missing half never comes round.
function Planet.hang(parent: Instance, at: CFrame, radius: number, sun: Vector3, low: boolean, spin: number?): Planet
	local set = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("PlanetLayers")
	local holder = Instance.new("Folder")
	holder.Name = "PlanetLayers"
	local shells: { { part: BasePart, height: number, turn: number } } = {}
	for _, l in { { "Ground", 1, 0 }, { "Cloud", 1.006, 0.018 }, { "High", 1.012, 0.052 } } :: { { any } } do
		if l[1] ~= "High" or not low then
			local p = (set:FindFirstChild(l[1]) :: BasePart):Clone()
			p.Size *= radius * l[2] / MADE
			local skin = p:FindFirstChildOfClass("SurfaceAppearance")
			if skin then
				skin.Color = DUSTY -- the same dust you stand in once you are down
			end
			p.Parent = holder
			table.insert(shells, { part = p, height = radius * l[2], turn = l[3] * (if spin then 6 else 1) + (spin or 0) })
		end
	end

	local ring = Instance.new("Part")
	ring.Name, ring.Transparency, ring.Size = "Air", 1, Vector3.one
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Parent = holder
	-- each band is a ring of curved beams: { its corners }, set out in the ring's own plane with the sun at +Y
	local bands: { { band: Band, beams: { Beam }, points: { Attachment } } } = {}
	for i, band in BANDS do
		if low and i == 3 then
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
			s.part.CFrame = at * CFrame.Angles(0, MERIDIAN + math.rad(s.turn * t), 0) * CFrame.new(0, s.height / 2, 0) * CFrame.Angles(0, math.pi, 0) + dir * (i - 1) * radius * 0.0015
		end
		-- the visible edge of a ball is a circle nearer the camera than its middle: hang ours where it covers that
		local far = math.sqrt(math.max(1, d * d - radius * radius)) -- to the edge
		local up = sun - dir * sun:Dot(dir)
		-- in front of the highest clouds (their clear parts hide a beam too), also where the haze reaches furthest in, or it
		-- ends in a hard line there; but never nearer than NEAR, where the pod is
		local inner, top = math.atan((1 - INWARD) * radius / far), radius * 1.018
		local clouds = d * math.cos(inner) - math.sqrt(math.max(0, top * top - (d * math.sin(inner)) ^ 2))
		local want = math.min(RING, math.max(NEAR, 0.95 * clouds * math.cos(inner)) * radius / far)
		-- Limit perspective growth near entry so haze stays on the horizon.
		local k = want * math.min(2.9, d * d / (far * far)) / 1000
		local changed = math.abs(k - wide) > wide * 0.02 or math.abs(want - reach) > reach * 0.02
		if changed then
			wide, reach = k, want
		end
		ring.CFrame = CFrame.lookAt(cam - dir * reach * far / radius, cam, if up.Magnitude > 1e-3 then up.Unit else at.LookVector)
		if changed then
			for _, b in bands do
				local from = b.band.from * k
				local width = (b.band.to - b.band.from) * k
				local r = reach + from + width / 2
				local bend = 4 / 3 * math.tan(math.pi / 2 / ARCS) * r
				for j, a in b.points do
					local w = (j - 1) / ARCS * 2 * math.pi
					a.CFrame = CFrame.fromMatrix(Vector3.new(math.sin(w), math.cos(w), 0) * r, Vector3.new(math.cos(w), -math.sin(w), 0), Vector3.zAxis)
				end
				for _, m in b.beams do
					m.Width0, m.Width1 = width, width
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
			storm.CFrame = CFrame.new(at.Position + face.LookVector * radius * (if ground then 1.002 else 1.009))
			if ground then hit:Emit(1) else bolt:Emit(1) end
		end
	end
	return { step = step, destroy = function()
		holder:Destroy()
	end }
end

return Planet
