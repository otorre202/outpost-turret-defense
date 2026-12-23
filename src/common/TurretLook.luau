--!strict
-- The MG-02 twin plasma machine gun as you see it (the owner's sheet of 2026-12-23; the specs' Laser Gun Turret): it falls as a drop pod, the armour petals open,
-- four legs swing out to the ground and the twin guns come up and level out. Meshes: Assets.TurretMG02 (tests/Tools/TurretBuild).
-- The hull, petals and legs are the chassis the Mortar and the SAM Site will stand on too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TurretLook = {}

local PIVOT = 4.2 -- where the guns tilt, from the ground
local SIDE, LIFT = 1.06, 0.35 -- each gun from the pivot
TurretLook.MUZZLE = Vector3.new(SIDE, PIVOT + LIFT, -3.8) -- of the right gun, facing -Z, from the ground
TurretLook.PIVOT = PIVOT
TurretLook.EYE = Vector3.new(0, 1.7, -0.6) -- the lens, from the pivot

local HIP, KNEE, ANKLE = Vector3.new(0, 2.05, -1.76), 1.25, 1.3 -- the hip on the hull; thigh and shin lengths
local STEP, SOLE = 1.86, 0.31 -- how far out from its hip a foot stands, and the ankle's height over the ground
local HINGE, PETAL = Vector3.new(0, 0.74, -1.98), 2.15
local POD, SINK = 0.62, -0.9 -- the drop pod's scale, and its middle once it is dug in
local LOW = 2.4 -- studs the head starts down inside the hull

type Piece = { part: BasePart, rel: CFrame, at: CFrame }
type Leg = { thigh: Piece, shin: Piece, foot: Piece }
export type Look = {
	scale: number, model: Model, parts: { BasePart }, pod: { Piece }, hull: { Piece }, petals: { Piece }, legs: { Leg }, yoke: Piece, head: { Piece }, guns: { { Piece } },
	ground: { number }, still: CFrame?, folded: boolean?,
}

-- size: 1 on the battlefield, less for the ship's holograms. pod: also the drop pod it comes down in (up = 0).
function TurretLook.build(size: number?, pod: boolean?): Look
	local whole = size or 1
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local kit = assets:WaitForChild("TurretMG02")
	local model, parts = Instance.new("Model"), {}
	model.Name = "TurretLook"
	local function add(src: BasePart, scale: number, rel: CFrame, at: CFrame?): Piece
		local p = src:Clone()
		for _, c in p:GetChildren() do
			if not c:IsA("SurfaceAppearance") then
				c:Destroy()
			end
		end
		p.Size = src.Size * scale * whole
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Parent = true, false, false, false, model
		table.insert(parts, p)
		return { part = p, rel = rel, at = at or CFrame.identity }
	end
	local function piece(name: string, at: CFrame?): Piece
		local src = kit:WaitForChild(name) :: BasePart
		return add(src, 1, src.PivotOffset:Inverse(), at) -- each is drawn around its own hinge
	end
	local look: Look = {
		scale = whole, model = model, parts = parts, pod = {}, hull = { piece("Hull"), piece("HullGlow") }, petals = {}, legs = {}, yoke = piece("Yoke"),
		head = { piece("Cradle"), piece("CradleGlow") }, guns = { {}, {} }, ground = { 0, 0, 0, 0, 0, 0 }, still = nil, folded = nil,
	}
	for i = 1, 4 do
		look.petals[i] = piece("Petal")
		look.legs[i] = { thigh = piece("Thigh"), shin = piece("Shin"), foot = piece("Foot") }
	end
	for i, side in { 1, -1 } do -- 1: its right gun
		local gun = CFrame.new(side * SIDE, LIFT, 0)
		look.guns[i] = { piece("Gun", gun), piece("GunGlow", gun) }
		local drum = CFrame.new(side * 1.3, -0.5, -0.12)
		table.insert(look.head, piece("Drum", drum))
		table.insert(look.head, piece("DrumGlow", drum))
		table.insert(look.head, piece("Shield", CFrame.new(side * 0.1, 0.08, 0.62) * CFrame.Angles(0, if side == 1 then math.pi else 0, 0)))
	end
	if pod then
		local capsule = assets:WaitForChild("DropCapsule")
		local hull = (capsule:FindFirstChild("Hull", true) :: BasePart).CFrame
		for _, name in { "Hull", "Armor", "FuelGauge", "Door", "DoorDecals", "Shield", "Top" } do
			local src = capsule:FindFirstChild(name, true) :: BasePart
			local rel = hull:ToObjectSpace(src.CFrame)
			local p = add(src, POD, rel.Rotation + rel.Position * POD, CFrame.new(0, SINK, 0) * CFrame.Angles(0, math.pi, 0)) -- its meshes face +Z
			p.part.Transparency = 0
			table.insert(look.pod, p)
		end
	end
	return look
end

