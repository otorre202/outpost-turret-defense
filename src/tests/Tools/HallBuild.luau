--!strict
-- Edit only. Puts Hall_Kit_v01.fbx and then Hall_Front_v02.fbx, each inserted anywhere, into ReplicatedStorage.Assets.HallKit for
-- Outpost/HonorHall. What a file has of a thing (Front, Pass) replaces all of that thing. Materials, and each
-- mesh's place from the middle of the hall's floor as `Seat`. The importer keeps that middle as the pivot and turns the lot half round.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RGB = Color3.fromRGB
local LOOK: { [string]: { any } } = { -- material, variant, color, reflectance, transparency
	Hull = { Enum.Material.Metal, "LW_Paint", RGB(52, 57, 66), 0 },
	Dark = { Enum.Material.Metal, "LW_Paint", RGB(27, 29, 34), 0 },
	Plate = { Enum.Material.Metal, "LW_Paint", RGB(40, 45, 55), 0 },
	Gold = { Enum.Material.Metal, "", RGB(196, 142, 66), 0.08 },
	Steel = { Enum.Material.Metal, "", RGB(150, 156, 166), 0.08 },
	Stone = { Enum.Material.SmoothPlastic, "", RGB(19, 21, 27), 0.16 },
	Slate = { Enum.Material.SmoothPlastic, "", RGB(36, 41, 51), 0.12 },
	Cloth = { Enum.Material.Fabric, "", RGB(16, 48, 88), 0 },
	Lamp = { Enum.Material.Neon, "", RGB(250, 186, 128), 0, 0.3 },
	Glow = { Enum.Material.Neon, "", RGB(255, 170, 70), 0 },
	Cyan = { Enum.Material.Neon, "", RGB(70, 225, 255), 0 },
}

-- Metal shows the hangar's cyan lamps, and gold under cyan is green: the front's is painted.
LOOK.Front_Gold = { Enum.Material.SmoothPlastic, "", RGB(124, 82, 38), 0.06 }

return function(import: Instance): number
	local assets = (ReplicatedStorage :: any).Assets
	local folder, n = assets:FindFirstChild("HallKit") or Instance.new("Folder"), 0
	local pieces: { MeshPart } = {}
	for _, d in import:GetDescendants() do
		local look = d:IsA("MeshPart") and (LOOK[d.Name] or LOOK[d.Name:match("_(%a+)$") or ""])
		if look then
			local p = d:Clone() :: MeshPart
			p:ClearAllChildren()
			p.Material, p.MaterialVariant, p.Color, p.Reflectance, p.Transparency = look[1], look[2], look[3], look[4], look[5] or 0
			local seat = CFrame.Angles(0, math.pi, 0) * CFrame.new(-d.PivotOffset.Position)
			p:SetAttribute("Seat", seat)
			p.PivotOffset, p.CFrame = CFrame.identity, seat
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, look[1] ~= Enum.Material.Neon
			table.insert(pieces, p)
			n += 1
		end
	end
	assert(n > 9, `only {n} pieces`)
	local function thing(p: Instance): string
		return p.Name:match("^%a+") or ""
	end
	local new = {}
	for _, p in pieces do
		new[thing(p)] = true
	end
	for _, p in folder:GetChildren() do
		if new[thing(p)] or new.Front and thing(p) == "Portal" then -- the front took the portal's place
			p:Destroy()
		end
	end
	for _, p in pieces do
		p.Parent = folder
	end
	folder.Name, folder.Parent = "HallKit", assets
	return n
end
