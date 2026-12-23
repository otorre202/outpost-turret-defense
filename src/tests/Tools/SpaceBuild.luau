--!strict
-- Puts the two uploaded models of the space scene together, in ReplicatedStorage.Assets. Run in Studio Edit, then save the place:
--   require(game.ServerStorage.Tests.Tools.SpaceBuild:Clone()).ship(model) -- LongWatch_Exterior_v02, asset 117920856848520
--   require(game.ServerStorage.Tests.Tools.SpaceBuild:Clone()).planet(model) -- PlanetDome_v01, asset 107502219312341
-- LongWatchExterior: its pivot is the middle of the ship, bow at -Z. PlanetLayers: Ground, Cloud and High, half balls 100 studs in
-- radius around the pivot, their picture's middle at +Y. Client code clones both (Drop.client, PlanetLayers).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(script.Parent and script.Parent:FindFirstChild("ShipSurfaces") or game:GetService("ServerStorage").Tests.Tools.ShipSurfaces) :: any

local Build = {}
local TURN = CFrame.Angles(0, math.pi, 0) -- the importer turns a mesh half round inside its part
local KNOWN, KNOWN_AT = "LW_Hull_Trim", Vector3.new(0, -7.05, -7.66) -- where this piece belongs, from the export

local LOOK: { [string]: { any } } = {
	Armor = { "LW_Plating", Color3.fromRGB(150, 154, 162) },
	Trim = { "LW_Plating", Color3.fromRGB(92, 96, 104) },
	Dark = { "LW_Steel", Color3.fromRGB(60, 63, 70) },
	Yellow = { "LW_Paint", Color3.fromRGB(190, 126, 28) },
	Black = { "LW_Paint", Color3.fromRGB(26, 27, 29) },
	Letter = { "LW_Paint", Color3.fromRGB(225, 226, 228) },
	Cyan = { Enum.Material.Neon, Color3.fromRGB(86, 213, 255) },
	Core = { Enum.Material.Neon, Color3.fromRGB(190, 238, 255) },
	Glass = { Enum.Material.Neon, Color3.fromRGB(70, 140, 178) },
	Window = { Enum.Material.Neon, Color3.fromRGB(255, 206, 142) },
	Amber = { Enum.Material.Neon, Color3.fromRGB(255, 160, 57) },
}

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
end
local function put(name: string): Model
	local old = ReplicatedStorage.Assets:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name, m.WorldPivot, m.Parent = name, CFrame.identity, ReplicatedStorage.Assets
	return m
end

