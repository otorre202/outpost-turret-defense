--!strict
-- The Long Watch's surfaces and paint (owner's reference photos, 2026-12-22): worn neutral gunmetal, plated walls, grip-plate deck.
-- Run in Studio Edit after LongWatchBuild, or to change the palette:
--   require(game.ServerStorage.Tests.Tools.ShipSurfaces:Clone()).apply(workspace.LongWatch)
-- Uses one shared MaterialVariant per surface. A SurfaceAppearance on each of 344 pieces asked Roblox for 344 texture packs, which
-- it rate limits, and the ship turned white (BUG-047).
local MaterialService = game:GetService("MaterialService")

local Surfaces = {}

local TILE = { LW_Paint = 8, LW_Hull = 15, LW_Deck = 8, LW_Steel = 8, LW_Plating = 40, MAT_Polymer = 2.5, MAT_Gloss = 6 } -- studs. Smaller hull plates look like bricks on the narrow frames
-- uploaded 2026-12-22 from Assets/Long Watch surfaces v01: color v02, normal, roughness v02, metalness. The wear in v02 is from the owner's
-- photo sources (Texture Ninja, CC0) and his Iron 3 set (ShareTextures)
Surfaces.SETS = {
	LW_Paint = { 140008120735628, 82023448846822, 83505612167803, 135335973202589 },
	LW_Hull = { 107276290632660, 133863599488146, 73118587590672, 121201794204134 },
	LW_Deck = { 90814784148133, 79915900231609, 112229304541535, 83131039879192 },
	LW_Steel = { 78524059867713, 75250980312587, 76592815754322, 100290812575050 },
	LW_Plating = { 134838515943756, 96613476792707, 99241942516868, 89722092595705 }, -- the ship from outside
	-- Assets/Material kit v01, for everything: guns, vehicles, characters. 0 = no map. Glass film, leak, dust and glare are in ShipLife
	MAT_Polymer = { 80796003319205, 110400814079004, 103393662432803, 0 },
	MAT_Gloss = { 0, 0, 79730788953202, 0 },
} :: { [string]: { number } }

-- by the last word of a piece's name: surface, color. Judge them on graphics 14 and up; ShipLight darkens them below that.
Surfaces.PAINT = {
	Hull = { "LW_Hull", Color3.fromRGB(64, 66, 70) },
	Plate = { "LW_Paint", Color3.fromRGB(58, 60, 64) },
	Dark = { "LW_Paint", Color3.fromRGB(28, 29, 31) },
	Deck = { "LW_Deck", Color3.fromRGB(76, 76, 77) },
	Olive = { "LW_Paint", Color3.fromRGB(58, 60, 42) },
	Yellow = { "LW_Paint", Color3.fromRGB(160, 104, 24) },
	Pale = { "LW_Paint", Color3.fromRGB(110, 109, 104) },
	Steel = { "LW_Steel", Color3.fromRGB(90, 91, 94) },
} :: { [string]: { any } }
-- pieces that differ from their kind
Surfaces.PIECES = {
	Wall_Upper_Plate = { "LW_Paint", Color3.fromRGB(42, 44, 48) },
	Ceiling_Plate = { "LW_Hull", Color3.fromRGB(46, 48, 52) },
	Rib_Plate = { "LW_Paint", Color3.fromRGB(48, 50, 54) },
	Pressure_Door_Plate = { "LW_Paint", Color3.fromRGB(66, 66, 67) },
	Bay_Leaf_Hazard = { "LW_Paint", Color3.fromRGB(160, 104, 24) }, -- the stripes need a UV map, which this mesh has not
	Crate_Dark = { "MAT_Polymer", Color3.fromRGB(34, 35, 37) },
	Rib_Dark = { "MAT_Polymer", Color3.fromRGB(30, 31, 33) },
	Release_Collar_Dark = { "MAT_Polymer", Color3.fromRGB(30, 31, 33) },
	Weaponsmith_Bench_Screen = { "MAT_Gloss", Color3.fromRGB(12, 14, 17) },
} :: { [string]: { any } }

function Surfaces.variants()
	for name, ids in Surfaces.SETS do
		local v = MaterialService:FindFirstChild(name) :: any
		if not v then
			v = Instance.new("MaterialVariant")
			v.Name, v.BaseMaterial, v.Parent = name, Enum.Material.Metal, MaterialService
		end
		v.StudsPerTile = TILE[name]
		for i, map in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
			v[map] = if ids[i] > 0 then "rbxassetid://" .. ids[i] else ""
		end
	end
end

function Surfaces.apply(ship: Instance): number
	Surfaces.variants()
	local done = 0
	for _, p in ship:GetDescendants() do
		local look = if p:IsA("MeshPart") then Surfaces.PIECES[p.Name] or Surfaces.PAINT[p.Name:match("_(%a+)$") or ""] else nil
		if look and p:IsA("MeshPart") then
			local old = p:FindFirstChildOfClass("SurfaceAppearance")
			if old then
				old:Destroy()
			end
			p.Material, p.MaterialVariant, p.Color = Enum.Material.Metal, look[1], look[2]
			done += 1
		end
	end
	for _, l in ship:GetDescendants() do -- white work light over the deck and the two counters
		if l:IsA("SpotLight") and l.Range == 52 then
			l.Brightness, l.Color = 1.7, Color3.fromRGB(226, 236, 250)
		elseif l:IsA("SpotLight") and l.Range == 26 then
			l.Brightness = 2
		end
	end
	for _, p in ship:GetDescendants() do -- lit letters: the plates behind them are too dark to read painted ones
		if p:IsA("BasePart") and p.Name:match("^Sign_.+_Paint$") then
			p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(176, 186, 190)
		end
	end
	local lights = ship:FindFirstChild("Lights")
	for _, x in if lights and not lights:FindFirstChild("AftLight") then { -14, 14 } else {} do -- the wall behind the spawn
		local lamp = Instance.new("Part")
		lamp.Name, lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.Transparency, lamp.Size = "AftLight", true, false, false, false, 1, Vector3.one * 0.4
		lamp.CFrame = (ship :: Model):GetPivot() * CFrame.lookAt(Vector3.new(x, 16, 19), Vector3.new(x * 1.15, 5, 31))
		local l = Instance.new("SpotLight")
		l.Face, l.Range, l.Angle, l.Brightness, l.Color, l.Shadows, l.Parent = Enum.NormalId.Front, 27, 105, 3, Color3.fromRGB(255, 196, 140), false, lamp
		lamp.Parent = lights
	end
	return done
end

return Surfaces
