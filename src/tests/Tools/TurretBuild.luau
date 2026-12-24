--!strict
-- Edit tool: turns an imported turret, vehicle or wreck into its kit in ReplicatedStorage.Assets, which TurretLook is built from.
-- Run once after an import, then save the place. Every mesh keeps its hinge as its pivot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = {}

-- meshes: middle and size of each, in studs around its own hinge (from the Blender export).
-- tell: two meshes whose places say whether the importer turned the model half around, as it does.
-- skins: colour, normal, roughness, metalness, and which meshes wear them (the last one takes the rest).
-- plain: for a model without its own pictures: the game's materials, by the word in a mesh's name. glow: what its lights are; cyan if ours. dark: panes over a solid hull, not glass you see through.
type Kit = { asset: number, tell: { string }, skins: { { maps: { number }, on: { [string]: boolean }? } }, plain: { [string]: { any } }?, glow: Color3?, dark: boolean?, meshes: { [string]: { number } } }
local KITS: { [string]: Kit } = {
	TurretMG02 = {
		asset = 101248791293294, tell = { "Foot", "Shield" }, -- Turret_MG02_v01.fbx
		skins = {
			{ maps = { 92448993707414, 135107318666581, 94520188566771, 86877976701953 }, on = { Hull = true, Petal = true, Thigh = true, Shin = true, Foot = true } },
			{ maps = { 134806652964569, 96264472413039, 125762133290887, 112924937327569 } },
		},
		meshes = {
			Cradle = { 0.0000, 0.9350, 0.0900, 4.1662, 2.2700, 2.5061 },
			CradleGlow = { 0.0300, 1.7100, -0.4850, 0.3800, 0.3742, 0.0700 },
			Drum = { 0.0050, 0.1782, 0.0000, 0.9100, 1.3564, 1.0074 },
			DrumGlow = { 0.0000, -0.0000, 0.0000, 0.3600, 0.8381, 0.9100 },
			Foot = { 0.0000, -0.0850, 0.0000, 1.0000, 0.4300, 0.8200 },
			Gun = { 0.0000, 0.1154, -0.9419, 0.9346, 1.1653, 5.7065 },
			GunGlow = { -0.0000, 0.0000, -1.5012, 0.8732, 0.5310, 4.5426 },
			Hull = { 0.0000, 1.7300, 0.0000, 4.0190, 3.0200, 4.0190 },
			HullGlow = { -0.0000, 1.7010, 0.0000, 2.8058, 1.0258, 2.8058 },
			Petal = { 0.0000, 1.1022, 0.0781, 1.3200, 2.4445, 0.4363 },
			Shield = { -1.9968, 0.3510, -0.0000, 0.5164, 2.5884, 1.4800 },
			Shin = { 0.0000, 0.6600, -0.0372, 0.6000, 1.5200, 0.3856 },
			Thigh = { 0.0000, 0.6550, -0.0750, 0.8800, 1.5900, 0.5400 },
			Yoke = { 0.0000, 3.9168, 0.0000, 2.4400, 1.3663, 2.4400 },
		},
	},
	TurretMT03 = {
		asset = 124764145292212, tell = { "Base", "Tube" }, -- Turret_MT03_v01.fbx
		skins = { { maps = { 114104402546067, 96135729921966, 109838350132026, 107208690097792 } } },
		meshes = {
			Base = { 0.0000, 0.9950, 0.0000, 4.4400, 1.5900, 4.5423 },
			BaseGlow = { 0.0000, 0.5400, 0.0000, 3.0547, 0.0700, 3.0547 },
			Cell = { -0.0225, 0.0000, -0.0000, 0.8850, 1.2400, 1.2400 },
			CellGlow = { -0.0100, -0.0000, 0.0000, 0.2700, 1.0636, 1.1300 },
			Cradle = { 0.0000, 0.4750, 0.4000, 1.9200, 2.0700, 2.0400 },
			CradleGlow = { -0.0000, 0.7675, 0.1025, 1.2700, 1.2050, 1.1150 },
			Ramp = { 0.0000, 1.0960, -0.0576, 2.0000, 2.4321, 0.4352 },
			Tube = { 0.0000, 0.0000, -1.8978, 1.5800, 1.5800, 3.1956 },
			TubeGlow = { 0.0000, 0.0000, -2.0915, 1.6200, 1.6200, 2.4230 },
			Yoke = { 0.0000, 2.9790, 0.0000, 3.2000, 2.3620, 3.1767 },
		},
	},
	TurretFF04 = {
		asset = 114387065884220, tell = { "Drum", "Arm" }, -- Turret_FF04_v01.fbx
		skins = { { maps = { 108032813654954, 91472619321391, 132919765404737, 84911820880327 } } },
		meshes = {
			Arm = { -0.8376, 2.0513, -0.0004, 2.0352, 4.4626, 0.9153 },
			ArmGlow = { -0.6404, 2.7635, -0.0000, 0.8776, 3.0681, 0.1500 },
			Core = { 0.0000, 4.4281, 0.0000, 1.9700, 3.4562, 2.0387 },
			CoreGlow = { -0.0000, 4.4250, 0.0000, 1.2944, 2.3800, 1.9021 },
			Drum = { 0.0000, 2.3193, 0.0000, 4.0338, 1.5614, 4.0338 },
			DrumGlow = { -0.0000, 1.9900, 0.0000, 0.8500, 0.1200, 3.9200 },
			Glass = { 0.0000, 4.4000, 0.0000, 1.4000, 1.8000, 1.4000 },
		},
	},
	TurretAA01 = {
		asset = 133499567468696, tell = { "Yoke", "Tube" }, -- Turret_AA01_v01.fbx
		skins = { { maps = { 106102973021840, 109588039545767, 90848554776829, 75444988387077 } } },
		meshes = {
			Cradle = { 0.0000, 1.9950, 0.3846, 2.0700, 4.4700, 2.2091 },
			CradleGlow = { 0.0000, 1.6818, 0.0325, 2.0200, 1.7165, 0.9150 },
			Lobe = { -0.5200, -0.0000, -0.0000, 1.1600, 1.2393, 1.3200 },
			Missile = { 0.0000, -0.0000, 0.1546, 0.4837, 0.4837, 0.7292 },
			MissileGlow = { -0.0000, -0.0000, 0.5300, 0.2000, 0.1902, 0.1400 },
			Tube = { 0.0000, 0.0000, -0.9200, 0.7200, 0.7200, 2.0400 },
			TubeGlow = { 0.0000, 0.0000, -1.0200, 0.5240, 0.5160, 1.4400 },
			Yoke = { 0.0000, 3.8737, -0.0085, 3.1200, 1.2926, 3.1370 },
		},
	},
	HoverTank = {
		asset = 113656036238815, tell = { "Hull", "Engine" }, glow = Color3.fromRGB(255, 62, 38), -- Hover_Tank_v01.fbx, the enemy's
		skins = { { maps = { 126118053781706, 87901911961514, 117434769649240, 102071023524238 } } },
		meshes = {
			Engine = { -0.0000, 2.0901, 5.8656, 10.6000, 3.8798, 7.5670 },
			EngineGlow = { -0.0000, 2.3221, 7.4986, 10.5800, 3.2557, 4.0513 },
			Gun = { 0.0000, 0.0000, -3.7250, 1.0000, 0.9749, 7.4500 },
			GunGlow = { 0.0000, 0.0000, -2.8350, 1.0400, 1.0139, 2.4300 },
			Hull = { 0.0000, 1.9751, -2.8694, 10.5800, 3.6498, 13.2389 },
			HullGlow = { 0.0000, 2.2317, -6.5679, 10.4400, 2.3134, 4.8897 },
			Plate = { -0.1850, 1.9100, -0.0000, 1.7700, 3.8200, 3.4000 },
			PlateGlow = { -1.0200, 1.5850, -0.0000, 0.2000, 2.4300, 2.1768 },
			Pod = { 0.0700, 0.0000, -0.0350, 1.4600, 1.2800, 2.8300 },
			PodGlow = { 0.0000, 0.0000, -1.4600, 0.9600, 0.9214, 0.2200 },
			Repulsor = { 0.0000, -0.3800, 0.0000, 2.1000, 0.9600, 2.2400 },
			RepulsorGlow = { 0.0000, -0.8200, 0.0000, 1.3860, 0.0400, 1.4784 },
			Turret = { 0.0000, 2.7900, 0.1750, 7.4000, 5.8200, 9.4500 },
			TurretGlow = { 0.0000, 1.8460, -2.1958, 6.3090, 1.8481, 2.2915 },
		},
	},
	Dropship = {
		asset = 74407390776028, tell = { "Cockpit", "Aft" }, dark = true, glow = Color3.fromRGB(255, 62, 38), -- Dropship_v01.fbx, the enemy's
		skins = { { maps = { 84947624488634, 92130538712189, 117646906869990, 130995391903099 } } },
		meshes = {
			Aft = { -0.0000, 6.6713, 21.0580, 20.7000, 12.3374, 14.4839 },
			AftGlow = { -0.0000, 7.0382, 20.7460, 20.5200, 8.6595, 11.1080 },
			Bay = { 0.0000, 6.2950, 0.4500, 19.4000, 13.3500, 28.6000 },
			BayGlow = { 0.0000, 8.5600, -0.1954, 17.9200, 7.9200, 14.9011 },
			Cockpit = { 0.0000, 5.8822, -20.3500, 16.9861, 11.7490, 14.7000 },
			CockpitGlow = { 0.0000, 5.2500, -22.6800, 10.0000, 2.0000, 0.1200 },
			Glass = { 0.0000, 8.0549, -21.9159, 7.3471, 5.5237, 7.9651 },
			Gun = { 0.0000, 1.1177, -1.7250, 3.8000, 2.4354, 8.0500 },
			GunGlow = { 0.0000, 1.3500, -1.7100, 0.7000, 0.2200, 0.1000 },
			Lift = { 0.0000, -0.6750, 0.0000, 6.6000, 3.7500, 8.4210 },
			LiftGlow = { 0.0000, -2.0500, 0.0000, 4.4000, 0.1000, 4.3679 },
			Pod = { 0.1200, 0.1054, 0.0000, 5.0600, 6.9891, 4.8000 },
			PodGlow = { -0.6100, -2.2050, 0.0000, 3.6000, 1.8300, 2.6400 },
			Ramp = { -2.2500, -0.1000, -0.0000, 5.5000, 1.0000, 10.0000 },
		},
	},
	Guardian = {
		asset = 137728031224688, tell = { "Nose", "Tail" }, dark = true, -- Guardian_v01.fbx, our gunship
		skins = { { maps = { 90264532802788, 82792651227126, 124567423021927, 110567360209070 } } },
		meshes = {
			Barrels = { 0.0000, 0.0000, -2.9500, 1.2000, 1.1699, 5.9000 },
			Bomb = { -0.0000, -0.5500, -0.0400, 1.1809, 1.1809, 5.3200 },
			Core = { -0.0000, 4.5450, 0.3000, 11.1000, 9.5900, 14.0000 },
			CoreGlow = { 0.0000, 7.8834, 0.1300, 10.0170, 0.3358, 1.7600 },
			Engine = { -0.0000, 0.0000, 1.7500, 3.6800, 3.6800, 4.7000 },
			EngineGlow = { -0.0000, 0.0000, 2.7200, 2.8800, 3.0240, 0.6000 },
			Glass = { 0.0000, 6.3937, -11.1444, 5.7508, 4.1404, 8.7335 },
			Missile = { -0.0000, -0.3000, 0.0650, 0.9263, 0.9263, 5.3700 },
			Nose = { 0.0000, 4.1462, -12.1290, 6.4210, 8.9923, 11.5421 },
			NoseGlow = { 0.0000, 3.3076, -16.4270, 3.0502, 0.4973, 0.5487 },
			RocketPod = { 0.0000, -0.7000, 0.1250, 1.4300, 1.4300, 4.1500 },
			Tail = { -0.0000, 6.8950, 13.9500, 13.8784, 7.7701, 13.5000 },
			TailGlow = { -0.0000, 6.8674, 20.7050, 1.0540, 0.7130, 0.1100 },
			Turret = { 0.0000, 1.0250, -1.6000, 3.1000, 2.0500, 7.0000 },
			TurretGlow = { 0.0000, 1.2410, -1.0480, 0.5500, 0.1800, 0.1440 },
			WingL = { -3.5640, -0.7612, 0.0232, 8.0040, 2.9316, 7.1647 },
			WingLGlow = { -4.9264, -0.7101, -0.4557, 5.2009, 1.3026, 2.4114 },
			WingR = { 3.5640, -0.7612, 0.0232, 8.0040, 2.9316, 7.1647 },
			WingRGlow = { 4.9264, -0.7101, -0.4557, 5.2009, 1.3026, 2.4114 },
		},
	},
	GunAR01 = {
		asset = 89703125199048, tell = { "Mag", "Muzzle" }, -- Gun_AR01_v01.fbx
		skins = { { maps = { 81171927853758, 74077022263369, 108204461449866, 105848159740424 } } },
		meshes = {
			Body = { 0.0000, -0.1016, -0.3628, 0.3603, 1.0329, 2.6825 },
			BodyGlow = { 0.0000, 0.0966, -0.7116, 0.2669, 0.2818, 1.1677 },
			Bolt = { -0.1366, 0.0793, -0.6748, 0.0605, 0.0437, 0.1173 },
			Glass = { 0.0000, 0.3112, -0.2990, 0.1118, 0.1528, 0.0068 },
			Mag = { 0.0000, -0.4262, -0.5279, 0.1593, 0.6071, 0.3663 },
			MagGlow = { 0.0000, -0.4125, -0.5025, 0.1434, 0.2995, 0.1291 },
			Muzzle = { 0.0000, 0.0261, -1.7893, 0.2978, 0.2978, 0.2619 },
			MuzzleGlow = { 0.0000, 0.0261, -1.8159, 0.2030, 0.2030, 0.1951 },
		},
	},
	GunLMG03 = {
		asset = 92455084572406, tell = { "Drum", "Muzzle" }, -- Gun_LMG03_v02.fbx: the handle lies clear of the sights
		skins = { { maps = { 80302108606150, 133664968843981, 93176609421401, 120525280190966 } } },
		meshes = {
			Body = { 0.1144, -0.1377, -0.3712, 0.6359, 0.8955, 2.7380 },
			BodyGlow = { 0.0000, 0.1089, -0.6192, 0.3916, 0.3510, 1.6130 },
			Bolt = { -0.1560, 0.0581, -0.9490, 0.0624, 0.0481, 0.1188 },
			Drum = { 0.0000, -0.2581, -0.4980, 0.4173, 0.5788, 0.5788 },
			DrumGlow = { 0.0000, -0.2581, -0.4980, 0.3666, 0.3557, 0.3557 },
			Muzzle = { 0.0000, 0.0340, -2.0340, 0.2525, 0.4879, 0.7286 },
			MuzzleGlow = { 0.0000, 0.0974, -2.2057, 0.1831, 0.3612, 0.3980 },
		},
	},
	GunP02 = {
		asset = 133515136853296, tell = { "Mag", "Muzzle" }, -- Gun_P02_v01.fbx
		skins = { { maps = { 118588837128950, 72280052847463, 135760546623364, 76058206901960 } } },
		meshes = {
			Body = { 0.0000, -0.1606, -0.3362, 0.3486, 0.8516, 1.2804 },
			BodyGlow = { 0.0000, 0.0846, -0.5917, 0.3519, 0.3495, 0.4287 },
			Mag = { 0.0000, -0.4083, 0.1545, 0.2296, 0.5008, 0.3453 },
			MagGlow = { 0.0000, -0.3324, 0.1131, 0.1143, 0.2672, 0.1703 },
			Muzzle = { 0.0000, -0.0167, -0.9617, 0.3002, 0.3002, 0.1586 },
			MuzzleGlow = { 0.0000, -0.0167, -1.0190, 0.2630, 0.2630, 0.1087 },
			Slide = { 0.0000, 0.2006, -0.3333, 0.1460, 0.1292, 0.8164 },
			SlideGlow = { 0.0000, 0.2417, 0.0382, 0.0709, 0.0235, 0.0088 },
		},
	},
	GunRL04 = {
		asset = 119655744345110, tell = { "Body", "Muzzle" }, -- Gun_RL04_v01.fbx
		skins = { { maps = { 130722653315268, 131341123755696, 93417214680502, 81852842258894 } } },
		meshes = {
			Body = { 0.0000, -0.0155, -0.0913, 0.8648, 1.1157, 2.8597 },
			BodyGlow = { -0.3565, 0.1425, -1.1566, 0.0966, 0.0959, 0.5550 },
			Cell = { -0.2024, 0.1331, -0.8391, 0.1527, 0.1527, 0.3669 },
			CellGlow = { -0.2024, 0.1331, -0.8344, 0.1148, 0.1178, 0.2446 },
			Muzzle = { 0.0000, 0.1049, -1.6622, 0.8988, 0.8988, 0.3763 },
			MuzzleGlow = { 0.0000, 0.1049, -1.7774, 0.5566, 0.5566, 0.0609 },
		},
	},
	CarrierWreck = {
		asset = 86885575435078, tell = { "Bow_Armor", "Stern_Burnt" }, skins = {}, -- Carrier_Wreck_v01.fbx
		plain = {
			Armor = { "LW_Plating", Color3.fromRGB(140, 128, 114) },
			Burnt = { "LW_Plating", Color3.fromRGB(52, 44, 40) },
			Trim = { "LW_Plating", Color3.fromRGB(80, 73, 68) },
			Dark = { "LW_Steel", Color3.fromRGB(34, 31, 31) },
			Rib = { "LW_Steel", Color3.fromRGB(66, 52, 44) },
			Yellow = { "LW_Paint", Color3.fromRGB(126, 80, 30) },
		},
		meshes = {
			Bell_Burnt = { -0.6208, 0.0000, 9.8175, 25.0102, 26.2519, 19.6350 },
			Bell_Dark = { 0.0000, 0.0000, 9.8175, 26.2519, 26.2519, 19.6350 },
			Bell_Trim = { 0.0000, -0.0000, 3.4154, 32.7430, 27.8053, 31.8209 },
			Bow_Armor = { 0.0437, -2.1084, -108.9130, 112.1855, 74.6529, 192.6033 },
			Bow_Burnt = { -0.4164, -1.7499, -89.2411, 112.3655, 79.5828, 179.6097 },
			Bow_Dark = { 0.0000, -8.7468, -89.2488, 105.3670, 69.4341, 178.5024 },
			Bow_Rib = { -0.0000, -2.7747, -83.4488, 112.2213, 77.5438, 170.7531 },
			Bow_Trim = { -0.6439, -5.8058, -109.2685, 108.7767, 71.4625, 187.6735 },
			Bow_Yellow = { 1.6840, 19.1979, -146.5253, 58.9824, 14.0281, 2.4574 },
			Slab_Armor = { 0.2411, -0.7781, -0.3453, 28.1086, 3.2801, 16.9772 },
			Slab_Burnt = { -0.0697, -1.1221, 0.2224, 34.0762, 5.1175, 23.0681 },
			Slab_Rib = { 1.3387, -2.3780, 0.0000, 24.0975, 3.7563, 16.7790 },
			Stern_Armor_1 = { -26.8167, 11.7830, 90.6539, 136.2907, 102.2122, 201.7315 },
			Stern_Armor_2 = { 26.8167, 11.4647, 90.7272, 136.2907, 102.8489, 201.5850 },
			Stern_Burnt = { -2.9144, 6.1529, 69.3625, 184.0947, 95.9081, 186.1449 },
			Stern_Dark = { -0.0829, 8.2753, 91.0350, 175.8099, 100.4455, 227.7660 },
			Stern_Rib = { -1.0926, 9.9233, 62.2073, 178.6393, 102.9398, 173.9661 },
			Stern_Trim_1 = { -33.5007, 17.1008, 90.6780, 120.0665, 115.5977, 194.2080 },
			Stern_Trim_2 = { 29.8145, 17.2431, 92.6665, 127.4390, 115.8822, 190.2309 },
			Stern_Yellow = { 0.0000, 0.0392, 102.1384, 181.6084, 71.7308, 2.2149 },
		},
	},
}
local PAINT = Color3.fromRGB(188, 191, 194) -- the bay's lamps wash the grey out

