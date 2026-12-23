--!strict
-- Run in Studio Edit (first done 2026-12-22). Builds StarterPlayer.StarterCharacter, the Tideline Corps soldier every
-- player wears, from the import of Assets/Tideline Soldier v01/TidelineSoldier.fbx (asset 94212152531882) placed in
-- ServerStorage as SoldierImport. The body is fifteen plain invisible R15 blocks; the armour meshes are welded to them,
-- because the importer turns every mesh to face the other way and R15 code (GunRig, animations) needs true limb axes.
local MAPS = { ColorMap = 111668843445842, NormalMap = 132768893541364, RoughnessMap = 125796405263030, MetalnessMap = 103136998574328 }
-- studs from the ground between the feet: +X the soldier's right, front -Z
local CENTRE = {
	Backpack = Vector3.new(0, 3.3655, 0.8862),
	Glow_Backpack = Vector3.new(0, 3.5517, 1.1414),
	Glow_Head = Vector3.new(0.6828, 4.6994, -0.2437),
	Glow_LeftLowerArm = Vector3.new(-1.9328, 2.6483, 0),
	Glow_LeftUpperArm = Vector3.new(-1.9483, 3.4793, 0),
	Glow_RightLowerArm = Vector3.new(1.9328, 2.6483, 0),
	Glow_RightUpperArm = Vector3.new(1.9483, 3.4793, 0),
	Head = Vector3.new(0.0152, 4.4605, -0.0158),
	LeftFoot = Vector3.new(-0.469, 0.1448, -0.1032),
	LeftHand = Vector3.new(-1.4069, 1.9828, 0),
	LeftLowerArm = Vector3.new(-1.4534, 2.4172, 0),
	LeftLowerLeg = Vector3.new(-0.469, 0.7383, -0.0983),
	LeftUpperArm = Vector3.new(-1.4466, 3.3069, 0),
	LeftUpperLeg = Vector3.new(-0.469, 1.4345, 0),
	LowerTorso = Vector3.new(0, 1.9207, 0),
	RightFoot = Vector3.new(0.469, 0.1448, -0.1032),
	RightHand = Vector3.new(1.4069, 1.9828, 0),
	RightLowerArm = Vector3.new(1.4534, 2.4172, 0),
	RightLowerLeg = Vector3.new(0.469, 0.7383, -0.0983),
	RightUpperArm = Vector3.new(1.4466, 3.3069, 0),
	RightUpperLeg = Vector3.new(0.469, 1.4345, 0),
	UpperTorso = Vector3.new(0, 3, -0.1121),
}
-- block centre, size, parent, the joint to it, its attachment name, the joint's place
type Limb = { any }
local BODY: { [string]: Limb } = {
	LowerTorso = { Vector3.new(0, 1.92, 0), Vector3.new(1.85, 0.44, 1), "HumanoidRootPart", "Root", "Root", Vector3.new(0, 1.95, 0) },
	UpperTorso = { Vector3.new(0, 3, -0.112), Vector3.new(1.9, 1.76, 1.3), "LowerTorso", "Waist", "Waist", Vector3.new(0, 2.124, 0) },
	Head = { Vector3.new(0, 4.36, 0), Vector3.new(1.4, 1.36, 1.5), "UpperTorso", "Neck", "Neck", Vector3.new(0, 3.75, 0) },
}
for side, x in { Right = 1, Left = -1 } do
	local function limb(name: string, cx: number, cy: number, cz: number, size: Vector3, parent: string, joint: string, jy: number)
		BODY[side .. name] = { Vector3.new(cx * x, cy, cz), size, parent, side .. joint, side .. joint, Vector3.new(cx * x, jy, 0) }
	end
	limb("UpperArm", 1.407, 3.31, 0, Vector3.new(0.9, 0.96, 0.9), "UpperTorso", "Shoulder", 3.683)
	limb("LowerArm", 1.407, 2.42, 0, Vector3.new(0.9, 0.86, 0.9), side .. "UpperArm", "Elbow", 2.834)
	limb("Hand", 1.407, 1.98, 0, Vector3.new(0.9, 0.21, 0.9), side .. "LowerArm", "Wrist", 2.076)
	limb("UpperLeg", 0.469, 1.434, 0, Vector3.new(0.9, 0.85, 0.9), "LowerTorso", "Hip", 1.862)
	limb("LowerLeg", 0.469, 0.66, 0, Vector3.new(0.9, 0.8, 0.9), side .. "UpperLeg", "Knee", 1.028)
	limb("Foot", 0.469, 0.145, -0.1, Vector3.new(0.95, 0.29, 1.15), side .. "LowerLeg", "Ankle", 0.269)
end

local import = game:GetService("ServerStorage"):FindFirstChild("SoldierImport") :: Model
local soldier = Instance.new("Model")
soldier.Name = "StarterCharacter"
local function block(name: string, at: Vector3, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.CastShadow = name, size, CFrame.new(at), 1, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = soldier
	return p
end
local parts: { [string]: Part } = { HumanoidRootPart = block("HumanoidRootPart", Vector3.new(0, 2.95, 0), Vector3.new(2, 2, 1)) }
parts.HumanoidRootPart.CanCollide = false
for name, b in BODY do
	parts[name] = block(name, b[1], b[2])
end
for name, b in BODY do
	local child, parent, at = parts[name], parts[b[3]], CFrame.new(b[6])
	local m = Instance.new("Motor6D")
	m.Name, m.Part0, m.Part1 = b[4], parent, child
	m.C0, m.C1 = parent.CFrame:ToObjectSpace(at), child.CFrame:ToObjectSpace(at)
	m.Parent = child
	for _, p in { parent, child } do -- the engine builds R15 joints from these
		local a = Instance.new("Attachment")
		a.Name, a.CFrame, a.Parent = b[5] .. "RigAttachment", p.CFrame:ToObjectSpace(at), p
	end
end
-- one look, cloned: every separate one asks Roblox for its own texture pack, and those are rate limited
local skin = Instance.new("SurfaceAppearance")
skin.Color = Color3.fromRGB(118, 121, 128) -- the ship's lights blow out the plain maps
for map, id in MAPS do
	(skin :: any)[map] = "rbxassetid://" .. id
end
for name, centre in CENTRE do
	local glow = name:find("^Glow_") ~= nil
	local limb = if glow then name:sub(6) else name
	local p = (import:FindFirstChild(name) :: MeshPart):Clone()
	p.Name = "Suit_" .. name
	p.CFrame = CFrame.new(centre) * CFrame.Angles(0, math.pi, 0)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, false, true, not glow
	if glow then
		p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(69, 210, 245)
	else
		p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(96, 99, 108) -- seen until the maps load
		skin:Clone().Parent = p
	end
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = parts[if limb == "Backpack" then "UpperTorso" else limb], p
	w.Parent = p
	p.Parent = soldier
end
local h = Instance.new("Humanoid")
h.RigType, h.HipHeight, h.AutomaticScalingEnabled = Enum.HumanoidRigType.R15, 1.95, false
h.BreakJointsOnDeath = false -- DropService takes him apart instead, keeping the armour on
h.Parent = soldier
Instance.new("Animator").Parent = h
soldier.PrimaryPart = parts.HumanoidRootPart
local StarterPlayer = game:GetService("StarterPlayer")
local old = StarterPlayer:FindFirstChild("StarterCharacter")
if old then
	old:Destroy()
end
soldier.Parent = StarterPlayer
import:Destroy()
return #soldier:GetChildren()
