--!strict
-- The turrets as you see them (the owner's sheets of 2026-12-23). Each falls as a drop pod, its armour opens, four legs swing out
-- to the ground and the head comes up. MG: the MG-02 twin plasma machine gun (the specs' Laser Gun Turret). Mortar: the MT-03. Shield: the FF-04. Sam: the AA-01.
-- Meshes: Assets.TurretMG02, TurretMT03, TurretFF04 and TurretAA01 (tests/Tools/TurretBuild). The legs are the same ones.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TurretLook = {}

local PIVOT = 4.2 -- where the guns tilt, from the ground
local SIDE, LIFT = 1.06, 0.35 -- each gun from the pivot
TurretLook.MUZZLE = Vector3.new(SIDE, PIVOT + LIFT, -3.8) -- of the right gun, facing -Z, from the ground
TurretLook.PIVOT = PIVOT
TurretLook.EYE = Vector3.new(0, 1.7, -0.6) -- the lens, from the pivot

local KNEE, ANKLE = 1.25, 1.3 -- thigh and shin lengths
local SOLE = 0.31 -- the ankle's height over the ground
local POD, SINK = 0.62, -0.9 -- the drop pod's scale, and its middle once it is dug in

-- hip: on the hull. step: how far out from it a foot stands. hinge, flap: where an armour plate hangs, and how long it is.
-- back: degrees the two rear plates stop at (nil: they go down too). low: studs the head starts down inside. tip: degrees it starts up.
-- behind: studs the pivot lies behind the middle.
type Chassis = { pivot: number, hip: Vector3, step: number, hinge: Vector3, flap: number, back: number?, low: number, tip: number, behind: number? }
local CHASSIS: { [string]: Chassis } = {
	MG = { pivot = PIVOT, hip = Vector3.new(0, 2.05, -1.76), step = 1.86, hinge = Vector3.new(0, 0.74, -1.98), flap = 2.15, back = 30, low = 2.4, tip = 80 },
	Sam = { pivot = 4.1, hip = Vector3.new(0, 2.05, -1.76), step = 1.86, hinge = Vector3.new(0, 0.74, -1.98), flap = 2.15, back = 30, low = 2.9, tip = 20, behind = 0.1 },
	Mortar = { pivot = 3.7, hip = Vector3.new(0, 1.3, -2.02), step = 2.1, hinge = Vector3.new(0, 1.22, -2.2), flap = 2.12, back = nil, low = 1.5, tip = 45 },
	Shield = { pivot = 7.35, hip = Vector3.new(0, 1.3, -2.02), step = 2.1, hinge = Vector3.new(0, 1.22, -2.2), flap = 2.12, back = nil, low = 2.4, tip = 0 },
}
TurretLook.MORTAR = Vector3.new(0, CHASSIS.Mortar.pivot, 0) -- its pivot, from the ground
-- the SAM site: the middle of its box, from the pivot; a tube from there (1 to 4) and its length
local BOX = 0.98
TurretLook.SAM = Vector3.new(0, CHASSIS.Sam.pivot + BOX, 0) -- from the ground
TurretLook.TUBES = { Vector3.new(0.43, BOX + 0.38, -0.5), Vector3.new(-0.43, BOX - 0.38, -0.5), Vector3.new(-0.43, BOX + 0.38, -0.5), Vector3.new(0.43, BOX - 0.38, -0.5) }
TurretLook.TUBE = 1.94
-- the shield generator: its ball of plasma, and what the lightning jumps to, from the ball
TurretLook.BALL, TurretLook.TIPS = 0.95, { Vector3.new(1.64, -0.2, 0), Vector3.new(-1.64, -0.2, 0), Vector3.new(0, -1.19, 0) }
local ARM = Vector3.new(-1.3, 2.9, 0) -- an arm's hinge
local KITS = { MG = { "TurretMG02" }, Mortar = { "TurretMT03", "TurretMG02" }, Shield = { "TurretFF04", "TurretMT03", "TurretMG02" }, Sam = { "TurretAA01", "TurretMG02" } } -- the MT-03's base, the MG-02's legs
TurretLook.REST = 42 -- degrees its tube points up when nobody aims it

type Piece = { part: BasePart, rel: CFrame, at: CFrame, gone: boolean? }
type Leg = { thigh: Piece, shin: Piece, foot: Piece }
export type Look = {
	kind: string, scale: number, model: Model, parts: { BasePart }, pod: { Piece }, hull: { Piece }, petals: { Piece }, legs: { Leg }, yoke: { Piece }, head: { Piece }, guns: { { Piece } }, arms: { { Piece } }, ball: BasePart?,
	ground: { number }, still: CFrame?, folded: boolean?,
}

-- kind: from TurretRules.KINDS. size: 1 on the battlefield, less for the ship's holograms. pod: also the drop pod it comes down in (up = 0).
function TurretLook.build(kind: string, size: number?, pod: boolean?): Look
	local whole = size or 1
	local assets = ReplicatedStorage:WaitForChild("Assets")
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
		for _, kit in KITS[kind] do
			local src = assets:WaitForChild(kit):FindFirstChild(name)
			if src then
				return add(src, 1, src.PivotOffset:Inverse(), at) -- each is drawn around its own hinge
			end
		end
		error(`no {name} for the {kind}`)
	end
	local gun, shield, sam = kind == "MG", kind == "Shield", kind == "Sam"
	local slim = gun or sam -- on the MG-02's hull
	local look: Look = {
		kind = kind, scale = whole, model = model, parts = parts, pod = {}, hull = if slim then { piece("Hull"), piece("HullGlow") } else { piece("Base"), piece("BaseGlow") }, petals = {}, legs = {}, yoke = if shield then { piece("Core"), piece("CoreGlow"), piece("Glass") } else { piece("Yoke") },
		head = if shield then {} else { piece("Cradle"), piece("CradleGlow") }, guns = {}, arms = {}, ball = nil, ground = { 0, 0, 0, 0, 0, 0, 0, 0 }, still = nil, folded = nil,
	}
	for i = 1, 4 do
		look.petals[i] = piece(if slim then "Petal" else "Ramp")
		look.legs[i] = { thigh = piece("Thigh"), shin = piece("Shin"), foot = piece("Foot") }
	end
	if shield then
		table.insert(look.hull, piece("Drum"))
		table.insert(look.hull, piece("DrumGlow"))
		look.arms = { { piece("Arm"), piece("ArmGlow") }, { piece("Arm"), piece("ArmGlow") } }
		local ball = Instance.new("Part")
		ball.Name, ball.Shape, ball.Size, ball.Material, ball.Color, ball.CastShadow = "Ball", Enum.PartType.Ball, Vector3.one * TurretLook.BALL, Enum.Material.Neon, Color3.fromRGB(120, 235, 255), false
		look.ball = add(ball, 1, CFrame.identity).part
	elseif sam then
		for i, side in { -1, 1 } do
			look.head[2 + i] = piece("Lobe", CFrame.new(side * 0.62, BOX + 1.36, 0.06) * CFrame.Angles(0, if side == 1 then math.pi else 0, 0))
		end
		for i, tube in TurretLook.TUBES do
			look.guns[i] = { piece("Tube", CFrame.new(tube)), piece("TubeGlow", CFrame.new(tube)) }
		end
	elseif not gun then
		local cell = CFrame.new(-1.72, CHASSIS.Mortar.pivot - 0.62, 0.1)
		table.insert(look.yoke, piece("Cell", cell))
		table.insert(look.yoke, piece("CellGlow", cell))
		look.guns[1] = { piece("Tube"), piece("TubeGlow") }
	end
	for i, side in if gun then { 1, -1 } else {} do -- 1: its right gun
		local barrel = CFrame.new(side * SIDE, LIFT, 0)
		look.guns[i] = { piece("Gun", barrel), piece("GunGlow", barrel) }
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

-- Finds the ground under each foot and under the plates that go down, so they rest on a slope too.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Workspace.Terrain }
function TurretLook.settle(look: Look, at: CFrame)
	for i = 1, 8 do
		local bearing = if i <= 4 then (i - 1) * 90 else (i - 5) * 90 + 45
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
local function reach(body: Chassis, ground: number): (number, number)
	local down = body.hip.Y - SOLE - ground
	local out = math.min(body.step, math.sqrt(math.max(0.3, (KNEE + ANKLE - 0.01) ^ 2 - down * down)))
	local away = math.sqrt(out * out + down * down)
	local line = math.atan2(out, -down)
	return line - math.acos(math.clamp((KNEE * KNEE + away * away - ANKLE * ANKLE) / (2 * KNEE * away), -1, 1)), line + math.acos(math.clamp((ANKLE * ANKLE + away * away - KNEE * KNEE) / (2 * ANKLE * away), -1, 1))
end

local BACK = CFrame.Angles(0, math.pi, 0)

-- at: the ground under it, facing its slice. up: 0 inside the pod, 1 ready to fire. yaw and pitch in degrees.
-- Returns the head's pivot. kicks: studs each gun has been pushed back by its last bolt.
function TurretLook.pose(look: Look, at: CFrame, up: number, yaw: number, pitch: number, kicks: { number }): CFrame
	local size, body = look.scale, CHASSIS[look.kind]
	local function put(p: Piece, frame: CFrame)
		if p.gone then
			return
		end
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
		return at * CFrame.new(0, body.pivot * size, 0)
	end

	if look.still ~= at then
		look.still = if up >= 1 then at else nil
		for _, p in look.hull do
			put(p, CFrame.identity)
		end
		local open = stage(0, 0.34)
		open += 0.09 * math.sin(math.clamp((up - 0.34) / 0.2, 0, 1) * math.pi * 2) * (1 - stage(0.34, 0.54)) -- they bounce once
		for i, petal in look.petals do
			local rest = if body.back and (i == 2 or i == 3) then math.rad(body.back) else math.pi / 2 + math.asin(math.clamp((body.hinge.Y - 0.12 - look.ground[4 + i]) / body.flap, -0.2, 0.8))
			put(petal, CFrame.Angles(0, math.rad(i * 90 - 45), 0) * CFrame.new(body.hinge) * CFrame.Angles(-(math.rad(-6) + (rest + math.rad(6)) * open), 0, 0))
		end
		local out = stage(0.12, 0.56)
		for i, leg in look.legs do
			local thigh, shin = reach(body, look.ground[i])
			thigh, shin = math.rad(12) + (thigh - math.rad(12)) * out, math.rad(172) + (shin - math.rad(172)) * out
			local hip = CFrame.Angles(0, math.rad((i - 1) * 90), 0) * CFrame.new(body.hip)
			local knee = hip * CFrame.new(0, math.cos(thigh) * KNEE, -math.sin(thigh) * KNEE)
			put(leg.thigh, hip * CFrame.Angles(-thigh, 0, 0) * BACK)
			put(leg.shin, knee * CFrame.Angles(-shin, 0, 0) * BACK)
			put(leg.foot, knee * CFrame.new(0, math.cos(shin) * ANKLE, -math.sin(shin) * ANKLE))
		end
	end

	local down = -body.low * (1 - stage(0.2, 0.66))
	local turn = CFrame.new(0, down, 0) * CFrame.Angles(0, math.rad(yaw), 0)
	for _, p in look.yoke do
		put(p, turn)
	end
	local tip = up - 0.5 -- the guns come up pointing at the sky, then swing level, a touch too far
	local level = smooth(tip / 0.5) + 0.05 * math.sin(math.clamp((tip - 0.3) / 0.2, 0, 1) * math.pi)
	local behind = body.behind or 0
	local head = turn * CFrame.new(0, body.pivot, behind) * CFrame.Angles(math.rad(pitch + body.tip * (1 - level)), 0, 0) * CFrame.new(0, 0, -behind)
	for _, p in look.head do
		put(p, head)
	end
	for i, gun in look.guns do
		for _, p in gun do
			put(p, head * CFrame.new(0, 0, kicks[i] / size))
		end
	end
	for i, arm in look.arms do
		local hinge = CFrame.new(0, down / 1.5, 0) * CFrame.Angles(0, (i - 1) * math.pi, 0) * CFrame.new(ARM) * CFrame.Angles(0, 0, math.rad(-24) * (1 - stage(0.5, 1)))
		for _, p in arm do
			put(p, hinge)
		end
	end
	local ball = look.ball
	if ball then
		ball.CFrame = at * (head.Rotation + head.Position * size)
		ball.Size = Vector3.one * math.max(0.05, TurretLook.BALL * size * stage(0.85, 1)) -- it lights once the arms are up
	end
	return at * (head.Rotation + head.Position * size)
end

-- What comes off, piece by piece, as it takes damage: each entry moves as one. The first ones go while it still fights, so they are
-- armour only; the rest go when it is destroyed. The hull stays behind and burns.
function TurretLook.loose(look: Look): ({ { Piece } }, { { Piece } })
	local first, rest = { { look.petals[3] }, {}, { look.petals[2] }, {} }, {}
	if look.kind == "MG" then
		first[2], first[4] = { look.head[5] }, { look.head[8] } -- the shields
		table.insert(rest, { look.head[3], look.head[4] })
		table.insert(rest, { look.head[6], look.head[7] })
	elseif look.kind == "Sam" then
		first[2], first[4] = { look.head[3] }, { look.head[4] } -- the radar's covers
	else
		first[2], first[4] = { look.petals[1] }, { look.petals[4] }
	end
	if look.kind == "Shield" then
		table.insert(rest, look.yoke)
	else
		if look.kind == "Mortar" then
			table.insert(rest, { look.yoke[2], look.yoke[3] })
		end
		table.insert(rest, { look.head[1], look.head[2] })
		table.insert(rest, { look.yoke[1] })
	end
	for _, arm in look.arms do
		table.insert(rest, arm)
	end
	for _, gun in look.guns do
		table.insert(rest, gun)
	end
	for _, leg in look.legs do
		table.insert(rest, { leg.thigh, leg.shin, leg.foot })
	end
	return first, rest
end

return TurretLook
