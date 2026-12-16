--!strict
--[[
	PrepareGunImport — run once in the Studio command bar (Edit mode) after
	File > Import 3D of Assets/PlasmaMachineGun_Rig.fbx (Scale Unit = Stud).
	Not synced by Rojo (tools/ is outside the project tree); it edits place assets.

	1. Checks the import's scale/orientation (muzzle must be -Z, gauge side +X).
	2. Applies Roblox materials/colors per mesh name.
	3. Builds ReplicatedStorage.GunneryAssets.GunViewmodel (0.6x) as the rigged
	   first-person gun: MainReceiver root (PrimaryPart) + moving parts, Muzzle
	   attachment with the plasma flash/sparks/light, sounds, reload keyframes.
	   GunRig (ReplicatedStorage.GunRig) creates the Motor6D joints at equip.
	4. Rebuilds Workspace.Turret5.PlasmaGun (1.8x, static, anchored).
	5. Moves the previous viewmodel and the raw import to ServerStorage.GunneryAssets_Legacy.
]]
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CHS = game:GetService("ChangeHistoryService")

local VM_SCALE = 0.6
local WORLD_SCALE = 1.8
local WORLD_PIVOT = CFrame.new(0, 4.41, 1.01) -- on Turret5's swivel mount, muzzle down the -Z lane
local MUZZLE_Z = -3.355 -- muzzle tip, studs ahead of the MainReceiver pivot at 1:1

-- material of each group's main (un-suffixed) mesh, from the Blender bake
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
-- reload marker -> stand-in sound (reuses the gun's existing SFX at different pitches;
-- replace SoundId on these instances with real foley later)
local MARKER_SOUNDS: { [string]: { string | number } } = {
	ButtonSound = { "EmptySound", 1.8 }, CoverOpenSound = { "ReloadSound", 1.35 },
	CoverSlideSound = { "ReloadSound", 1.0 }, MagDropSound = { "ReloadSound", 0.7 },
	MagInSound = { "ReloadSound", 1.15 }, BeltSound = { "EmptySound", 1.25 },
	CoverSnapSound = { "EmptySound", 0.9 },
}

local rec = CHS:TryBeginRecording("Prepare PlasmaMachineGun rig import")

-- 1) find + validate the import
local imported: Model? = nil
for _, m in workspace:GetChildren() do
	if m:IsA("Model") and m:FindFirstChild("MainReceiver") and m.Name ~= "Turret5" then
		imported = m
	end
end
assert(imported, "No imported model with a MainReceiver found in Workspace")
local imp = imported :: Model
local root = imp:FindFirstChild("MainReceiver") :: MeshPart
local rel = root:GetPivot():PointToObjectSpace(root.Position)
local length = root.Size.Z
assert(length > 3 and length < 5, ("MainReceiver is %.3f studs long; re-import with Scale Unit = Stud"):format(length))
if rel.Z > 0 then
	-- importer turned it around: muzzle on +Z. Rotate the whole import 180 deg about Y.
	imp:PivotTo(root:GetPivot() * CFrame.Angles(0, math.pi, 0))
	warn("PrepareGunImport: import was facing +Z; rotated 180 degrees")
end

-- 2) materials
for _, p in imp:GetDescendants() do
	if p:IsA("MeshPart") then
		local group, suffix = string.match(p.Name, "^(%w+)_(%w+)$")
		local matName = suffix or MAIN_MATERIAL[p.Name]
		local look = matName and LOOKS[matName]
		if look then
			p.Material = look[1] :: Enum.Material
			p.Color = look[2] :: Color3
		end
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CollisionFidelity = Enum.CollisionFidelity.Box
	end
end
imp:PivotTo(CFrame.new()) -- MainReceiver pivot at the origin

-- 3) first-person viewmodel
local assets = RS:WaitForChild("GunneryAssets")
local oldVM = assets:FindFirstChild("GunViewmodel") :: Model?
local vm = imp:Clone()
vm.Name = "GunViewmodel"
local vroot = vm:FindFirstChild("MainReceiver") :: MeshPart
vm.PrimaryPart = vroot
for _, p in vm:GetDescendants() do
	if p:IsA("BasePart") then p.CastShadow = false end
end
local muzzle = Instance.new("Attachment")
muzzle.Name = "Muzzle"
muzzle.Parent = vroot
muzzle.WorldCFrame = vroot:GetPivot() * CFrame.new(0, 0, MUZZLE_Z)
if oldVM then
	local oldMuzzle = oldVM:FindFirstChild("Muzzle", true)
	if oldMuzzle then
		for _, fx in oldMuzzle:GetChildren() do fx:Clone().Parent = muzzle end
	end
	local glow = oldVM:FindFirstChild("MuzzleGlow", true)
	if glow and not muzzle:FindFirstChild("MuzzleGlow") then glow:Clone().Parent = muzzle end
	local oldBody = oldVM.PrimaryPart
	if oldBody then
		for _, s in oldBody:GetChildren() do
			if s:IsA("Sound") then s:Clone().Parent = vroot end
		end
	end
end
for name, spec in MARKER_SOUNDS do
	local base = vroot:FindFirstChild(spec[1] :: string)
	if base and base:IsA("Sound") and not vroot:FindFirstChild(name) then
		local s = base:Clone()
		s.Name = name
		s.PlaybackSpeed = spec[2] :: number
		s.Parent = vroot
	end
end
for _, n in { "ReloadKeyframes", "ReloadAnimation" } do
	local a = assets:FindFirstChild(n)
	if a then a.Parent = vm end
end
vm:ScaleTo(VM_SCALE)
vm:PivotTo(CFrame.new())

local legacy = SS:FindFirstChild("GunneryAssets_Legacy") or Instance.new("Folder")
legacy.Name = "GunneryAssets_Legacy"
legacy.Parent = SS
if oldVM then
	oldVM.Name = "GunViewmodel_" .. os.date("!%Y%m%d_%H%M")
	oldVM.Parent = legacy
end
vm.Parent = assets

-- 4) world turret gun (static)
local turret = workspace:FindFirstChild("Turret5") :: Model?
if turret then
	local oldWorld = turret:FindFirstChild("PlasmaGun")
	if oldWorld then oldWorld:Destroy() end
	local wg = imp:Clone()
	wg.Name = "PlasmaGun"
	local wroot = wg:FindFirstChild("MainReceiver") :: MeshPart
	local wm = Instance.new("Attachment")
	wm.Name = "Muzzle" -- OutpostSound starts spectators' bolts here
	wm.Parent = wroot
	wm.WorldCFrame = wroot:GetPivot() * CFrame.new(0, 0, MUZZLE_Z)
	wg:ScaleTo(WORLD_SCALE)
	wg:PivotTo(WORLD_PIVOT)
	wg.Parent = turret
end

-- 5) keep the raw import as source
imp.Name = "PlasmaMachineGun_RigImport"
imp.Parent = legacy

if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
print(("PrepareGunImport: viewmodel %d parts, length %.2f studs"):format(#vm:GetChildren(), vm:GetExtentsSize().Z))