-- name: from KITS. imported: its model, inserted from its asset.
function Build.build(name: string, imported: Instance): { string }
	local kit = KITS[name]
	local found: { [string]: BasePart }, notes = {}, {}
	for _, d in imported:GetDescendants() do
		local mesh = d.Name:gsub("%.%d+$", "")
		if d:IsA("BasePart") and kit.meshes[mesh] then
			found[mesh] = d
		end
	end
	local a, b = found[kit.tell[1]], found[kit.tell[2]]
	local ma, mb = kit.meshes[kit.tell[1]], kit.meshes[kit.tell[2]]
	local turn = CFrame.identity
	if a and b and a.CFrame:PointToObjectSpace(b.Position):Dot(Vector3.new(mb[1] - ma[1], 0, mb[3] - ma[3])) < 0 then
		turn = CFrame.Angles(0, math.pi, 0)
	end
	-- one skin per texture set, copied after Roblox has packed its maps: a new pack for every piece runs into the upload limit
	local function skin(maps: { number }): SurfaceAppearance
		local look = Instance.new("SurfaceAppearance")
		for i, map in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
			(look :: any)[map] = `rbxassetid://{maps[i]}`
		end
		look.Color = PAINT
		look.Parent = ReplicatedStorage.Assets
		task.wait(5)
		look.Parent = nil
		return look
	end
	local skins = {}
	for i, it in kit.skins do
		skins[i] = skin(it.maps)
	end
	local folder = Instance.new("Folder")
	for mesh, m in kit.meshes do
		local src = found[mesh]
		if not src then
			table.insert(notes, `missing {mesh}`)
			continue
		end
		local want = Vector3.new(m[4], m[5], m[6])
		local scale = want.Magnitude / src.Size.Magnitude
		if (src.Size * scale - want).Magnitude > 0.02 then
			table.insert(notes, `{mesh} is {src.Size * scale}, expected {want}`)
		end
		local p = src:Clone()
		p:ClearAllChildren()
		p.Name, p.Size, p.CFrame = mesh, want, CFrame.new(m[1], m[2], m[3]) * turn
		p.PivotOffset = p.CFrame:Inverse()
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		if mesh:find("Glow") then
			p.Material, p.Color, p.CastShadow = Enum.Material.Neon, kit.glow or Color3.fromRGB(70, 225, 255), false
			p.DoubleSided = true -- the FF-04's plasma has small gaps
		elseif mesh == "Glass" then
			p.Material, p.Color, p.Transparency, p.CastShadow = Enum.Material.Glass, Color3.fromRGB(70, 215, 245), 0.45, false
			if kit.dark then
				p.Color, p.Transparency = Color3.fromRGB(16, 10, 12), 0.05
			end
			if name:find("^Gun") then -- you look through a gun's
				p.Color, p.Transparency = Color3.fromRGB(190, 240, 250), 0.86
			elseif kit.glow then -- theirs is black
				p.Color, p.Transparency = Color3.fromRGB(16, 10, 12), 0.05
			end
		elseif kit.plain then
			local look = kit.plain[mesh:match("_(%a+)")]
			p.Material, p.MaterialVariant, p.Color = Enum.Material.Metal, look[1], look[2]
			p.DoubleSided = true -- torn plate has no back
		else
			for i, it in kit.skins do
				if not it.on or it.on[mesh] then
					skins[i]:Clone().Parent = p
					break
				end
			end
			p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(120, 122, 126)
		end
		p.Parent = folder
	end
	local old = ReplicatedStorage.Assets:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	folder.Name, folder.Parent = name, ReplicatedStorage.Assets
	return notes
end

return Build
