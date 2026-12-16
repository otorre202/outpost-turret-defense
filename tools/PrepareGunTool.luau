--!strict
--[[
	PrepareGunTool — run once in Studio (Edit mode) after File > Import 3D of
	Assets/PlasmaMachineGun_Rig_v12.fbx (Scale Unit = Stud). Not synced by Rojo.

	Builds ReplicatedStorage.GunneryAssets.PlasmaMG: a Tool (RequiresHandle =
	false) holding the gun's MeshParts for the R15 FPS setup. The server
	(OutpostGunnery) clones it to each player, builds the gun's internal Motor6Ds
	(GunRig.buildJoints) and attaches it to UpperTorso with the GunGrip Motor6D.

	Fixes applied to the raw import:
	  * Roblox's importer turns the FBX 180 degrees about Y (muzzle lands on +Z);
	    the model is rotated so the muzzle points -Z (LookVector) and the belt is
	    on -X, the player-visible side.
	  * The importer keeps each Blender origin as the part's pivot POSITION but
	    turns its axes 90 degrees; every PivotOffset is re-aligned to the gun's
	    axes (+X gauge side, +Y up, +Z toward the stock) so Motor6D joints and
	    animation poses move along the gun's real axes.
]]
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CHS = game:GetService("ChangeHistoryService")

local GUN_SCALE = 0.75 -- 3.97 -> ~2.98 studs: sized for a 4.86-stud R15 body and its arm reach
local MUZZLE_Z = -3.355 -- muzzle tip, studs ahead of the MainReceiver pivot at 1:1
-- hand targets in the gun frame at 1:1 (studs from the MainReceiver pivot, which sits
-- on the bore line directly above the pistol grip)
local RIGHT_GRIP = CFrame.new(0.40, -0.40, 0.08) * CFrame.Angles(math.rad(-18), 0, 0) -- right of the pistol grip, fingers down its 18deg rake
local LEFT_GRIP = CFrame.new(-0.15, -0.62, -0.50) * CFrame.Angles(0, 0, math.rad(-70)) -- support hand under the front of the ammo box (keeps the left arm low in first person)
local MAIN_MATERIAL: { [string]: string } = {
	MainReceiver = "Dark", FeedCover = "Dark", AmmoBox = "Metal",
	AmmoBelt = "Dark", ChargingHandle = "Rubber", CoverButton = "Glow",
}
local LOOKS: { [string]: { Enum.Material | Color3 } } = {
	Metal  = { Enum.Material.Metal, Color3.fromRGB(72, 74, 78) },
	Dark   = { Enum.Material.Metal, Color3.fromRGB(30, 31, 34) },
	Rubber = { Enum.Material.SmoothPlastic, Color3.fromRGB(22, 22, 24) },
	Hazard = { Enum.Material.SmoothPlastic, Color3.fromRGB(196, 150, 40) },
	Brass  = { Enum.Material.Metal, Color3.fromRGB(180, 140, 70) },
	Copper = { Enum.Material.Metal, Color3.fromRGB(165, 95, 60) },
	Glow   = { Enum.Material.Neon, Color3.fromRGB(70, 210, 255) },
	Screen = { Enum.Material.Neon, Color3.fromRGB(40, 170, 200) },
	Gauge  = { Enum.Material.SmoothPlastic, Color3.fromRGB(220, 220, 212) },
}
local MARKER_SOUNDS: { [string]: { string | number } } = {
	ButtonSound = { "EmptySound", 1.8 }, CoverOpenSound = { "ReloadSound", 1.35 },
	CoverSlideSound = { "ReloadSound", 1.0 }, MagDropSound = { "ReloadSound", 0.7 },
	MagInSound = { "ReloadSound", 1.15 }, BeltSound = { "EmptySound", 1.25 },
	CoverSnapSound = { "EmptySound", 0.9 },
}

local rec = CHS:TryBeginRecording("Build PlasmaMG tool")

-- 1) locate the import
local imported: Model? = nil
for _, m in workspace:GetChildren() do
	if m:IsA("Model") and m:FindFirstChild("MainReceiver") and m.Name ~= "Turret5" then imported = m end
end
assert(imported, "No imported model with a MainReceiver in Workspace")
local imp = imported :: Model
local root = imp:FindFirstChild("MainReceiver") :: MeshPart
assert(root.Size.Z > 3 and root.Size.Z < 5, "MainReceiver isn't ~3.97 studs long; re-import with Scale Unit = Stud")