-- Finds the ground under each foot and under the front petals, so they rest on a slope too.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Workspace.Terrain }
function TurretLook.settle(look: Look, at: CFrame)
	for i = 1, 6 do
		local bearing = if i <= 4 then (i - 1) * 90 else 45 * (if i == 5 then 1 else -1)
		local over = (at * CFrame.Angles(0, math.rad(bearing), 0)):PointToWorldSpace(Vector3.new(0, 4, -3.6))
		local hit = Workspace:Raycast(over, Vector3.new(0, -8, 0), params)
		look.ground[i] = if hit then math.clamp(hit.Position.Y - at.Position.Y, -0.65, 0.9) else 0
	end
	look.still = nil
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- How far the thigh and the shin lean out from straight up, for a foot on ground this high.
local function reach(ground: number): (number, number)
	local down = HIP.Y - SOLE - ground
	local out = math.min(STEP, math.sqrt(math.max(0.3, (KNEE + ANKLE - 0.01) ^ 2 - down * down)))
	local away = math.sqrt(out * out + down * down)
	local line = math.atan2(out, -down)
	return line - math.acos(math.clamp((KNEE * KNEE + away * away - ANKLE * ANKLE) / (2 * KNEE * away), -1, 1)), line + math.acos(math.clamp((ANKLE * ANKLE + away * away - KNEE * KNEE) / (2 * ANKLE * away), -1, 1))
end

local BACK = CFrame.Angles(0, math.pi, 0)

-- at: the ground under it, facing its slice. up: 0 inside the pod, 1 ready to fire. yaw and pitch in degrees.
-- Returns the head's pivot. kicks: studs each gun has been pushed back by its last bolt.
function TurretLook.pose(look: Look, at: CFrame, up: number, yaw: number, pitch: number, kicks: { number }): CFrame
	local size = look.scale
	local function put(p: Piece, frame: CFrame)
		local cf = frame * p.at * p.rel
		p.part.CFrame = at * (cf.Rotation + cf.Position * size)
	end
	local function stage(from: number, to: number): number
		return smooth((up - from) / (to - from))
	end
	local folded = up <= 0 and #look.pod > 0
	if folded ~= look.folded then
		look.folded, look.still = folded, nil
		for _, p in look.parts do
			p.LocalTransparencyModifier = if folded then 1 else 0
		end
		for _, p in look.pod do
			p.part.LocalTransparencyModifier = if folded then 0 else 1
		end
	end
	if folded then
		for _, p in look.pod do
			put(p, CFrame.identity)
		end
		return at * CFrame.new(0, PIVOT * size, 0)
	end

	if look.still ~= at then
		look.still = if up >= 1 then at else nil
		for _, p in look.hull do
			put(p, CFrame.identity)
		end
		local open = stage(0, 0.34)
		open += 0.09 * math.sin(math.clamp((up - 0.34) / 0.2, 0, 1) * math.pi * 2) * (1 - stage(0.34, 0.54)) -- they bounce once
		for i, petal in look.petals do -- the front two drop to the ground, the back two stay up as armour
			local rest = if i == 1 or i == 4 then math.pi / 2 + math.asin(math.clamp((HINGE.Y - 0.12 - look.ground[if i == 1 then 5 else 6]) / PETAL, -0.2, 0.6)) else math.rad(30)
			put(petal, CFrame.Angles(0, math.rad(i * 90 - 45), 0) * CFrame.new(HINGE) * CFrame.Angles(-(math.rad(-6) + (rest + math.rad(6)) * open), 0, 0))
		end
		local out = stage(0.12, 0.56)
		for i, leg in look.legs do
			local thigh, shin = reach(look.ground[i])
			thigh, shin = math.rad(12) + (thigh - math.rad(12)) * out, math.rad(172) + (shin - math.rad(172)) * out
			local hip = CFrame.Angles(0, math.rad((i - 1) * 90), 0) * CFrame.new(HIP)
			local knee = hip * CFrame.new(0, math.cos(thigh) * KNEE, -math.sin(thigh) * KNEE)
			put(leg.thigh, hip * CFrame.Angles(-thigh, 0, 0) * BACK)
			put(leg.shin, knee * CFrame.Angles(-shin, 0, 0) * BACK)
			put(leg.foot, knee * CFrame.new(0, math.cos(shin) * ANKLE, -math.sin(shin) * ANKLE))
		end
	end

	local down = -LOW * (1 - stage(0.2, 0.66))
	local turn = CFrame.new(0, down, 0) * CFrame.Angles(0, math.rad(yaw), 0)
	put(look.yoke, turn)
	local tip = up - 0.5 -- the guns come up pointing at the sky, then swing level, a touch too far
	local level = smooth(tip / 0.5) + 0.05 * math.sin(math.clamp((tip - 0.3) / 0.2, 0, 1) * math.pi)
	local head = turn * CFrame.new(0, PIVOT, 0) * CFrame.Angles(math.rad(pitch + 80 * (1 - level)), 0, 0)
	for _, p in look.head do
		put(p, head)
	end
	for i, gun in look.guns do
		for _, p in gun do
			put(p, head * CFrame.new(0, 0, kicks[i] / size))
		end
	end
	return at * (head.Rotation + head.Position * size)
end

return TurretLook
