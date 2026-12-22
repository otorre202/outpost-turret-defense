--!strict
-- The set for the space half of the capsule drop: the planet with the war on its dark side, the sunlit edge
-- of its air, the launch cradle, ice, thin air rushing past, and the lens flare. Everything is placed once in
-- DropFilm's stage and stays put; only the cameras and the pod move. Own drop, this client only.
-- Miniature-photography rules: one hard sun, near-black fill, small loose things for scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CinematicAssets = require(ReplicatedStorage.Shared.Config.CinematicAssets)
local DropFilm = require(ReplicatedStorage.Shared.Rules.DropFilm)

local DropSet = {}
export type Set = { stage: CFrame, step: (s: number, cam: CFrame) -> (), destroy: () -> () }

local SOFT = "rbxasset://textures/particles/smoke_main.dds"
local R, C = DropFilm.PLANET_RADIUS, DropFilm.PLANET
local GLOW = 1500 -- studs across the glow plane
local T = DropFilm.T

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
end

-- The lit edge of the air on a see-through plane behind the planet's edge, bright toward the sun and gone on
-- the far side. Strokes that all start at the same circle, the widest at the back: side by side they show seams.
local function edgeGlow(parent: Instance): BasePart
	local plane = Instance.new("Part")
	plane.Name, plane.Transparency = "EdgeGlow", 1
	still(plane)
	plane.Parent = parent
	local sg = Instance.new("SurfaceGui")
	sg.Face, sg.LightInfluence, sg.Brightness = Enum.NormalId.Front, 0, 1.8
	sg.SizingMode, sg.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(1024, 1024)
	sg.Parent = plane
	local rings, step = 24, 2
	local function alpha(i: number): number
		return if i >= rings then 0 else 0.95 * (1 - i / rings) ^ 3.2
	end
	local r = math.floor(R * 1024 / GLOW) - 3
	for i = rings - 1, 0, -1 do
		local u = i / (rings - 1)
		local f = Instance.new("Frame")
		f.AnchorPoint, f.Position, f.Size, f.BackgroundTransparency = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(2 * r, 2 * r), 1
		local c = Instance.new("UICorner")
		c.CornerRadius, c.Parent = UDim.new(1, 0), f
		local st = Instance.new("UIStroke")
		st.Thickness, st.Color = (i + 1) * step, Color3.fromRGB(225, 242, 255):Lerp(Color3.fromRGB(35, 95, 255), math.min(1, u * 2))
		st.Transparency = (1 - alpha(i)) / (1 - alpha(i + 1)) -- what this stroke adds over the ones behind it
		local g = Instance.new("UIGradient")
		g.Rotation = 90 -- the plane's top edge points at the sun
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.16, 0.15), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(0.5, 0.93), NumberSequenceKeypoint.new(1, 1) })
		g.Parent, st.Parent, f.Parent = st, f, sg
	end
	return plane
end

type Fire = { part: BasePart, seed: number, flash: boolean }
-- The war below: clusters of fires and gun flashes on the dark side, where the pod is headed.
local function fires(parent: Instance, stage: CFrame): { Fire }
	local rng, list = Random.new(7), {}
	for _, c in { { 14, 5 }, { 20, -12 }, { 25, 12 }, { 30, -3 }, { 34, -20 }, { 37, 16 }, { 40, -8 } } do
		for i = 1, 6 do
			local a, b = math.rad(c[1] + rng:NextNumber(-2.6, 2.6)), math.rad(c[2] + rng:NextNumber(-3.6, 3.6))
			local dir = Vector3.new(math.sin(b), math.cos(a) * math.cos(b), -math.sin(a) * math.cos(b)) -- from the planet's centre
			local p = Instance.new("Part")
			p.Shape, p.Material, p.Size = Enum.PartType.Ball, Enum.Material.Neon, Vector3.one * rng:NextNumber(0.6, 1.5)
			local flash = i > 4
			p.Name, p.Color = "Fire", if flash then Color3.fromRGB(255, 228, 205) else Color3.fromRGB(255, 122, 45)
			still(p)
			p.CFrame = stage * CFrame.new(C + dir * R)
			p.Parent = parent
			table.insert(list, { part = p, seed = rng:NextNumber(0, 100), flash = flash })
		end
	end
	return list
end