-- 2) root pivot to the origin; turn the muzzle to -Z if the importer flipped it
local rp = root:GetPivot().Position
if (root.Position - rp).Z > 0 then
	imp:PivotTo(CFrame.Angles(0, math.pi, 0) * (imp:GetPivot() - rp))
else
	imp:PivotTo(imp:GetPivot() - rp)
end
-- 3) re-align every pivot's axes to the gun frame (keep hinge positions)
for _, p in imp:GetDescendants() do
	if p:IsA("BasePart") then
		p.PivotOffset = p.CFrame:ToObjectSpace(CFrame.new(p:GetPivot().Position))
	end
end
imp.WorldPivot = CFrame.new()
local belt = imp:FindFirstChild("AmmoBelt") :: BasePart
assert(belt.Position.X < 0, "belt should be on -X (player side) after the fix")

-- 4) materials + physics flags
for _, p in imp:GetDescendants() do
	if p:IsA("MeshPart") then
		local _, suffix = string.match(p.Name, "^(%w+)_(%w+)$")
		local look = LOOKS[suffix or MAIN_MATERIAL[p.Name] or ""]
		if look then
			p.Material = look[1] :: Enum.Material
			p.Color = look[2] :: Color3
		end
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CollisionFidelity = Enum.CollisionFidelity.Box
	end
end

-- 5) scale, then muzzle + hand targets on MainReceiver (set in the gun frame)
local work = imp:Clone()
work:ScaleTo(GUN_SCALE)
work:PivotTo(CFrame.new())
local wroot = work:FindFirstChild("MainReceiver") :: MeshPart
local function attach(name: string, gunCF: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = wroot
	local s = GUN_SCALE
	a.WorldCFrame = wroot:GetPivot() * (gunCF - gunCF.Position + gunCF.Position * s)
	return a
end
local muzzle = attach("Muzzle", CFrame.new(0, 0, MUZZLE_Z))
attach("RightGripAtt", RIGHT_GRIP)
attach("LeftGripAtt", LEFT_GRIP)

-- muzzle FX + sounds: from the previous PlasmaMG tool (re-imports), else the
-- turret-era viewmodel (first run)
local assets = RS:WaitForChild("GunneryAssets")
local oldVM = assets:FindFirstChild("GunViewmodel") :: Model?
local prevTool = assets:FindFirstChild("PlasmaMG")
local fxSource: Instance? = prevTool or oldVM
if fxSource then
	local om = fxSource:FindFirstChild("Muzzle", true)
	if om then for _, fx in om:GetChildren() do fx:Clone().Parent = muzzle end end
	local glow = fxSource:FindFirstChild("MuzzleGlow", true)
	if glow and not muzzle:FindFirstChild("MuzzleGlow") then glow:Clone().Parent = muzzle end
	local body = if prevTool then prevTool:FindFirstChild("MainReceiver") else (oldVM :: Model).PrimaryPart
	if body then
		for _, s in body:GetChildren() do
			if s:IsA("Sound") and not wroot:FindFirstChild(s.Name) then s:Clone().Parent = wroot end
		end
	end
end
for name, spec in MARKER_SOUNDS do
	local base = wroot:FindFirstChild(spec[1] :: string)
	if base and base:IsA("Sound") and not wroot:FindFirstChild(name) then
		local s = base:Clone(); s.Name = name; s.PlaybackSpeed = spec[2] :: number; s.Parent = wroot
	end
end

-- 6) the Tool
local old = assets:FindFirstChild("PlasmaMG")
if old then old:Destroy() end
local tool = Instance.new("Tool")
tool.Name = "PlasmaMG"
tool.RequiresHandle = false
tool.CanBeDropped = false
tool.ToolTip = "Plasma Machine Gun"
tool:SetAttribute("GunScale", GUN_SCALE)
for _, p in work:GetChildren() do p.Parent = tool end
work:Destroy()
tool.Parent = assets

-- 7) archive
local legacy = SS:FindFirstChild("GunneryAssets_Legacy") or Instance.new("Folder")
legacy.Name = "GunneryAssets_Legacy"; legacy.Parent = SS
if oldVM then oldVM.Name = "GunViewmodel_TurretEra"; oldVM.Parent = legacy end
local prevImport = legacy:FindFirstChild("PlasmaMachineGun_RigImport")
if prevImport then prevImport.Name = "PlasmaMachineGun_RigImport_prev" end
imp.Name = "PlasmaMachineGun_RigImport"; imp.Parent = legacy

if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
print(("PrepareGunTool: PlasmaMG tool with %d parts; belt X=%.2f (player side)"):format(#tool:GetChildren(), belt.Position.X))
