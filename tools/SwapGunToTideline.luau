--!strict
-- Run once in Studio Edit (done 2026-12-22). Puts the Tideline v16 body on the working weapon,
-- ReplicatedStorage.GunneryAssets.PlasmaMG. The old gun's six jointed parts stay, invisible, because the rig, the sounds
-- and the muzzle hang on them; its other meshes go. New parts are named <joint>_Tideline<look>, so GunRig.buildJoints
-- welds each to its joint and the drum follows AmmoBox in the reload.
-- Import: Assets/Tideline Soldier v01/TidelineMG.fbx (asset 130570035848140) as ServerStorage.TidelineGunImport.
local SS, tool = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage").GunneryAssets.PlasmaMG
local CENTRE = { -- in the gun's frame: on the bore above the grip, +X right, +Y up, muzzle -Z
	MainReceiver_TidelineBody = Vector3.new(0, -0.094, -0.7206), MainReceiver_TidelineGlow = Vector3.new(0, -0.0057, -1.1373),
	AmmoBox_TidelineDrum = Vector3.new(0, -0.3264, -0.5305),
}
local MAPS: { [string]: { [string]: number } } = {
	MainReceiver_TidelineBody = { ColorMap = 111669153008914, NormalMap = 70643983842659, RoughnessMap = 84586054142592, MetalnessMap = 122464678758389 },
	AmmoBox_TidelineDrum = { ColorMap = 132476394468649, NormalMap = 121799248277382, RoughnessMap = 97800412421227, MetalnessMap = 98646337965185 },
}
if not SS:FindFirstChild("PlasmaMG_belt_backup") then
	local backup = tool:Clone()
	backup.Name, backup.Parent = "PlasmaMG_belt_backup", SS
end
local import = SS:FindFirstChild("TidelineGunImport") :: Model
local pivot = tool.MainReceiver:GetPivot()
for _, d in tool:GetChildren() do
	if d:IsA("BasePart") then
		if d.Name:find("_") then
			d:Destroy()
		else
			d.Transparency = 1
			for _, s in d:GetChildren() do
				if s:IsA("SurfaceAppearance") then
					s:Destroy()
				end
			end
		end
	end
end
local n = 0
for name, centre in CENTRE do
	local p = (import:FindFirstChild(name, true) :: MeshPart):Clone()
	p.Anchored, p.CanCollide = true, false
	if MAPS[name] then
		p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(64, 73, 84) -- seen until the maps load
		local look = Instance.new("SurfaceAppearance")
		look.Color = Color3.fromRGB(175, 181, 190) -- paler blows out on low graphics, darker goes black on high
		for map, id in MAPS[name] do
			(look :: any)[map] = "rbxassetid://" .. id
		end
		look.Parent = p
	else
		p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(69, 210, 245)
	end
	p.CFrame = pivot * CFrame.new(centre) * CFrame.Angles(0, math.pi, 0) -- the importer turned the mesh round
	p.Parent = tool
	n += 1
end
-- the new barrel is shorter: the flash and light sit at its tip
(tool:FindFirstChild("Muzzle", true) :: Attachment).WorldPosition = pivot * Vector3.new(0, 0, -2.2)
import:Destroy()
return n
