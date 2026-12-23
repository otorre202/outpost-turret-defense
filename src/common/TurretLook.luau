--!strict
-- The Laser Gun Turret as you see it: a small drop pod sunk in the sand, with twin TC-16s behind armour on top.
-- shortcut: built from the drop pod's and the machine gun's own meshes until the turret has its own model; swap build() then.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TurretLook = {}

local POD, GUN = 0.62, 2.3 -- scales
local SINK = -0.9 -- the hull's middle, with the pod dug in
local ROOF = 2.378 -- top of the dug-in hull
local PIVOT = ROOF + 1.2
local SPREAD = 0.85 -- each gun from the middle
TurretLook.MUZZLE = Vector3.new(SPREAD, PIVOT + 0.43, -3.8) -- of the right gun, facing -Z, from the ground
TurretLook.PIVOT = PIVOT

type Piece = { part: BasePart, rel: CFrame }
export type Look = { scale: number, model: Model, base: { Piece }, head: { Piece }, guns: { { Piece } }, parts: { BasePart } }

local FRONT = CFrame.Angles(0, math.pi, 0) -- the meshes face +Z

-- scale: 1 on the battlefield, less for the ship's holograms.
function TurretLook.build(size: number?): Look
	local whole = size or 1
	local pod = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("DropCapsule") :: Model
	local gun = ReplicatedStorage:WaitForChild("GunneryAssets"):WaitForChild("PlasmaMG")
	local look: Look = { scale = whole, model = Instance.new("Model"), base = {}, head = {}, guns = { {}, {} }, parts = {} }
	look.model.Name = "TurretLook"
	local function piece(from: Instance, name: string, scale: number, rel: (CFrame) -> CFrame, list: { Piece })
		local src = from:FindFirstChild(name, true) :: BasePart
		local p = src:Clone()
		for _, c in p:GetChildren() do
			if not c:IsA("SurfaceAppearance") then
				c:Destroy()
			end
		end
		p.Size, p.Transparency = src.Size * scale * whole, 0
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Parent = look.model
		table.insert(look.parts, p)
		local at = FRONT * rel(src.CFrame)
		table.insert(list, { part = p, rel = at.Rotation + at.Position * whole })
	end
	local hull = (pod:FindFirstChild("Hull", true) :: BasePart).CFrame
	for _, name in { "Hull", "Armor", "FuelGauge", "Door", "DoorDecals", "Shield" } do
		piece(pod, name, POD, function(cf)
			local rel = hull:ToObjectSpace(cf)
			return CFrame.new(0, SINK, 0) * (rel.Rotation + rel.Position * POD)
		end, look.base)
	end
	-- the head's pieces sit around its pivot
	local receiver = (gun:FindFirstChild("MainReceiver") :: BasePart).CFrame
	for i, side in { 1, -1 } do -- 1: its right gun, once turned to face -Z
		for _, name in { "MainReceiver_TidelineBody", "MainReceiver_TidelineGlow", "AmmoBox_TidelineDrum" } do
			piece(gun, name, GUN, function(cf)
				local rel = receiver:ToObjectSpace(cf)
				return CFrame.new(-side * SPREAD, 0.25, 1.1) * (rel.Rotation + rel.Position * GUN)
			end, look.guns[i])
		end
		piece(pod, "Door", POD, function()
			return CFrame.new(side * 1.75, 0, -0.7) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end, look.head)
	end
	piece(pod, "Top", 0.4, function()
		return CFrame.new(0, 1.4, -1.4) * CFrame.Angles(0, math.pi, 0)
	end, look.head)
	return look
end

-- at: the ground under it, facing its slice. up: 0 with the guns inside the pod, 1 raised. yaw and pitch in degrees.
-- Returns the head's pivot. kicks: studs each gun has been pushed back by its last bolt.
function TurretLook.pose(look: Look, at: CFrame, up: number, yaw: number, pitch: number, kicks: { number }): CFrame
	for _, p in look.base do
		p.part.CFrame = at * p.rel
	end
	local head = at * CFrame.new(0, (PIVOT - 3.6 * (1 - up)) * look.scale, 0) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
	for _, p in look.head do
		p.part.CFrame = head * p.rel
	end
	for i, gun in look.guns do
		for _, p in gun do
			p.part.CFrame = head * CFrame.new(0, 0, kicks[i]) * p.rel
		end
	end
	return head
end

return TurretLook
