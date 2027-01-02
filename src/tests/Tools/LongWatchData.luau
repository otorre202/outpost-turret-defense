--!strict
-- The new Long Watch (A02, 2027-01-01): what every mesh looks like, where the moving parts, invisible walls and lamps are. Written by
-- Blender_A02/deliver2.py, lamps and paint tuned in a playtest since; LongWatchBuild reads it. Deck studs: X right, Y up, Z aft; the middle of the deck floor is 0,0,0.
local D = {}

-- by the last word of a piece's name: material, variant, color, transparency
D.LOOK = {
	Ivory = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(255, 255, 243), 0 },
	Hull = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(122, 128, 144), 0 },
	Panel = { Enum.Material.Metal, "LW_Hull", Color3.fromRGB(132, 138, 155), 0 },
	Dark = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(75, 79, 87), 0 },
	Deck = { Enum.Material.Metal, "LW_DeckPolished", Color3.fromRGB(138, 145, 156), 0 },
	Plate = { Enum.Material.Metal, "LW_Steel", Color3.fromRGB(132, 138, 148), 0 },
	Steel = { Enum.Material.Metal, "LW_Steel", Color3.fromRGB(211, 213, 218), 0 },
	Brass = { Enum.Material.Metal, "LW_Steel", Color3.fromRGB(228, 182, 112), 0 },
	Gold = { Enum.Material.Metal, "LW_Steel", Color3.fromRGB(255, 206, 130), 0 },
	Yellow = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(246, 162, 44), 0 },
	Letter = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(255, 255, 255), 0 },
	Rubber = { Enum.Material.Metal, "MAT_Polymer", Color3.fromRGB(41, 41, 44), 0 },
	Olive = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(102, 103, 89), 0 },
	Stone = { Enum.Material.Metal, "LW_Steel", Color3.fromRGB(136, 134, 132), 0 },
	Peg = { Enum.Material.SmoothPlastic, "", Color3.fromRGB(182, 163, 138), 0 },
	Cloth = { Enum.Material.Fabric, "", Color3.fromRGB(29, 96, 98), 0 },
	Edge = { Enum.Material.Metal, "LW_Steel", Color3.fromRGB(169, 171, 175), 0 },
	EdgePale = { Enum.Material.Metal, "LW_Paint", Color3.fromRGB(206, 201, 189), 0 },
	Warm = { Enum.Material.Neon, "", Color3.fromRGB(255, 186, 164), 0 },
	Cyan = { Enum.Material.Neon, "", Color3.fromRGB(70, 200, 255), 0 },
	Green = { Enum.Material.Neon, "", Color3.fromRGB(90, 255, 140), 0 },
	Red = { Enum.Material.Neon, "", Color3.fromRGB(255, 70, 50), 0 },
	Ready = { Enum.Material.Neon, "", Color3.fromRGB(110, 255, 150), 0 },
	Screen = { Enum.Material.SmoothPlastic, "", Color3.fromRGB(12, 16, 24), 0 }, -- a SurfaceGui or texture goes on it
	Feed = { Enum.Material.SmoothPlastic, "", Color3.fromRGB(12, 16, 24), 0 }, -- a SurfaceGui or texture goes on it
	Holo = { Enum.Material.Neon, "", Color3.fromRGB(70, 210, 255), 0.45 },
	Glass = { Enum.Material.SmoothPlastic, "", Color3.fromRGB(150, 200, 230), 0.94 }, -- as the bay window today
} :: { [string]: { any } }

