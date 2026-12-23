--!strict
-- Edit tool: turns an imported turret model into its kit in ReplicatedStorage.Assets, which TurretLook is built from.
-- Run once after an import, then save the place. Every mesh keeps its hinge as its pivot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = {}

-- meshes: middle and size of each, in studs around its own hinge (from the Blender export).
-- tell: two meshes whose places say whether the importer turned the model half around, as it does.
-- skins: colour, normal, roughness, metalness, and which meshes wear them (the last one takes the rest).
type Kit = { asset: number, tell: { string }, skins: { { maps: { number }, on: { [string]: boolean }? } }, meshes: { [string]: { number } } }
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
			p.Material, p.Color, p.CastShadow = Enum.Material.Neon, Color3.fromRGB(70, 225, 255), false
			p.DoubleSided = true -- the FF-04's plasma has small gaps
		elseif mesh == "Glass" then
			p.Material, p.Color, p.Transparency, p.CastShadow = Enum.Material.Glass, Color3.fromRGB(70, 215, 245), 0.45, false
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
