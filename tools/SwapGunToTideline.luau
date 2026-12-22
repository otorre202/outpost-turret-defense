--!strict
-- Run once in Studio Edit (done 2026-12-22). Puts the Tideline v16 body on the working weapon,
-- ReplicatedStorage.GunneryAssets.PlasmaMG. The old gun's six jointed parts stay, invisible, because the rig, the sounds
-- and the muzzle hang on them; its other meshes go. New parts are named <joint>_Tideline<look>, so GunRig.buildJoints
-- welds each to its joint and the drum follows AmmoBox in the reload.
-- Import: Assets/Plasma MG v16/Tideline_MG_v16_Gun.fbx (asset 110401825753634) as ServerStorage.TidelineGunImport.
local SS, tool = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage").GunneryAssets.PlasmaMG
local CENTRE = { -- in the gun's frame: on the bore above the grip, +X right, +Y up, muzzle -Z
	AmmoBox_TidelineAmber = Vector3.new(0, -0.2843, -0.5304), AmmoBox_TidelineDark = Vector3.new(0, -0.3378, -0.5304),
	AmmoBox_TidelineLight = Vector3.new(0, -0.3184, -0.5304), AmmoBox_TidelineSteel = Vector3.new(0, -0.2843, -0.5304),
	MainReceiver_TidelineAmber = Vector3.new(0, -0.0056, -0.9557), MainReceiver_TidelineDark = Vector3.new(0, -0.0846, -0.7199),
	MainReceiver_TidelineGlow = Vector3.new(0, -0.0057, -1.1373), MainReceiver_TidelineLight = Vector3.new(0, -0.1822, -0.771),
	MainReceiver_TidelineSteel = Vector3.new(0, -0.0526, -0.738),
}
local LOOK: { [string]: { any } } = {
	Light = { Enum.Material.SmoothPlastic, Color3.fromRGB(122, 128, 134) }, Steel = { Enum.Material.SmoothPlastic, Color3.fromRGB(64, 73, 84) },
	Dark = { Enum.Material.SmoothPlastic, Color3.fromRGB(30, 34, 41) }, Amber = { Enum.Material.SmoothPlastic, Color3.fromRGB(206, 142, 26) },
	Glow = { Enum.Material.Neon, Color3.fromRGB(69, 210, 245) },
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
	local look = LOOK[name:match("Tideline(%a+)$") :: string]
	p.Material, p.Color, p.Anchored, p.CanCollide = look[1], look[2], true, false
	p.CFrame = pivot * CFrame.new(centre) * CFrame.Angles(0, math.pi, 0) -- the importer turned the mesh round
	p.Parent = tool
	n += 1
end
-- the new barrel is shorter: the flash and light sit at its tip
(tool:FindFirstChild("Muzzle", true) :: Attachment).WorldPosition = pivot * Vector3.new(0, 0, -2.2)
import:Destroy()
return n
