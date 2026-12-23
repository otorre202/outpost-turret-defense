--!strict
-- Run in Studio Edit. Builds ServerStorage.EnemyTrooper, the rifle trooper RobotSpawner clones, from the import of
-- Assets/Enemy Trooper v01/EnemyTrooper.fbx placed in ServerStorage as TrooperImport.
-- Same body as tools/PrepareTidelineSoldier: fifteen unseen R15 blocks with the armour welded on, because the importer turns
-- every mesh to face the other way. The rifle is laid out like PlasmaMG (MainReceiver, +Z = muzzle), so GunRig can pose the hands.
-- Assets/Materials v02 (2026-12-23); no bump map: his plates are flat at this size. The model is asset 95353745943209.
local MAPS = { ColorMap = 73981015793737, RoughnessMap = 130632478093152, MetalnessMap = 107927708202947 }
-- studs from the ground between the feet: +X its right, front -Z. The rifle's own: from its grip.
local CENTRE = {
	Glow_Head = Vector3.new(0, 4.281, -0.531),
	Glow_LeftLowerArm = Vector3.new(-1.5586, 2.3862, -0.5241),
	Glow_Rifle = Vector3.new(0, 0.171, -1.6345),
	Glow_RightLowerArm = Vector3.new(1.5586, 2.3862, -0.5241),
	Glow_UpperTorso = Vector3.new(0, 3.3138, -0.631),
	Head = Vector3.new(0, 4.1828, -0.0611),
	LeftFoot = Vector3.new(-0.469, 0.152, -0.1517),
	LeftHand = Vector3.new(-1.4069, 1.9828, 0),
	LeftLowerArm = Vector3.new(-1.5, 2.4897, -0.0131),
	LeftLowerLeg = Vector3.new(-0.4954, 0.6839, -0.0636),
	LeftUpperArm = Vector3.new(-1.5649, 3.4418, 0),
	LeftUpperLeg = Vector3.new(-0.5259, 1.4345, 0),
	LowerTorso = Vector3.new(0, 1.9069, -0.0138),
	Rifle = Vector3.new(0, 0.0717, -0.7669),
	RightFoot = Vector3.new(0.469, 0.152, -0.1517),
	RightHand = Vector3.new(1.4069, 1.9828, 0),
	RightLowerArm = Vector3.new(1.5, 2.4897, -0.0131),
	RightLowerLeg = Vector3.new(0.4954, 0.6839, -0.0636),
	RightUpperArm = Vector3.new(1.5649, 3.4418, 0),
	RightUpperLeg = Vector3.new(0.5259, 1.4345, 0),
	UpperTorso = Vector3.new(0, 3.0992, 0.2027),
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

local ServerStorage = game:GetService("ServerStorage")
local GunRig = require(game:GetService("ReplicatedStorage"):WaitForChild("GunRig")) :: any
local import = ServerStorage:FindFirstChild("TrooperImport") :: Model
local trooper = Instance.new("Model")
trooper.Name = "EnemyTrooper"
local function block(name: string, at: Vector3, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.CastShadow = name, size, CFrame.new(at), 1, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = trooper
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

local BACK = CFrame.Angles(0, math.pi, 0)
local rifle = Instance.new("Model")
rifle.Name, rifle.Parent = "Rifle", trooper
local receiver = Instance.new("Part")
receiver.Name, receiver.Size, receiver.CFrame, receiver.Transparency = "MainReceiver", Vector3.new(0.3, 0.6, 2.6), CFrame.new(0, 3.4, -1.5) * BACK, 1
receiver.CanCollide, receiver.CanQuery, receiver.CanTouch, receiver.Massless, receiver.CastShadow, receiver.Parent = false, false, false, true, false, rifle
for name, cf in {
	Muzzle = CFrame.new(0, 0.171, 2.37),
	RightGripAtt = GunRig.GRIPS.Right.Rotation + Vector3.new(-0.05, -0.16, -0.1),
	LeftGripAtt = GunRig.GRIPS.Left.Rotation + Vector3.new(0.03, -0.2, 0.95),
} do
	local a = Instance.new("Attachment")
	a.Name, a.CFrame, a.Parent = name, cf, receiver
end
local grip = Instance.new("Motor6D")
grip.Name, grip.Part0, grip.Part1 = GunRig.GRIP, parts.UpperTorso, receiver
grip.C0, grip.C1, grip.Parent = GunRig.restC0(parts.UpperTorso), CFrame.new(0, 0.171, -0.352) * BACK, receiver -- 0.47 ahead of the butt

local skin = Instance.new("SurfaceAppearance") -- one look, cloned: every separate one asks Roblox for its own texture pack
for map, id in MAPS do
	(skin :: any)[map] = "rbxassetid://" .. id
end
for name, centre in CENTRE do
	local glow = name:find("^Glow_") ~= nil
	local limb = if glow then name:sub(6) else name
	local held = limb == "Rifle"
	local p = (import:FindFirstChild(name) :: MeshPart):Clone()
	p.Name = "Armor_" .. name
	p.CFrame = (if held then receiver.CFrame * BACK else CFrame.identity) * CFrame.new(centre) * BACK
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = false, false, false, false, true, not glow
	if glow then
		p.Material, p.Color = Enum.Material.Neon, Color3.fromRGB(255, 34, 20)
	else
		p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(62, 63, 67)
		skin:Clone().Parent = p
	end
	-- A Weld, not a WeldConstraint: that one takes its offset from where the parts happen to be, and the grip joint turns the
	-- receiver 40 degrees when the trooper spawns, so the rifle you see pointed away from the one that fires.
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = if held then receiver else parts[limb], p
	w.C0 = (w.Part0 :: BasePart).CFrame:ToObjectSpace(p.CFrame)
	w.Parent = p
	p.Parent = if held then rifle else trooper
end
local h = Instance.new("Humanoid")
h.RigType, h.HipHeight, h.AutomaticScalingEnabled = Enum.HumanoidRigType.R15, 1.95, false
h.BreakJointsOnDeath, h.RequiresNeck = false, false -- RobotSpawner takes it apart
h.DisplayDistanceType, h.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
h.Parent = trooper
Instance.new("Animator").Parent = h
local moves = ServerStorage:FindFirstChild("OutpostRobotTemplate") or ServerStorage:FindFirstChild("EnemyTrooper") -- its walk and run clips
assert(moves, "no Animate to copy");
(moves :: any).Animate:Clone().Parent = trooper
trooper.PrimaryPart = parts.HumanoidRootPart
local old = ServerStorage:FindFirstChild("EnemyTrooper")
if old then
	old:Destroy()
end
trooper.Parent = ServerStorage
return #trooper:GetDescendants()
