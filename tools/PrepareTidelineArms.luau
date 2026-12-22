--!strict
-- Run in Studio Edit (first done 2026-12-22). Builds ReplicatedStorage.GunneryAssets.TidelineArms, the first-person
-- gloves and sleeves GunView poses, from the import of Assets/Plasma MG v16/Arms/TidelineArms.fbx (asset
-- 109243349948555) placed in ServerStorage as TidelineArmsImport.
local MAPS = { ColorMap = 89008658505125, NormalMap = 104961631581550, RoughnessMap = 128314747702685, MetalnessMap = 79690809684267 }
local assets = game:GetService("ReplicatedStorage"):FindFirstChild("GunneryAssets") :: Instance
local import = game:GetService("ServerStorage"):FindFirstChild("TidelineArmsImport") :: Model
local m = import:Clone()
m.Name = "TidelineArms"
for _, d in m:GetDescendants() do
	if d:IsA("PackageLink") or d.Name == "InitialPoses" or d:IsA("AnimationController") then
		d:Destroy()
	elseif d:IsA("BasePart") then
		d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow, d.Massless = false, false, false, false, true
		d.Anchored = d.Name == "RootPart" or d.Name:find("^Glow") ~= nil
		if d.Name:find("^Glow") then
			d.Material, d.Color = Enum.Material.Neon, Color3.fromRGB(69, 210, 245)
			local j = d:FindFirstChildOfClass("Motor6D")
			if j then
				j:Destroy()
			end
		elseif d.Name:find("^Arm") then
			local look = Instance.new("SurfaceAppearance")
			for map, id in MAPS do
				(look :: any)[map] = "rbxassetid://" .. id
			end
			look.Parent = d
			d.Color = Color3.fromRGB(62, 66, 74) -- seen until the maps load
		else
			d.Transparency = 1
		end
	end
end
local old = assets:FindFirstChild("TidelineArms")
if old then
	old:Destroy()
end
m.Parent = assets
import:Destroy()
return #m:GetDescendants()