-- what moves: piece group, its name, CFrame components
D.MOVING = {
	{ "Bridge", "Bridge_0_-1", CFrame.new(0.0, 0.0, -16.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bridge", "Bridge_0_1", CFrame.new(0.0, 0.0, -16.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Bridge", "Bridge_1_-1", CFrame.new(-0.0, 0.0, 32.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Bridge", "Bridge_1_1", CFrame.new(-0.0, 0.0, 32.5, 1.0, 0.0, -0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Number1", "Hatch1_Number", CFrame.new(-11.3, -0.8, -17.0, -0.204331, -0.173176, -0.963408, 0.155766, 0.965903, -0.206653, 0.966386, -0.192304, -0.170393) },
	{ "ClampYoke", "Clamp1_Yoke", CFrame.new(-11.3, -0.8, -17.0, -0.204331, -0.173176, -0.963408, 0.155766, 0.965903, -0.206653, 0.966386, -0.192304, -0.170393) },
	{ "ClampArmL", "Clamp1_ArmL", CFrame.new(-13.17392, 14.47057, -24.92746, -0.204331, -0.173176, -0.963408, 0.155766, 0.965903, -0.206653, 0.966386, -0.192304, -0.170393) },
	{ "ClampArmR", "Clamp1_ArmR", CFrame.new(-15.17632, 15.99731, -15.4569, -0.204331, -0.173176, -0.963408, 0.155766, 0.965903, -0.206653, 0.966386, -0.192304, -0.170393) },
	{ "HoistTrolley", "Hoist1", CFrame.new(-14.55616, 21.9, -20.61524, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Cables1", "Hoist_Cables_A1", CFrame.new(0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Number2", "Hatch2_Number", CFrame.new(11.3, -0.8, -17.0, -0.204331, 0.173176, 0.963408, -0.155766, 0.965903, -0.206653, -0.966386, -0.192304, -0.170393) },
	{ "ClampYoke", "Clamp2_Yoke", CFrame.new(11.3, -0.8, -17.0, -0.204331, 0.173176, 0.963408, -0.155766, 0.965903, -0.206653, -0.966386, -0.192304, -0.170393) },
	{ "ClampArmL", "Clamp2_ArmL", CFrame.new(15.17632, 15.99731, -15.4569, -0.204331, 0.173176, 0.963408, -0.155766, 0.965903, -0.206653, -0.966386, -0.192304, -0.170393) },
	{ "ClampArmR", "Clamp2_ArmR", CFrame.new(13.17392, 14.47057, -24.92746, -0.204331, 0.173176, 0.963408, -0.155766, 0.965903, -0.206653, -0.966386, -0.192304, -0.170393) },
	{ "HoistTrolley", "Hoist2", CFrame.new(14.55616, 21.9, -20.61524, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Cables2", "Hoist_Cables_A2", CFrame.new(0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Number3", "Hatch3_Number", CFrame.new(11.3, -0.8, 33.0, 0.204336, 0.173175, 0.963408, 0.155766, 0.965904, -0.206653, -0.966385, 0.192305, 0.170397) },
	{ "ClampYoke", "Clamp3_Yoke", CFrame.new(11.3, -0.8, 33.0, 0.204336, 0.173175, 0.963408, 0.155766, 0.965904, -0.206653, -0.966385, 0.192305, 0.170397) },
	{ "ClampArmL", "Clamp3_ArmL", CFrame.new(13.17392, 14.47057, 40.92746, 0.204336, 0.173175, 0.963408, 0.155766, 0.965904, -0.206653, -0.966385, 0.192305, 0.170397) },
	{ "ClampArmR", "Clamp3_ArmR", CFrame.new(15.17632, 15.99731, 31.4569, 0.204336, 0.173175, 0.963408, 0.155766, 0.965904, -0.206653, -0.966385, 0.192305, 0.170397) },
	{ "HoistTrolley", "Hoist3", CFrame.new(14.55616, 21.9, 36.61524, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Cables3", "Hoist_Cables_A3", CFrame.new(0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Number4", "Hatch4_Number", CFrame.new(-11.3, -0.8, 33.0, 0.204335, -0.173175, -0.963408, -0.155766, 0.965904, -0.206653, 0.966385, 0.192305, 0.170397) },
	{ "ClampYoke", "Clamp4_Yoke", CFrame.new(-11.3, -0.8, 33.0, 0.204335, -0.173175, -0.963408, -0.155766, 0.965904, -0.206653, 0.966385, 0.192305, 0.170397) },
	{ "ClampArmL", "Clamp4_ArmL", CFrame.new(-15.17632, 15.99731, 31.4569, 0.204335, -0.173175, -0.963408, -0.155766, 0.965904, -0.206653, 0.966385, 0.192305, 0.170397) },
	{ "ClampArmR", "Clamp4_ArmR", CFrame.new(-13.17392, 14.47057, 40.92746, 0.204335, -0.173175, -0.963408, -0.155766, 0.965904, -0.206653, 0.966385, 0.192305, 0.170397) },
	{ "HoistTrolley", "Hoist4", CFrame.new(-14.55616, 21.9, 36.61524, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Cables4", "Hoist_Cables_A4", CFrame.new(0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "CraneBridge", "Crane_Bridge", CFrame.new(44.5, 0.0, 5.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "CraneClaw", "Crane_Claw", CFrame.new(38.6, 0.0, 5.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
} :: { { any } }

-- what stops you: size, CFrame. Invisible boxes, so no mesh needs collision
D.SOLID = {
	{ "Landing_F", Vector3.new(14.0, 0.6, 8.0), CFrame.new(0.0, 2.9, -15.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F0", Vector3.new(14.0, 0.32, 1.0), CFrame.new(0.0, 0.16, -1.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F1", Vector3.new(14.0, 0.64, 1.0), CFrame.new(0.0, 0.32, -2.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F2", Vector3.new(14.0, 0.96, 1.0), CFrame.new(0.0, 0.48, -3.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F3", Vector3.new(14.0, 1.28, 1.0), CFrame.new(0.0, 0.64, -4.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F4", Vector3.new(14.0, 1.6, 1.0), CFrame.new(0.0, 0.8, -5.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F5", Vector3.new(14.0, 1.92, 1.0), CFrame.new(0.0, 0.96, -6.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F6", Vector3.new(14.0, 2.24, 1.0), CFrame.new(0.0, 1.12, -7.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F7", Vector3.new(14.0, 2.56, 1.0), CFrame.new(0.0, 1.28, -8.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F8", Vector3.new(14.0, 2.88, 1.0), CFrame.new(0.0, 1.44, -9.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Step_F9", Vector3.new(14.0, 3.2, 1.0), CFrame.new(0.0, 1.6, -10.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bridge_F-1", Vector3.new(1.55, 0.46, 5.0), CFrame.new(-7.775, 3.13, -16.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rail_F-1_stair", Vector3.new(0.24, 6.2, 13.0), CFrame.new(-7.1, 3.1, -7.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Kerb_F-1_aisle", Vector3.new(11.9, 3.0, 0.24), CFrame.new(-13.25, 1.5, -10.08, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Kerb_F-1_out", Vector3.new(0.24, 3.0, 14.24), CFrame.new(-19.2, 1.5, -17.08, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Kerb_F-1_far", Vector3.new(11.9, 3.0, 0.24), CFrame.new(-13.25, 1.5, -24.08, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bridge_F1", Vector3.new(1.55, 0.46, 5.0), CFrame.new(7.775, 3.13, -16.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rail_F1_stair", Vector3.new(0.24, 6.2, 13.0), CFrame.new(7.1, 3.1, -7.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Kerb_F1_aisle", Vector3.new(11.9, 3.0, 0.24), CFrame.new(13.25, 1.5, -10.08, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Kerb_F1_out", Vector3.new(0.24, 3.0, 14.24), CFrame.new(19.2, 1.5, -17.08, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Kerb_F1_far", Vector3.new(11.9, 3.0, 0.24), CFrame.new(13.25, 1.5, -24.08, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rail_F_far", Vector3.new(14.4, 3.0, 0.24), CFrame.new(0.0, 4.7, -19.32, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Landing_A", Vector3.new(14.0, 0.6, 8.0), CFrame.new(-0.0, 2.9, 31.0, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A0", Vector3.new(14.0, 0.32, 1.0), CFrame.new(-0.0, 0.16, 17.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A1", Vector3.new(14.0, 0.64, 1.0), CFrame.new(-0.0, 0.32, 18.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A2", Vector3.new(14.0, 0.96, 1.0), CFrame.new(-0.0, 0.48, 19.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A3", Vector3.new(14.0, 1.28, 1.0), CFrame.new(-0.0, 0.64, 20.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A4", Vector3.new(14.0, 1.6, 1.0), CFrame.new(-0.0, 0.8, 21.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A5", Vector3.new(14.0, 1.92, 1.0), CFrame.new(-0.0, 0.96, 22.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A6", Vector3.new(14.0, 2.24, 1.0), CFrame.new(-0.0, 1.12, 23.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A7", Vector3.new(14.0, 2.56, 1.0), CFrame.new(-0.0, 1.28, 24.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A8", Vector3.new(14.0, 2.88, 1.0), CFrame.new(-0.0, 1.44, 25.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Step_A9", Vector3.new(14.0, 3.2, 1.0), CFrame.new(-0.0, 1.6, 26.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Bridge_A-1", Vector3.new(1.55, 0.46, 5.0), CFrame.new(7.775, 3.13, 32.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Rail_A-1_stair", Vector3.new(0.24, 6.2, 13.0), CFrame.new(7.1, 3.1, 23.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Kerb_A-1_aisle", Vector3.new(11.9, 3.0, 0.24), CFrame.new(13.25, 1.5, 26.08, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Kerb_A-1_out", Vector3.new(0.24, 3.0, 14.24), CFrame.new(19.2, 1.5, 33.08, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Kerb_A-1_far", Vector3.new(11.9, 3.0, 0.24), CFrame.new(13.25, 1.5, 40.08, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Bridge_A1", Vector3.new(1.55, 0.46, 5.0), CFrame.new(-7.775, 3.13, 32.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Rail_A1_stair", Vector3.new(0.24, 6.2, 13.0), CFrame.new(-7.1, 3.1, 23.5, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Kerb_A1_aisle", Vector3.new(11.9, 3.0, 0.24), CFrame.new(-13.25, 1.5, 26.08, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Kerb_A1_out", Vector3.new(0.24, 3.0, 14.24), CFrame.new(-19.2, 1.5, 33.08, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Kerb_A1_far", Vector3.new(11.9, 3.0, 0.24), CFrame.new(-13.25, 1.5, 40.08, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Rail_A_far", Vector3.new(14.4, 3.0, 0.24), CFrame.new(-0.0, 4.7, 35.32, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "Wall_-1_-32", Vector3.new(1.0, 13.0, 34.0), CFrame.new(-29.5, 6.5, -15.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Wall_-1_14", Vector3.new(1.0, 13.0, 34.0), CFrame.new(-29.5, 6.5, 31.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Lintel_-1", Vector3.new(1.0, 4.0, 12.0), CFrame.new(-29.5, 14.0, 8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_-1_-29", Vector3.new(2.1, 13.0, 1.7), CFrame.new(-27.9, 6.5, -29.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_-1_-23", Vector3.new(2.1, 13.0, 1.7), CFrame.new(-27.9, 6.5, -23.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_-1_-16", Vector3.new(2.1, 13.0, 1.7), CFrame.new(-27.9, 6.5, -16.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_-1_-2", Vector3.new(2.1, 13.0, 1.7), CFrame.new(-27.9, 6.5, -2.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_-1_38", Vector3.new(2.1, 13.0, 1.7), CFrame.new(-27.9, 6.5, 38.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_-1_46", Vector3.new(2.1, 13.0, 1.7), CFrame.new(-27.9, 6.5, 46.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Wall_1_-32", Vector3.new(1.0, 13.0, 34.0), CFrame.new(29.5, 6.5, -15.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Wall_1_14", Vector3.new(1.0, 13.0, 8.0), CFrame.new(29.5, 6.5, 18.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Wall_1_32", Vector3.new(1.0, 13.0, 16.0), CFrame.new(29.5, 6.5, 40.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Lintel_1", Vector3.new(1.0, 4.0, 12.0), CFrame.new(29.5, 14.0, 8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_1_-29", Vector3.new(2.1, 13.0, 1.7), CFrame.new(27.9, 6.5, -29.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_1_-23", Vector3.new(2.1, 13.0, 1.7), CFrame.new(27.9, 6.5, -23.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_1_-16", Vector3.new(2.1, 13.0, 1.7), CFrame.new(27.9, 6.5, -16.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_1_-2", Vector3.new(2.1, 13.0, 1.7), CFrame.new(27.9, 6.5, -2.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_1_38", Vector3.new(2.1, 13.0, 1.7), CFrame.new(27.9, 6.5, 38.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Rib_1_46", Vector3.new(2.1, 13.0, 1.7), CFrame.new(27.9, 6.5, 46.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Lintel_passage", Vector3.new(1.0, 4.0, 10.0), CFrame.new(29.5, 11.0, 27.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Viewport", Vector3.new(60.0, 28.0, 1.0), CFrame.new(0.0, 14.0, -32.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Aft", Vector3.new(60.0, 28.0, 1.0), CFrame.new(0.0, 14.0, 48.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "WindowRail", Vector3.new(58.0, 3.0, 0.3), CFrame.new(0.0, 1.5, -29.05, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "ClassLocker", Vector3.new(3.3, 12.0, 6.0), CFrame.new(-26.0, 6.0, -8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Gunsmith", Vector3.new(3.3, 4.0, 6.0), CFrame.new(26.0, 2.0, -8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Console_-1", Vector3.new(3.3, 4.0, 6.0), CFrame.new(-26.0, 2.0, -23.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Console_1", Vector3.new(3.3, 4.0, 6.0), CFrame.new(26.0, 2.0, -23.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "MapTable", Vector3.new(4.7, 2.5, 4.7), CFrame.new(-23.0, 1.25, 18.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalFar_-1", Vector3.new(1.0, 16.0, 30.0), CFrame.new(-59.5, 8.0, 8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalFwd_-1", Vector3.new(29.0, 16.0, 1.0), CFrame.new(-44.5, 8.0, -6.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalFar_1", Vector3.new(1.0, 16.0, 30.0), CFrame.new(59.5, 8.0, 8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalFwd_1", Vector3.new(29.0, 16.0, 1.0), CFrame.new(44.5, 8.0, -6.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalAft_-1", Vector3.new(29.0, 16.0, 1.0), CFrame.new(-44.5, 8.0, 22.5, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalAft_1a", Vector3.new(9.0, 16.0, 0.6), CFrame.new(34.5, 8.0, 22.3, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalAft_1b", Vector3.new(10.0, 16.0, 0.6), CFrame.new(54.0, 8.0, 22.3, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "GalAft_1lintel", Vector3.new(10.0, 7.0, 0.6), CFrame.new(44.0, 12.5, 22.3, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bay_f-53", Vector3.new(6.0, 3.2, 3.8), CFrame.new(-53.0, 1.6, -4.1, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bay_a-53", Vector3.new(6.0, 3.2, 3.8), CFrame.new(-53.0, 1.6, 20.1, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bay_f-44", Vector3.new(6.0, 3.2, 3.8), CFrame.new(-44.0, 1.6, -4.1, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bay_a-44", Vector3.new(6.0, 3.2, 3.8), CFrame.new(-44.0, 1.6, 20.1, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bay_f-35", Vector3.new(6.0, 3.2, 3.8), CFrame.new(-35.0, 1.6, -4.1, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bay_a-35", Vector3.new(6.0, 3.2, 3.8), CFrame.new(-35.0, 1.6, 20.1, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Bench", Vector3.new(3.0, 3.2, 10.0), CFrame.new(-57.5, 1.6, 8.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Pad_MG02", Vector3.new(6.0, 0.6, 6.0), CFrame.new(35.0, 0.3, -1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Turret_MG02", Vector3.new(4.4, 6.0, 4.4), CFrame.new(35.0, 3.6, -1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Pad_MT03", Vector3.new(6.0, 0.6, 6.0), CFrame.new(53.0, 0.3, -1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Turret_MT03", Vector3.new(4.4, 6.0, 4.4), CFrame.new(53.0, 3.6, -1.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Pad_FF04", Vector3.new(6.0, 0.6, 6.0), CFrame.new(53.0, 0.3, 17.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Turret_FF04", Vector3.new(4.4, 6.0, 4.4), CFrame.new(53.0, 3.6, 17.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Pad_AA01", Vector3.new(6.0, 0.6, 6.0), CFrame.new(35.0, 0.3, 17.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "Turret_AA01", Vector3.new(4.4, 6.0, 4.4), CFrame.new(35.0, 3.6, 17.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "ServiceBench", Vector3.new(10.0, 3.2, 2.2), CFrame.new(44.0, 1.6, -4.9, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "PassAft", Vector3.new(35.0, 9.0, 0.6), CFrame.new(47.5, 4.5, 32.3, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "PassFwd", Vector3.new(6.0, 9.0, 0.6), CFrame.new(62.0, 4.5, 21.7, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "HallWall_0", Vector3.new(1.0, 14.0, 11.018), CFrame.new(105.0, 7.0, 27.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
	{ "HallWall_1", Vector3.new(1.0, 14.0, 11.018), CFrame.new(102.254, 7.0, 37.25, 0.86603, 0.0, -0.5, 0.0, 1.0, 0.0, 0.5, 0.0, 0.86603) },
	{ "HallWall_2", Vector3.new(1.0, 14.0, 11.018), CFrame.new(94.75, 7.0, 44.754, 0.5, 0.0, -0.86603, 0.0, 1.0, 0.0, 0.86603, 0.0, 0.5) },
	{ "HallWall_3", Vector3.new(1.0, 14.0, 11.018), CFrame.new(84.5, 7.0, 47.5, -0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, -0.0) },
	{ "HallWall_4", Vector3.new(1.0, 14.0, 11.018), CFrame.new(74.25, 7.0, 44.754, -0.5, 0.0, -0.86603, 0.0, 1.0, 0.0, 0.86603, 0.0, -0.5) },
	{ "HallWall_5", Vector3.new(1.0, 14.0, 11.018), CFrame.new(66.746, 7.0, 37.25, -0.86603, 0.0, -0.5, 0.0, 1.0, 0.0, 0.5, 0.0, -0.86603) },
	{ "HallWall_6-1", Vector3.new(1.0, 14.0, 0.359), CFrame.new(64.0, 7.0, 32.179, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "HallWall_61", Vector3.new(1.0, 14.0, 0.359), CFrame.new(64.0, 7.0, 21.821, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -0.0, 0.0, -1.0) },
	{ "HallWall_7", Vector3.new(1.0, 14.0, 11.018), CFrame.new(66.746, 7.0, 16.75, -0.86603, 0.0, 0.5, 0.0, 1.0, 0.0, -0.5, 0.0, -0.86603) },
	{ "HallWall_8", Vector3.new(1.0, 14.0, 11.018), CFrame.new(74.25, 7.0, 9.246, -0.5, 0.0, 0.86603, 0.0, 1.0, 0.0, -0.86603, 0.0, -0.5) },
	{ "HallWall_9", Vector3.new(1.0, 14.0, 11.018), CFrame.new(84.5, 7.0, 6.5, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0) },
	{ "HallWall_10", Vector3.new(1.0, 14.0, 11.018), CFrame.new(94.75, 7.0, 9.246, 0.5, 0.0, 0.86603, 0.0, 1.0, 0.0, -0.86603, 0.0, 0.5) },
	{ "HallWall_11", Vector3.new(1.0, 14.0, 11.018), CFrame.new(102.254, 7.0, 16.75, 0.86603, 0.0, 0.5, 0.0, 1.0, 0.0, -0.5, 0.0, 0.86603) },
	{ "Stand_YOU", Vector3.new(3.975, 8.0, 3.975), CFrame.new(69.685, 4.0, 18.444, -0.86596, 0.0, 0.50011, 0.0, 1.0, 0.0, -0.50011, 0.0, -0.86596) },
	{ "Stand_S1", Vector3.new(3.975, 8.0, 3.975), CFrame.new(69.685, 4.0, 35.556, -0.86596, 0.0, -0.50011, 0.0, 1.0, 0.0, 0.50011, 0.0, -0.86596) },
	{ "Stand_S2", Vector3.new(3.975, 8.0, 3.975), CFrame.new(84.5, 4.0, 44.112, -0.0, 0.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, -0.0) },
	{ "Stand_S3", Vector3.new(3.975, 8.0, 3.975), CFrame.new(84.5, 4.0, 9.888, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0) },
	{ "Stand_S4", Vector3.new(3.975, 8.0, 3.975), CFrame.new(99.315, 4.0, 35.556, 0.86596, 0.0, -0.50011, 0.0, 1.0, 0.0, 0.50011, 0.0, 0.86596) },
	{ "Stand_S5", Vector3.new(3.975, 8.0, 3.975), CFrame.new(99.315, 4.0, 18.444, 0.86596, 0.0, 0.50011, 0.0, 1.0, 0.0, -0.50011, 0.0, 0.86596) },
	{ "Stand_S6", Vector3.new(5.1, 8.0, 5.1), CFrame.new(98.822, 4.0, 27.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0) },
} :: { { any } }

-- the steel the posts of the landings' rails stand on: the model has them just past the edge. Forward end; the after one is the same, turned
D.LEDGES = {
	{ "Ledge_far", Vector3.new(14.5, 0.5, 0.74), CFrame.new(0, 2.95, -19.37) },
	{ "Ledge_left", Vector3.new(0.34, 0.5, 2.9), CFrame.new(-7.17, 2.95, -12.45) }, { "Ledge_right", Vector3.new(0.34, 0.5, 2.9), CFrame.new(7.17, 2.95, -12.45) },
} :: { { any } }

-- lights: room, CFrame (looks at its target), range, angle, brightness, color, shadow. Brightness is a first guess to tune by eye
D.LIGHTS = {
	{ "Sky_Viewport", "deck", CFrame.lookAt(Vector3.new(0.00, 14.00, -31.00), Vector3.new(0.00, 8.00, 0.001)), 60, 140, 1.20, Color3.fromRGB(179, 212, 255), false }, -- planet and sky through the viewport
	{ "Feed_Glow", "deck", CFrame.lookAt(Vector3.new(0.00, 15.00, 46.00), Vector3.new(0.00, 6.00, 20.001)), 52, 140, 0.80, Color3.fromRGB(179, 212, 255), false }, -- planet feed screen
	{ "Ceil_-23", "deck", CFrame.lookAt(Vector3.new(0.00, 26.20, -23.00), Vector3.new(0.00, 0.00, -22.999)), 50, 140, 1.74, Color3.fromRGB(255, 212, 164), false }, -- ceiling lamp trays
	{ "Ceil_-9", "deck", CFrame.lookAt(Vector3.new(0.00, 26.20, -9.00), Vector3.new(0.00, 0.00, -8.999)), 50, 140, 1.74, Color3.fromRGB(255, 212, 164), false }, -- ceiling lamp trays
	{ "Ceil_2", "deck", CFrame.lookAt(Vector3.new(0.00, 26.20, 2.00), Vector3.new(0.00, 0.00, 2.001)), 50, 140, 1.74, Color3.fromRGB(255, 212, 164), false }, -- ceiling lamp trays
	{ "Ceil_14", "deck", CFrame.lookAt(Vector3.new(0.00, 26.20, 14.00), Vector3.new(0.00, 0.00, 14.001)), 50, 140, 1.74, Color3.fromRGB(255, 212, 164), false }, -- ceiling lamp trays
	{ "Ceil_25", "deck", CFrame.lookAt(Vector3.new(0.00, 26.20, 25.00), Vector3.new(0.00, 0.00, 25.001)), 50, 140, 1.74, Color3.fromRGB(255, 212, 164), false }, -- ceiling lamp trays
	{ "Ceil_42", "deck", CFrame.lookAt(Vector3.new(0.00, 26.20, 42.00), Vector3.new(0.00, 0.00, 42.001)), 50, 140, 1.74, Color3.fromRGB(255, 212, 164), false }, -- ceiling lamp trays
	{ "PodKey_-1_-17", "deck", CFrame.lookAt(Vector3.new(-4.50, 18.00, -4.00), Vector3.new(-12.30, 7.00, -16.999)), 36, 68, 3.79, Color3.fromRGB(255, 208, 160), true }, -- lamps under the gantry
	{ "PodRim_-1_-17", "deck", CFrame.lookAt(Vector3.new(-21.00, 20.00, -24.00), Vector3.new(-12.30, 9.00, -16.999)), 30, 72, 2.88, Color3.fromRGB(206, 229, 255), false }, -- gantry rail floods
	{ "PodKey_-1_33", "deck", CFrame.lookAt(Vector3.new(-4.50, 18.00, 20.00), Vector3.new(-12.30, 7.00, 33.001)), 36, 68, 3.79, Color3.fromRGB(255, 208, 160), true }, -- lamps under the gantry
	{ "PodRim_-1_33", "deck", CFrame.lookAt(Vector3.new(-21.00, 20.00, 40.00), Vector3.new(-12.30, 9.00, 33.001)), 30, 72, 2.88, Color3.fromRGB(206, 229, 255), false }, -- gantry rail floods
	{ "PodKey_1_-17", "deck", CFrame.lookAt(Vector3.new(4.50, 18.00, -4.00), Vector3.new(12.30, 7.00, -16.999)), 36, 68, 3.79, Color3.fromRGB(255, 208, 160), true }, -- lamps under the gantry
	{ "PodRim_1_-17", "deck", CFrame.lookAt(Vector3.new(21.00, 20.00, -24.00), Vector3.new(12.30, 9.00, -16.999)), 30, 72, 2.88, Color3.fromRGB(206, 229, 255), false }, -- gantry rail floods
	{ "PodKey_1_33", "deck", CFrame.lookAt(Vector3.new(4.50, 18.00, 20.00), Vector3.new(12.30, 7.00, 33.001)), 36, 68, 3.79, Color3.fromRGB(255, 208, 160), true }, -- lamps under the gantry
	{ "PodRim_1_33", "deck", CFrame.lookAt(Vector3.new(21.00, 20.00, 40.00), Vector3.new(12.30, 9.00, 33.001)), 30, 72, 2.88, Color3.fromRGB(206, 229, 255), false }, -- gantry rail floods
	{ "Locker_Work", "deck", CFrame.lookAt(Vector3.new(-26.10, 7.30, -8.00), Vector3.new(-27.60, 2.00, -7.999)), 10, 140, 2.40, Color3.fromRGB(255, 203, 142), false }, -- canopy lamps
	{ "Locker_Sign", "deck", CFrame.lookAt(Vector3.new(-21.50, 14.00, -8.00), Vector3.new(-26.00, 9.50, -7.999)), 12, 65, 2.50, Color3.fromRGB(255, 227, 192), false }, -- sign lamp
	{ "Gunsmith_Work", "deck", CFrame.lookAt(Vector3.new(26.10, 7.30, -8.00), Vector3.new(27.60, 2.00, -7.999)), 10, 140, 2.40, Color3.fromRGB(255, 203, 142), false }, -- canopy lamps
	{ "Gunsmith_Sign", "deck", CFrame.lookAt(Vector3.new(21.50, 14.00, -8.00), Vector3.new(26.00, 9.50, -7.999)), 12, 65, 2.50, Color3.fromRGB(255, 227, 192), false }, -- sign lamp
	{ "Hall_Fill_0", "hall", CFrame.new(78, 9, 20), 26, 0, 0.50, Color3.fromRGB(255, 206, 150), false }, -- what the walls give back
	{ "Hall_Fill_1", "hall", CFrame.new(78, 9, 34), 26, 0, 0.50, Color3.fromRGB(255, 206, 150), false }, -- what the walls give back
	{ "Hall_Fill_2", "hall", CFrame.new(92, 9, 20), 26, 0, 0.50, Color3.fromRGB(255, 206, 150), false }, -- what the walls give back
	{ "Hall_Fill_3", "hall", CFrame.new(92, 9, 34), 26, 0, 0.50, Color3.fromRGB(255, 206, 150), false }, -- what the walls give back
	{ "Arm_Fill", "armory", CFrame.new(-44, 11, 8), 30, 0, 0.45, Color3.fromRGB(255, 206, 150), false }, -- what the walls give back
	{ "Shop_Fill", "workshop", CFrame.new(44, 11, 8), 30, 0, 0.45, Color3.fromRGB(255, 206, 150), false }, -- what the walls give back
	{ "Title_F", "deck", CFrame.lookAt(Vector3.new(0, 13, -2), Vector3.new(0, 17.5, -9)), 18, 100, 3.00, Color3.fromRGB(255, 226, 190), false }, -- the ship's name over the stairs
	{ "Title_A", "deck", CFrame.lookAt(Vector3.new(0, 13, 18), Vector3.new(0, 17.5, 25)), 18, 100, 3.00, Color3.fromRGB(255, 226, 190), false },
	{ "Map_Down", "deck", CFrame.lookAt(Vector3.new(-23.00, 13.00, 18.00), Vector3.new(-23.00, 2.00, 18.001)), 21, 46, 1.55, Color3.fromRGB(255, 203, 142), false }, -- map table lamp
	{ "Arm_Ceil_-54", "armory", CFrame.lookAt(Vector3.new(-54.00, 15.10, 8.00), Vector3.new(-54.00, 0.00, 8.001)), 29, 140, 1.80, Color3.fromRGB(255, 212, 164), false }, -- ceiling trays
	{ "Arm_Ceil_-42", "armory", CFrame.lookAt(Vector3.new(-42.00, 15.10, 8.00), Vector3.new(-42.00, 0.00, 8.001)), 29, 140, 1.80, Color3.fromRGB(255, 212, 164), false }, -- ceiling trays
	{ "Arm_Ceil_-35", "armory", CFrame.lookAt(Vector3.new(-35.00, 15.10, 8.00), Vector3.new(-35.00, 0.00, 8.001)), 29, 140, 1.80, Color3.fromRGB(255, 212, 164), false }, -- ceiling trays
	{ "Arm_Bay_-53.4_-6", "armory", CFrame.lookAt(Vector3.new(-53.40, 8.20, -2.70), Vector3.new(-53.40, 5.00, -4.099)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- two rack lamps and the vertical strips
	{ "Arm_Bay_-53.4_22", "armory", CFrame.lookAt(Vector3.new(-53.40, 8.20, 18.70), Vector3.new(-53.40, 5.00, 20.101)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- two rack lamps and the vertical strips
	{ "Arm_Bay_-44_-6", "armory", CFrame.lookAt(Vector3.new(-44.00, 8.20, -2.70), Vector3.new(-44.00, 5.00, -4.099)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- two rack lamps and the vertical strips
	{ "Arm_Bay_-44_22", "armory", CFrame.lookAt(Vector3.new(-44.00, 8.20, 18.70), Vector3.new(-44.00, 5.00, 20.101)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- two rack lamps and the vertical strips
	{ "Arm_Bay_-35.25_-6", "armory", CFrame.lookAt(Vector3.new(-35.25, 8.20, -2.70), Vector3.new(-35.25, 5.00, -4.099)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- two rack lamps and the vertical strips
	{ "Arm_Bay_-35.25_22", "armory", CFrame.lookAt(Vector3.new(-35.25, 8.20, 18.70), Vector3.new(-35.25, 5.00, 20.101)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- two rack lamps and the vertical strips
	{ "Arm_Bench", "armory", CFrame.lookAt(Vector3.new(-56.20, 8.10, 8.00), Vector3.new(-58.50, 4.00, 8.001)), 10, 140, 1.24, Color3.fromRGB(255, 203, 142), false }, -- shelf lamps
	{ "Arm_Task_-1", "armory", CFrame.lookAt(Vector3.new(-57.40, 5.10, 4.65), Vector3.new(-57.00, 3.20, 5.301)), 10, 124, 1.48, Color3.fromRGB(255, 203, 142), false }, -- two articulated lamps
	{ "Arm_Task_1", "armory", CFrame.lookAt(Vector3.new(-57.40, 5.10, 11.35), Vector3.new(-57.00, 3.20, 10.701)), 10, 124, 1.48, Color3.fromRGB(255, 203, 142), false }, -- two articulated lamps
	{ "Arm_Sign", "armory", CFrame.lookAt(Vector3.new(-52.50, 13.60, 8.00), Vector3.new(-58.40, 11.00, 8.001)), 12, 140, 1.48, Color3.fromRGB(255, 227, 192), false }, -- beam lamps on the sign
	{ "Shop_Pool_MG", "workshop", CFrame.lookAt(Vector3.new(38.00, 14.40, 2.50), Vector3.new(35.00, 2.00, -0.999)), 25, 65, 4.90, Color3.fromRGB(255, 227, 192), true }, -- task lamp over the pad
	{ "Shop_Pool_MT", "workshop", CFrame.lookAt(Vector3.new(50.00, 14.40, 2.50), Vector3.new(53.00, 2.00, -0.999)), 25, 65, 4.90, Color3.fromRGB(255, 227, 192), false }, -- task lamp over the pad
	{ "Shop_Pool_FF", "workshop", CFrame.lookAt(Vector3.new(50.00, 14.40, 13.50), Vector3.new(53.00, 2.00, 17.001)), 25, 65, 4.90, Color3.fromRGB(255, 227, 192), true }, -- task lamp over the pad
	{ "Shop_Pool_SAM", "workshop", CFrame.lookAt(Vector3.new(38.00, 14.40, 13.50), Vector3.new(35.00, 2.00, 17.001)), 25, 65, 4.90, Color3.fromRGB(255, 227, 192), false }, -- task lamp over the pad
	{ "Shop_Ceil_-3.2", "workshop", CFrame.lookAt(Vector3.new(44.50, 15.10, -3.20), Vector3.new(44.50, 0.00, -3.199)), 29, 140, 1.61, Color3.fromRGB(255, 212, 164), false }, -- ceiling trays
	{ "Shop_Ceil_10.0", "workshop", CFrame.lookAt(Vector3.new(44.50, 15.10, 10.00), Vector3.new(44.50, 0.00, 10.001)), 29, 140, 1.61, Color3.fromRGB(255, 212, 164), false }, -- ceiling trays
	{ "Shop_Ceil_18.5", "workshop", CFrame.lookAt(Vector3.new(44.50, 15.10, 18.50), Vector3.new(44.50, 0.00, 18.501)), 29, 140, 1.61, Color3.fromRGB(255, 212, 164), false }, -- ceiling trays
	{ "Shop_Bench", "workshop", CFrame.lookAt(Vector3.new(44.50, 8.00, -3.60), Vector3.new(44.50, 4.00, -5.799)), 10, 140, 1.50, Color3.fromRGB(255, 203, 142), false }, -- shelf lamps
	{ "Shop_Shelf", "workshop", CFrame.lookAt(Vector3.new(56.60, 7.20, 8.00), Vector3.new(58.50, 3.00, 8.001)), 10, 140, 1.02, Color3.fromRGB(255, 203, 142), false }, -- shelf lamps
	{ "Shop_Sign", "workshop", CFrame.lookAt(Vector3.new(44.50, 12.90, -1.20), Vector3.new(44.50, 10.00, -4.699)), 10, 140, 1.09, Color3.fromRGB(255, 227, 192), false }, -- sign lamp
	{ "Shop_Rear_34.2", "workshop", CFrame.lookAt(Vector3.new(34.20, 8.20, 18.60), Vector3.new(34.20, 3.50, 22.001)), 11, 140, 1.09, Color3.fromRGB(255, 203, 142), false }, -- lamps over the rear wall
	{ "Shop_Rear_54.4", "workshop", CFrame.lookAt(Vector3.new(54.40, 8.20, 18.60), Vector3.new(54.40, 3.50, 22.001)), 11, 140, 1.09, Color3.fromRGB(255, 203, 142), false }, -- lamps over the rear wall
	{ "Pass_36.6", "passage", CFrame.lookAt(Vector3.new(36.60, 8.40, 27.00), Vector3.new(36.60, 0.00, 27.001)), 16, 140, 1.54, Color3.fromRGB(255, 227, 192), false }, -- ceiling lamps
	{ "Pass_41.5", "passage", CFrame.lookAt(Vector3.new(41.50, 8.40, 27.00), Vector3.new(41.50, 0.00, 27.001)), 16, 140, 1.54, Color3.fromRGB(255, 227, 192), false }, -- ceiling lamps
	{ "Pass_46.5", "passage", CFrame.lookAt(Vector3.new(46.50, 8.40, 27.00), Vector3.new(46.50, 0.00, 27.001)), 16, 140, 1.54, Color3.fromRGB(255, 227, 192), false }, -- ceiling lamps
	{ "Pass_51.5", "passage", CFrame.lookAt(Vector3.new(51.50, 8.40, 27.00), Vector3.new(51.50, 0.00, 27.001)), 16, 140, 1.54, Color3.fromRGB(255, 227, 192), false }, -- ceiling lamps
	{ "Pass_56.5", "passage", CFrame.lookAt(Vector3.new(56.50, 8.40, 27.00), Vector3.new(56.50, 0.00, 27.001)), 16, 140, 1.54, Color3.fromRGB(255, 227, 192), false }, -- ceiling lamps
	{ "Pass_61.7", "passage", CFrame.lookAt(Vector3.new(61.70, 8.40, 27.00), Vector3.new(61.70, 0.00, 27.001)), 16, 140, 1.54, Color3.fromRGB(255, 227, 192), false }, -- ceiling lamps
	{ "Hall_Shaft_0", "hall", CFrame.lookAt(Vector3.new(79.30, 23.00, 23.60), Vector3.new(90.00, 0.00, 28.161)), 49, 25, 7.60, Color3.fromRGB(255, 216, 166), true }, -- oculus daylight lamps (not the low sun, which cannot reach in)
	{ "Hall_Shaft_1", "hall", CFrame.lookAt(Vector3.new(78.50, 23.00, 29.20), Vector3.new(90.60, 0.00, 27.321)), 50, 25, 7.60, Color3.fromRGB(255, 216, 166), false }, -- oculus daylight lamps (not the low sun, which cannot reach in)
	{ "Hall_Shaft_2", "hall", CFrame.lookAt(Vector3.new(82.50, 23.00, 20.40), Vector3.new(91.20, 0.00, 25.041)), 48, 25, 7.60, Color3.fromRGB(255, 216, 166), false }, -- oculus daylight lamps (not the low sun, which cannot reach in)
	{ "Hall_SkyFill", "hall", CFrame.lookAt(Vector3.new(84.50, 19.20, 27.00), Vector3.new(84.50, 0.00, 27.001)), 36, 140, 1.60, Color3.fromRGB(173, 203, 255), false }, -- open sky through the oculus
	{ "Apex_Key", "hall", CFrame.lookAt(Vector3.new(89.00, 17.60, 22.50), Vector3.new(102.10, 6.50, 27.001)), 34, 44, 4.29, Color3.fromRGB(255, 227, 192), true }, -- oculus ring lamp
	{ "Apex_RimL", "hall", CFrame.lookAt(Vector3.new(103.90, 12.10, 25.00), Vector3.new(102.10, 6.60, 27.001)), 12, 104, 2.01, Color3.fromRGB(255, 215, 149), false }, -- niche head lamps
	{ "Apex_RimR", "hall", CFrame.lookAt(Vector3.new(103.90, 12.10, 29.00), Vector3.new(102.10, 6.60, 27.001)), 12, 104, 2.01, Color3.fromRGB(255, 215, 149), false }, -- niche head lamps
	{ "Apex_Wall", "hall", CFrame.lookAt(Vector3.new(103.40, 2.20, 27.00), Vector3.new(105.10, 7.50, 27.001)), 11, 140, 1.14, Color3.fromRGB(255, 206, 139), false }, -- dais up-lights
	{ "Niche_YOU", "hall", CFrame.lookAt(Vector3.new(68.13, 10.00, 17.55), Vector3.new(69.61, 4.00, 18.399)), 12, 140, 2.09, Color3.fromRGB(255, 203, 142), false }, -- niche lamp
	{ "SuitKey_YOU", "hall", CFrame.lookAt(Vector3.new(77.05, 17.20, 22.70), Vector3.new(69.69, 4.20, 18.445)), 30, 29, 3.88, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Niche_S1", "hall", CFrame.lookAt(Vector3.new(68.13, 10.00, 36.45), Vector3.new(69.61, 4.00, 35.603)), 12, 140, 2.09, Color3.fromRGB(255, 203, 142), false }, -- niche lamp
	{ "SuitKey_S1", "hall", CFrame.lookAt(Vector3.new(77.05, 17.20, 31.30), Vector3.new(69.69, 4.20, 35.557)), 30, 29, 3.88, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Niche_S2", "hall", CFrame.lookAt(Vector3.new(84.50, 10.00, 45.90), Vector3.new(84.50, 4.00, 44.201)), 12, 140, 2.09, Color3.fromRGB(255, 203, 142), false }, -- niche lamp
	{ "SuitKey_S2", "hall", CFrame.lookAt(Vector3.new(84.50, 17.20, 35.60), Vector3.new(84.50, 4.20, 44.113)), 30, 29, 3.88, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Niche_S3", "hall", CFrame.lookAt(Vector3.new(84.50, 10.00, 8.10), Vector3.new(84.50, 4.00, 9.801)), 12, 140, 2.09, Color3.fromRGB(255, 203, 142), false }, -- niche lamp
	{ "SuitKey_S3", "hall", CFrame.lookAt(Vector3.new(84.50, 17.20, 18.40), Vector3.new(84.50, 4.20, 9.889)), 30, 29, 3.88, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Niche_S4", "hall", CFrame.lookAt(Vector3.new(100.87, 10.00, 36.45), Vector3.new(99.39, 4.00, 35.603)), 12, 140, 2.09, Color3.fromRGB(255, 203, 142), false }, -- niche lamp
	{ "SuitKey_S4", "hall", CFrame.lookAt(Vector3.new(91.95, 17.20, 31.30), Vector3.new(99.31, 4.20, 35.557)), 30, 29, 3.88, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Niche_S5", "hall", CFrame.lookAt(Vector3.new(100.87, 10.00, 17.55), Vector3.new(99.39, 4.00, 18.399)), 12, 140, 2.09, Color3.fromRGB(255, 203, 142), false }, -- niche lamp
	{ "SuitKey_S5", "hall", CFrame.lookAt(Vector3.new(91.95, 17.20, 22.70), Vector3.new(99.31, 4.20, 18.445)), 30, 29, 3.88, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Banner_0", "hall", CFrame.lookAt(Vector3.new(89.20, 18.00, 35.14), Vector3.new(93.70, 7.50, 42.936)), 26, 39, 4.92, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Banner_1", "hall", CFrame.lookAt(Vector3.new(79.80, 18.00, 35.14), Vector3.new(75.30, 7.50, 42.936)), 26, 39, 4.92, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Banner_2", "hall", CFrame.lookAt(Vector3.new(79.80, 18.00, 18.86), Vector3.new(75.30, 7.50, 11.066)), 26, 39, 4.92, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
	{ "Banner_3", "hall", CFrame.lookAt(Vector3.new(89.20, 18.00, 18.86), Vector3.new(93.70, 7.50, 11.066)), 26, 39, 4.92, Color3.fromRGB(255, 227, 192), false }, -- oculus ring lamp
} :: { { any } }

return D
