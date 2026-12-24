--!strict
-- The set for the space half of the capsule drop: the planet (PlanetLayers), ice, thin air rushing past, and the lens flare. Everything is placed once in
-- DropFilm's stage and stays put; only the cameras and the pod move. Own drop, this client only.
-- Miniature-photography rules: one hard sun, near-black fill, small loose things for scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local DropFilm = require(ReplicatedStorage.Shared.Rules.DropFilm)
local PlanetLayers = require(script.Parent:WaitForChild("PlanetLayers"))

local DropSet = {}
export type Set = { stage: CFrame, step: (s: number, cam: CFrame) -> (), destroy: () -> () }

local SOFT = "rbxasset://textures/particles/smoke_main.dds"
local R, C = DropFilm.PLANET_RADIUS, DropFilm.PLANET
local T = DropFilm.T

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
end

function DropSet.build(parent: Instance, sun: Vector3, low: boolean): Set
	local stage = DropFilm.stage(sun, Vector3.zero) -- the map lies around the world's origin
	local folder = Instance.new("Folder")
	folder.Name = "DropSet"

	-- tipped a little toward the sun: the side the whole dive looks at
	local planet = PlanetLayers.hang(folder, stage * CFrame.new(C) * CFrame.Angles(math.rad(-6), 0, 0), R, sun, low)
	local centre = (stage * CFrame.new(C)).Position
	-- A pair of recessed running lights gives the rear silhouette a scale cue
	-- against the night side. Both travel with the capsule, never the lens.
	local markers: {BasePart} = {}
	for _ = 1,2 do
		local marker = Instance.new("Part")
		still(marker)
		marker.Name, marker.Size = "Aft light", Vector3.new(0.26, 0.19, 1.08)
		marker.Color, marker.Material = Color3.fromRGB(87,215,255), Enum.Material.Neon
		marker.Transparency, marker.Parent = 1, folder
		local spill = Instance.new("PointLight")
		spill.Range, spill.Brightness, spill.Color, spill.Shadows = 5, 1.7, marker.Color, false
		spill.Parent = marker
		table.insert(markers, marker)
	end
	-- a weak cool fill on the camera's side, so the pod's near face reads against the black
	local fillPart = Instance.new("Part")
	still(fillPart)
	fillPart.Name, fillPart.Transparency, fillPart.Size = "Fill", 1, Vector3.one * 0.2
	local fill = Instance.new("SpotLight") -- aimed at the pod, so it never burns the cradle walls beside it
	fill.Color, fill.Range, fill.Angle, fill.Face = Color3.fromRGB(205, 215, 235), 60, 55, Enum.NormalId.Front
	fill.Parent, fillPart.Parent = fillPart, folder

	-- frost and gas blown out of the keel with the pod: drifts, never falls
	local vent = Instance.new("Part")
	still(vent)
	vent.Name, vent.Transparency, vent.Size, vent.CFrame = "Vent", 1, Vector3.new(9, 1, 9), stage * CFrame.new(DropFilm.MOUTH)
	vent.Parent = folder
	local ice = Instance.new("ParticleEmitter")
	ice.Texture, ice.Rate, ice.LightEmission, ice.LightInfluence, ice.Brightness = SOFT, 0, 1, 0, 4
	ice.Lifetime, ice.Speed, ice.SpreadAngle, ice.Drag = NumberRange.new(2, 3.2), NumberRange.new(2, 14), Vector2.new(70, 70), 0.6
	ice.EmissionDirection, ice.Size = Enum.NormalId.Bottom, NumberSequence.new(0.07, 0.04)
	ice.Transparency, ice.Parent = NumberSequence.new(0.1, 1), vent
	local gas = Instance.new("ParticleEmitter")
	gas.Texture, gas.Rate, gas.LightEmission, gas.LightInfluence = SOFT, 0, 0.15, 0.6
	gas.Color, gas.Lifetime, gas.Speed, gas.SpreadAngle, gas.Drag = ColorSequence.new(Color3.fromRGB(205, 220, 240)), NumberRange.new(0.7, 1.3), NumberRange.new(14, 30), Vector2.new(80, 80), 3
	gas.EmissionDirection, gas.Rotation, gas.Size = Enum.NormalId.Bottom, NumberRange.new(0, 360), NumberSequence.new(1.2, 7)
	gas.Transparency, gas.Parent = NumberSequence.new(0.72, 1), vent

	-- the first thin air of the entry, streaking back past the lens
	local airPart = Instance.new("Part")
	still(airPart)
	airPart.Name, airPart.Transparency, airPart.Size = "Air", 1, Vector3.new(60, 1, 44)
	airPart.Parent = folder
	local air = Instance.new("ParticleEmitter")
	air.Texture, air.Rate, air.LightEmission, air.Lifetime = SOFT, 0, 0.8, NumberRange.new(0.7, 1)
	air.EmissionDirection, air.Speed, air.Orientation = Enum.NormalId.Top, NumberRange.new(60, 90), Enum.ParticleOrientation.VelocityParallel
	air.Size, air.Squash = NumberSequence.new(0.5, 1), NumberSequence.new(-2.6) -- negative: stretched along the travel
	air.Color, air.Transparency = ColorSequence.new(Color3.fromRGB(200, 220, 255), Color3.fromRGB(255, 190, 140)), NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.8), NumberSequenceKeypoint.new(1, 1) })
	air.Parent = airPart

	-- the lens flare: a streak of light through the sun that thins out to nothing at both ends. It hangs in the scene, close to the
	-- lens, so it adds light like a real one (a picture on the screen can't) and the pod passes in front of it.
	-- Nested plain strips, each wider and fainter, so it has no edge; a soft picture on a beam leaves a thin line at its rim.
	local FLARE = 26 -- studs from the lens
	local flarePart = Instance.new("Part")
	still(flarePart)
	flarePart.Name, flarePart.Transparency, flarePart.Size, flarePart.Parent = "Flare", 1, Vector3.one * 0.05, folder
	local flares: { { beam: Beam, a: Attachment, b: Attachment, long: number, wide: number, bright: number } } = {}
	for i = 1, 7 do
		local strong, thin = 0.42 * 0.62 ^ (i - 1), {}
		for n = 0, 16 do
			local x = math.abs(n / 8 - 1)
			thin[n + 1] = NumberSequenceKeypoint.new(n / 16, 1 - strong * (math.exp(-x * 4) - math.exp(-4)) / (1 - math.exp(-4)))
		end
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Parent, b.Parent = flarePart, flarePart
		beam.FaceCamera, beam.Segments, beam.LightEmission, beam.LightInfluence, beam.Brightness = true, 30, 1, 0, 0
		beam.Color, beam.Transparency = ColorSequence.new(Color3.fromRGB(225, 236, 255):Lerp(Color3.fromRGB(70, 125, 255), (i - 1) / 6)), NumberSequence.new(thin)
		beam.Attachment0, beam.Attachment1, beam.Parent = a, b, flarePart
		table.insert(flares, { beam = beam, a = a, b = b, long = 1.1 - 0.06 * i, wide = 0.0035 * 1.75 ^ (i - 1), bright = 2 }) -- length and height in screen heights
	end
	folder.Parent = parent
	local camera = Workspace.CurrentCamera

	local released, flareK, flareAt = false, 0, os.clock()
	local function step(s: number, cam: CFrame)
		local off = cam.Position - centre
		local d = off.Magnitude
		local dir = off.Unit
		planet.step(cam.Position, s)
		local mid = stage * DropFilm.middle(s)
		local pod = stage * DropFilm.pod(s)
		for i,marker in markers do
			marker.CFrame = pod * CFrame.new(if i == 1 then -3.32 else 3.32, 13.63, -0.08)
			marker.Transparency = 0
		end
		fillPart.CFrame = CFrame.lookAt(mid + (cam.Position - mid).Unit * 16 + (if s < T.pass then cam.RightVector * 7 + cam.UpVector * 3 else cam.UpVector * 9 - cam.RightVector * 7), mid)
		fill.Brightness = if s < T.pass then 6.0 - 2.0 * math.clamp(s - T.out, 0, 1) elseif s < T.entry then 4.2 else 1.55
		if s >= T.out - 0.05 and s < T.pass and not released then
			released = true
			ice:Emit(if low then 40 else 140)
			gas:Emit(if low then 14 else 34)
		end
		local thin = if s < T.entry then 0 else math.clamp((s - T.entry - 0.3) / 1.6, 0, 1)
		air.Rate = thin * (if low then 25 else 90)
		if thin > 0 then
			local v = stage:VectorToWorldSpace(DropFilm.heading(s))
			local x = stage.RightVector
			airPart.CFrame = CFrame.fromMatrix(mid + v * 70 + x * 12, x, -v, x:Cross(-v)) -- ahead of the pod; its top face points back at us
		end
		if camera then
			local pt, on = camera:WorldToViewportPoint(cam.Position + sun * 1000)
			local x, y = pt.X / camera.ViewportSize.X, pt.Y / camera.ViewportSize.Y
			local clear = math.acos(math.clamp(-dir:Dot(sun), -1, 1)) - math.asin(math.min(1, R / d)) -- over the planet's edge?
			local want = if on then math.clamp((clear + 0.015) / 0.03, 0, 1) * math.clamp((0.5 - math.max(math.abs(x - 0.5), math.abs(y - 0.5))) / 0.15, 0, 1) else 0
			local now = os.clock()
			flareK += (want - flareK) * (1 - math.exp(-math.min(now - flareAt, 0.1) * 9))
			flareAt = now
			flarePart.CFrame = CFrame.fromMatrix(cam.Position + sun * FLARE, cam.RightVector, cam.UpVector)
			local tall = 2 * FLARE * math.tan(math.rad(camera.FieldOfView / 2))
			for _, f in flares do
				local w, out = f.wide * tall, f.long * tall / 2
				f.a.Position, f.b.Position = Vector3.new(-out, 0, 0), Vector3.new(out, 0, 0)
				f.beam.Width0, f.beam.Width1, f.beam.Brightness, f.beam.Enabled = w, w, f.bright * flareK, flareK > 0.02
			end
		end
	end
	local function destroy()
		folder:Destroy()
	end
	return { stage = stage, step = step, destroy = destroy }
end

return DropSet
