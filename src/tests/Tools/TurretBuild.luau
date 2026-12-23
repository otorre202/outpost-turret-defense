--!strict
-- Edit tool: turns the imported MG-02 model into ReplicatedStorage.Assets.TurretMG02, the kit TurretLook is built from.
-- Run once after an import, then save the place. Every mesh keeps its hinge as its pivot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = {}

-- middle and size of each mesh, in studs around its own hinge (from the Blender export)
local MESHES: { [string]: { number } } = {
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
}
local CHASSIS = { Hull = true, Petal = true, Thigh = true, Shin = true, Foot = true }

-- Turret_MG02_v01.fbx is asset 101248791293294; colour, normal, roughness, metalness:
local CHASSIS_MAPS = { 92448993707414, 135107318666581, 94520188566771, 86877976701953 }
local HEAD_MAPS = { 134806652964569, 96264472413039, 125762133290887, 112924937327569 }
local PAINT = Color3.fromRGB(188, 191, 194) -- the bay's lamps wash the grey out

function Build.build(imported: Instance): { string }
	local found: { [string]: BasePart }, notes = {}, {}
	for _, d in imported:GetDescendants() do
		local name = d.Name:gsub("%.%d+$", "")
		if d:IsA("BasePart") and MESHES[name] then
			found[name] = d
		end
	end
	-- the importer turns models half around; the shield hangs on one side, so it tells
	local turn = CFrame.identity
	if found.Foot and found.Shield and found.Foot.CFrame:PointToObjectSpace(found.Shield.Position).X * MESHES.Shield[1] < 0 then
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
	local chassis, head = skin(CHASSIS_MAPS), skin(HEAD_MAPS)
	local folder = Instance.new("Folder")
	for name, m in MESHES do
		local src = found[name]
		if not src then
			table.insert(notes, `missing {name}`)
			continue
		end
		local want = Vector3.new(m[4], m[5], m[6])
		local scale = want.Magnitude / src.Size.Magnitude
		if (src.Size * scale - want).Magnitude > 0.02 then
			table.insert(notes, `{name} is {src.Size * scale}, expected {want}`)
		end
		local p = src:Clone()
		p:ClearAllChildren()
		p.Name, p.Size, p.CFrame = name, want, CFrame.new(m[1], m[2], m[3]) * turn
		p.PivotOffset = p.CFrame:Inverse()
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		if name:find("Glow") then
			p.Material, p.Color, p.CastShadow = Enum.Material.Neon, Color3.fromRGB(70, 225, 255), false
		else
			(if CHASSIS[name] then chassis else head):Clone().Parent = p
			p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(120, 122, 126)
		end
		p.Parent = folder
	end
	local old = ReplicatedStorage.Assets:FindFirstChild("TurretMG02")
	if old then
		old:Destroy()
	end
	folder.Name, folder.Parent = "TurretMG02", ReplicatedStorage.Assets
	return notes
end

return Build
