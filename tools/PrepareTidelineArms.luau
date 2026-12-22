--!strict
-- Run in Studio Edit (first done 2026-12-22). Builds ReplicatedStorage.GunneryAssets.TidelineArms, the first-person
-- block arms GunView poses, from the import of Assets/Tideline Soldier v01/TidelineArms.fbx (asset 129101644907921)
-- placed in ServerStorage as BlockArmsImport.
local MAPS = { ColorMap = 93363581399693, NormalMap = 101850890404779, RoughnessMap = 107927401105882, MetalnessMap = 101882506662548 }
local CENTRE = { -- in the hand's frame: the wrist at the origin, axes as the camera's
	Arm_Left = Vector3.new(-0.2614, -0.161, 0.4977),
	Arm_Right = Vector3.new(0.3866, -0.1582, 0.4617),
	Glow_Left = Vector3.new(-0.0925, 0.1036, 0.1692),
	Glow_Right = Vector3.new(0.1285, 0.0574, 0.1586),
}
local assets = game:GetService("ReplicatedStorage"):FindFirstChild("GunneryAssets") :: Instance
local import = game:GetService("ServerStorage"):FindFirstChild("BlockArmsImport") :: Model
local arms = Instance.new("Model")
arms.Name = "TidelineArms"
for name, centre in CENTRE do
	local p = (import:FindFirstChild(name) :: MeshPart):Clone()
	p.CFrame = CFrame.new(centre) * CFrame.Angles(0, math.pi, 0) -- the importer turned the mesh round
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	if name:find("^Glow") then
		p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(69, 210, 245)
	else
		p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(96, 99, 108) -- seen until the maps load
		local look = Instance.new("SurfaceAppearance")
		look.Color = Color3.fromRGB(140, 143, 150) -- the ship's lights blow out the plain maps
		for map, id in MAPS do
			(look :: any)[map] = "rbxassetid://" .. id
		end
		look.Parent = p
	end
	p.Parent = arms
end
local old = assets:FindFirstChild("TidelineArms")
if old then
	old:Destroy()
end
arms.Parent = assets
import:Destroy()
return #arms:GetChildren()