-- The cradle under the Long Watch the pod drops out of. Stand-in shapes, near-black: the ship overhaul
-- brings the real mesh. Open on the sun side, so the planet's edge shows past the pod.
local function cradle(parent: Instance, stage: CFrame): { BasePart }
	local function part(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): BasePart
		local p = Instance.new("Part")
		still(p)
		p.Name, p.Size, p.CFrame, p.Color, p.Material = "Cradle", size, stage * cf, color, mat
		p.Parent = parent
		return p
	end
	for i = 0, 7 do
		if i < 3 or i > 5 then
			local a = CFrame.Angles(0, i * math.pi / 4, 0)
			part(Vector3.new(8.2, 3, 2), a * CFrame.new(0, 13, 9.4), Color3.fromRGB(74, 78, 86), Enum.Material.Concrete) -- matt: on metal the sun burns a white patch
			part(Vector3.new(9.4, 0.8, 4), a * CFrame.new(0, 11.2, 10.6), Color3.fromRGB(52, 55, 62), Enum.Material.DiamondPlate)
			part(Vector3.new(1.2, 0.08, 0.06), a * CFrame.new(0, 14.2, 8.38), Color3.fromRGB(150, 88, 18), Enum.Material.Neon)
		end
	end
	local arms = {}
	for _, x in { -1, 1 } do
		table.insert(arms, part(Vector3.new(4.6, 0.7, 0.9), CFrame.new(x * 6.4, 12.6, 0.6), Color3.fromRGB(58, 54, 50), Enum.Material.Metal))
		-- the work lights, up by the lens and out of frame: the reason the pod is warm in here
		local lamp = part(Vector3.new(0.5, 0.5, 0.5), CFrame.lookAt(Vector3.new(x * 8, 23, 7), Vector3.new(0, 4, 0)), Color3.fromRGB(40, 42, 48), Enum.Material.Metal)
		local l = Instance.new("SpotLight")
		l.Color, l.Range, l.Brightness, l.Angle, l.Face, l.Shadows = Color3.fromRGB(255, 200, 140), 40, if x > 0 then 9 else 3, 54, Enum.NormalId.Front, false
		l.Parent = lamp
	end
	return arms
end