-- Wear, where use puts it: scorch blown aft from the pod chutes, oil streaks along the belly, runs down the sides. Measured on the
-- real hull (flat spots only), as { black?, middle facing out with the streak's start on top, width, length }.
local v = Vector3.new
local LEAK, SOFT = "rbxassetid://130265853877922", "rbxasset://textures/particles/smoke_main.dds"
local WEAR: { { any } } = {
	{ true, CFrame.lookAlong(v(11.5, -42.3, 14), v(0, -1, 0), v(0, 0, -1)), 26, 62 },
	{ true, CFrame.lookAlong(v(-11.5, -42.3, 14), v(0, -1, 0), v(0, 0, -1)), 26, 62 },
	{ false, CFrame.lookAlong(v(21.7, -40.7, 0.7), v(0, -1, 0), v(0, 0, -1)), 10, 31 },
	{ false, CFrame.lookAlong(v(42.9, -23.0, 34.2), v(0, -1, 0), v(0, 0, -1)), 8, 21 },
	{ false, CFrame.lookAlong(v(24.9, -39.5, 60.0), v(0.530, -0.848, 0), v(0, 0, -1)), 7, 23 },
	{ false, CFrame.lookAlong(v(29.1, -37.7, -48.5), v(0.530, -0.848, 0), v(0, 0, -1)), 9, 29 },
	{ false, CFrame.lookAlong(v(47.7, -19.1, -35.9), v(0.662, -0.750, 0), v(0, 0, -1)), 10, 31 },
	{ false, CFrame.lookAlong(v(27.5, -21.0, -133.1), v(0.824, -0.566, -0.031), v(-0.026, 0.018, -1)), 6, 18 },
	{ false, CFrame.lookAlong(v(34.7, -31.3, -71.8), v(0.922, -0.388, 0), v(0, 0, -1)), 7, 22 },
	{ false, CFrame.lookAlong(v(44.1, -21.7, -58.6), v(0.676, -0.737, 0), v(0, 0, -1)), 7, 24 },
	{ false, CFrame.lookAlong(v(19.7, -40.3, -58.8), v(0, -1, 0), v(0, 0, -1)), 8, 20 },
	{ false, CFrame.lookAlong(v(-27.4, -21.5, -126.4), v(-0.824, -0.566, -0.031), v(0.026, 0.018, -1)), 8, 19 },
	{ false, CFrame.lookAlong(v(-43.6, -23.0, 57.7), v(0, -1, 0), v(0, 0, -1)), 6, 14 },
	{ false, CFrame.lookAlong(v(-19.7, -40.8, 6.6), v(0, -1, 0), v(0, 0, -1)), 9, 26 },
	{ false, CFrame.lookAlong(v(-32.9, -34.2, -76.5), v(-0.922, -0.388, 0), v(0, 0, -1)), 8, 17 },
	{ false, CFrame.lookAlong(v(-31.5, -29.7, 34.0), v(-0.934, -0.356, 0), v(0, 0, -1)), 6, 16 },
	{ false, CFrame.lookAlong(v(-46.7, -19.9, -37.9), v(-0.662, -0.750, 0), v(0, 0, -1)), 8, 28 },
	{ false, CFrame.lookAlong(v(-30.5, -36.9, -6.7), v(-0.530, -0.848, 0), v(0, 0, -1)), 8, 25 },
	{ false, CFrame.lookAlong(v(-20.0, -40.4, -65.9), v(0, -1, 0), v(0, 0, -1)), 9, 25 },
	{ false, CFrame.lookAlong(v(-48.9, -21.7, 8.5), v(-0.662, -0.750, 0), v(0, 0, -1)), 9, 21 },
	{ false, CFrame.lookAlong(v(35.8, -4.7, 47.2), v(1, 0, 0), v(0, 1, 0)), 9, 14 },
	{ false, CFrame.lookAlong(v(35.8, 1.8, 15.1), v(1, 0, 0), v(0, 1, 0)), 7, 11 },
	{ false, CFrame.lookAlong(v(35.8, -6.9, 76.2), v(1, 0, 0), v(0, 1, 0)), 9, 13 },
	{ false, CFrame.lookAlong(v(32.2, 4.4, -116.5), v(1, 0, -0.031), v(0, 1, 0)), 9, 13 },
	{ false, CFrame.lookAlong(v(89.9, -8.7, 110.3), v(1, 0, 0), v(0, 1, 0)), 7, 11 },
	{ false, CFrame.lookAlong(v(52.5, -13.8, -66.4), v(0.707, -0.707, 0), v(0.707, 0.707, 0)), 7, 10 },
	{ false, CFrame.lookAlong(v(-89.4, -14.8, 132.1), v(-1, 0, 0), v(0, 1, 0)), 7, 10 },
	{ false, CFrame.lookAlong(v(-35.8, 0.4, 55.3), v(-1, 0, 0), v(0, 1, 0)), 8, 12 },
	{ false, CFrame.lookAlong(v(-31.3, 2.1, -137.4), v(-1, 0, -0.031), v(0, 1, 0)), 6, 9 },
	{ false, CFrame.lookAlong(v(-90.9, 11.1, 159.3), v(-1, 0, 0), v(0, 1, 0)), 9, 13 },
	{ false, CFrame.lookAlong(v(-38.0, 1.8, -58.4), v(-1, 0, 0), v(0, 1, 0)), 6, 9 },
	{ false, CFrame.lookAlong(v(-54.4, -6.9, -19.4), v(-1, 0, 0), v(0, 1, 0)), 7, 11 },
}
local function wear(ship: Model)
	local set = Instance.new("Model") -- low graphics leaves this one out
	set.Name = "Wear"
	for _, w in WEAR do
		local p = Instance.new("Part")
		still(p)
		p.Transparency, p.Size, p.CFrame = 1, v(w[3], w[4], 0.05), w[2]
		local d = Instance.new("Decal")
		d.Texture, d.Face, d.Color3 = LEAK, Enum.NormalId.Front, if w[1] then Color3.fromRGB(12, 12, 13) else Color3.fromRGB(110, 100, 92)
		d.Parent, p.Parent = p, set
	end
	set.Parent = ship
end

-- The burn behind the four engine bells: a tight white heart in a wide blue one.
local function burn(ship: Model)
	local p = Instance.new("Part")
	still(p)
	p.Name, p.Transparency, p.Size, p.CFrame = "Burn", 1, Vector3.one, CFrame.identity
	for _, x in { -67.5, 67.5 } do
		for _, y in { -17.7, 17.7 } do
			for _, b in { { 30, 210, Color3.fromRGB(70, 160, 255), 0.35, 3 }, { 15, 110, Color3.fromRGB(215, 240, 255), 0.1, 5 } } :: { { any } } do
				local a0, a1, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
				a0.Position, a1.Position = v(x, y, 200 - b[2] * 0.25), v(x, y, 200 + b[2] * 0.75) -- the soft picture is brightest in its middle
				a0.Parent, a1.Parent = p, p
				beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = SOFT, Enum.TextureMode.Stretch, 1, 0
				beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Width0, beam.Width1 = a0, a1, true, b[1] * 1.3, b[1] * 0.6
				beam.Color, beam.Transparency, beam.Brightness, beam.LightEmission, beam.LightInfluence = ColorSequence.new(b[3]), NumberSequence.new({ NumberSequenceKeypoint.new(0, b[4]), NumberSequenceKeypoint.new(0.4, b[4]), NumberSequenceKeypoint.new(1, 1) }), b[5], 1, 0
				beam.Parent = p
			end
		end
	end
	p.Parent = ship
end

function Build.ship(import: Model): number
	Surfaces.variants()
	local known = import:FindFirstChild(KNOWN, true) :: BasePart
	local middle = known.CFrame * TURN * CFrame.new(-KNOWN_AT)
	local ship, n = put("LongWatchExterior"), 0
	for _, d in import:GetDescendants() do
		local look = LOOK[d.Name:match("^LW_%a+_(%a+)") or ""]
		if d:IsA("MeshPart") and look then
			local p = d:Clone()
			still(p)
			p.CFrame, p.Color = middle:ToObjectSpace(d.CFrame), look[2]
			if typeof(look[1]) == "string" then
				p.Material, p.MaterialVariant = Enum.Material.Metal, look[1]
				p.CastShadow = p.Name:find("Hull") ~= nil or p.Name:find("Engine") ~= nil
			else
				p.Material = look[1]
			end
			p.Parent = ship
			n += 1
		end
	end
	wear(ship)
	burn(ship)
	return n
end

function Build.planet(import: Model)
	local src = import:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	local set = put("PlanetLayers")
	for name, maps in {
		Ground = { ColorMap = 102579048586194, NormalMap = 139178496276767, RoughnessMap = 120354954009088, Glow = 136856339681053, strength = 1.3 },
		Cloud = { ColorMap = 106488637164907, Glow = 100231135355454, strength = 1.8 },
		High = { ColorMap = 138852720099808 },
	} :: { [string]: any } do
		local p = src:Clone()
		still(p)
		p.Name, p.Material, p.Color, p.CFrame = name, Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), CFrame.new(0, src.Size.Y / 2, 0) * TURN
		local s = Instance.new("SurfaceAppearance") :: any
		p.Transparency = if name == "Ground" then 0 else 0.02 -- at 0 the engine cuts the picture out hard instead of blending it
		s.AlphaMode = if name == "Ground" then Enum.AlphaMode.Opaque else Enum.AlphaMode.Transparency
		for _, map in { "ColorMap", "NormalMap", "RoughnessMap" } do
			if maps[map] then
				s[map] = "rbxassetid://" .. maps[map]
			end
		end
		if maps.Glow then
			s.EmissiveMaskContent, s.EmissiveStrength = Content.fromUri("rbxassetid://" .. maps.Glow), maps.strength
		end
		s.Parent, p.Parent = p, set
	end
end

return Build