function DropSet.build(parent: Instance, gui: Instance?, sun: Vector3, origin: Vector3, low: boolean): Set
	local stage = DropFilm.stage(sun, origin)
	local folder = Instance.new("Folder")
	folder.Name = "DropSet"

	local src = ReplicatedStorage.Assets:FindFirstChild(CinematicAssets.planetMesh)
	local planet: BasePart
	if src and src:IsA("MeshPart") then
		planet = src:Clone()
	else
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		planet = b
	end
	still(planet)
	planet.Name, planet.Material, planet.Color, planet.Size = "Planet", Enum.Material.Sand, Color3.fromRGB(48, 53, 66), Vector3.one * R * 2
	planet.CFrame = stage * CFrame.new(C)
	planet.Parent = folder
	local centre = planet.Position
	local plane = edgeGlow(folder)
	local burning = fires(folder, stage)
	local arms = cradle(folder, stage)
	-- Each release piston purges separately. Local fixtures travel with the jaws.
	for i, arm in arms do
		local side = if i == 1 then -1 else 1
		local tip = Instance.new("Attachment")
		tip.Position = Vector3.new(-side * 1.85, 0.38, 0)
		tip.Parent = arm
		local lamp = Instance.new("PointLight")
		lamp.Color = if i == 1 then Color3.fromRGB(122,191,255) else Color3.fromRGB(255,175,101)
		lamp.Range, lamp.Brightness, lamp.Shadows, lamp.Parent = 14, 3, false, tip
		local purge = Instance.new("ParticleEmitter")
		purge.Name, purge.Texture, purge.Rate = "Purge", SOFT, 0
		purge.Lifetime, purge.Speed = NumberRange.new(0.18,0.43), NumberRange.new(12,21)
		purge.SpreadAngle, purge.Drag = Vector2.new(18,18), 4
		purge.Color = ColorSequence.new(Color3.fromRGB(190,222,255))
		purge.Size, purge.Transparency = NumberSequence.new(0.18,1.9), NumberSequence.new(0.27,1)
		purge.LightInfluence, purge.LightEmission, purge.Parent = 0, 0.45, tip
	end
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
	local armRest = {}
	for i, a in arms do
		armRest[i] = a.CFrame
	end

	-- a weak cool fill on the camera's side, so the pod's near face reads against the black
	local fillPart = Instance.new("Part")
	still(fillPart)
	fillPart.Name, fillPart.Transparency, fillPart.Size = "Fill", 1, Vector3.one * 0.2
	local fill = Instance.new("SpotLight") -- aimed at the pod, so it never burns the cradle walls beside it
	fill.Color, fill.Range, fill.Angle, fill.Face = Color3.fromRGB(205, 215, 235), 60, 55, Enum.NormalId.Front
	fill.Parent, fillPart.Parent = fillPart, folder

	-- frost and gas shaken loose as the clamps open: drifts, never falls
	local vent = Instance.new("Part")
	still(vent)
	vent.Name, vent.Transparency, vent.Size, vent.CFrame = "Vent", 1, Vector3.new(9, 1, 9), stage * CFrame.new(0, 11, 0)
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

	-- anamorphic streak across the sun
	local streaks: { Frame } = {}
	if gui then
		for _, spec in { { 1.4, 0.003, 0.5 }, { 0.7, 0.014, 0.86 } } do
			local f = Instance.new("Frame")
			f.AnchorPoint, f.BorderSizePixel, f.BackgroundColor3, f.Size = Vector2.new(0.5, 0.5), 0, Color3.fromRGB(150, 195, 255), UDim2.fromScale(spec[1], spec[2])
			f.BackgroundTransparency, f.Visible, f.ZIndex = spec[3], false, 0 -- under the letterbox bars
			local g = Instance.new("UIGradient")
			g.Transparency, g.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), f
			f:SetAttribute("Base", spec[3])
			f.Parent = gui
			table.insert(streaks, f)
		end
	end
	folder.Parent = parent

	local released, flareK = false, 0
	local camera = Workspace.CurrentCamera
	local function step(s: number, cam: CFrame)
		local off = cam.Position - centre
		local d = off.Magnitude
		local dir = off.Unit
		-- the visible edge of a sphere is a smaller circle, nearer the camera than its centre
		local k = math.sqrt(math.max(0.01, 1 - (R / d) ^ 2))
		-- hung 320 studs out, past the pod, and shrunk to match: phones cull it at the planet's real distance
		local near = 320 / (d - R * R / d)
		plane.Size = Vector3.new(GLOW * k * near, GLOW * k * near, 0.2)
		plane.CFrame = CFrame.lookAt(cam.Position - dir * 320, cam.Position, (sun - dir * sun:Dot(dir)).Unit)
		local mid = stage * DropFilm.middle(s)
		local pod = stage * DropFilm.pod(s)
		for i,marker in markers do
			marker.CFrame = pod * CFrame.new(if i == 1 then -3.32 else 3.32, 13.63, -0.08)
			marker.Transparency = if s < T.release then 0.45 else 0
		end
		fillPart.CFrame = CFrame.lookAt(mid + (cam.Position - mid).Unit * 16 + (if s < T.pass then cam.RightVector * 7 + cam.UpVector * 3 else cam.UpVector * 9 - cam.RightVector * 7), mid)
		fill.Brightness = if s < T.pass then 6.0 - 2.0 * math.clamp(s - T.release, 0, 1) elseif s < T.entry then 4.2 else 1.55
		for _, f in burning do
			local n = math.noise(s * (if f.flash then 9 else 3), f.seed)
			if (f.part.Position - cam.Position).Magnitude < 200 then
				f.part.Transparency = 1 -- close up they read as balls, not fires
				continue
			end
			f.part.Transparency = if f.flash then (if n > 0.28 then 0 else 1) else 0.25 - n * 0.6
		end
		if s >= T.release and s < T.pass then
			if not released then
				released = true
				for _, arm in arms do
					local purge = arm:FindFirstChild("Purge", true)
					if purge and purge:IsA("ParticleEmitter") then purge:Emit(if low then 5 else 12) end
				end
				ice:Emit(if low then 40 else 140)
				gas:Emit(if low then 14 else 34)
			end
			local u = math.clamp((s - T.release) / 0.22, 0, 1)
			for i, a in arms do
				a.CFrame = armRest[i] * CFrame.new((if i == 1 then -3.2 else 3.2) * (1 - (1 - u) ^ 3), 0, 0)
			end
		end
		local thin = if s < T.entry then 0 else math.clamp((s - T.entry - 0.3) / 1.6, 0, 1)
		air.Rate = thin * (if low then 25 else 90)
		if thin > 0 then
			local v = stage:VectorToWorldSpace(DropFilm.heading(s))
			local x = stage.RightVector
			airPart.CFrame = CFrame.fromMatrix(mid + v * 70 + x * 12, x, -v, x:Cross(-v)) -- ahead of the pod; its top face points back at us
		end
		if #streaks > 0 and camera then
			local pt, on = camera:WorldToViewportPoint(cam.Position + sun * 1000)
			local toC = -dir
			local clear = math.acos(math.clamp(toC:Dot(sun), -1, 1)) - math.asin(math.min(1, R / d)) -- over the planet's edge?
			local behindPod = (mid - cam.Position).Unit:Dot(sun) > math.cos(math.atan(4.5 / (mid - cam.Position).Magnitude))
			flareK += ((if on and clear > -0.01 and not behindPod then 1 else 0) - flareK) * 0.2
			local vp = camera.ViewportSize
			for _, f in streaks do
				f.Visible = flareK > 0.02
				f.Position = UDim2.fromScale(pt.X / vp.X, pt.Y / vp.Y)
				local base = f:GetAttribute("Base") :: number
				f.BackgroundTransparency = 1 - (1 - base) * flareK
			end
		end
	end
	local function destroy()
		folder:Destroy()
		for _, f in streaks do
			f:Destroy()
		end
		table.clear(streaks)
	end
	return { stage = stage, step = step, destroy = destroy }
end

return DropSet
