--!strict
-- The crawler's body, put together from the hover tank's own pieces (Assets.HoverTank) so that the two look like one army, with plain
-- metal and light in between. CrawlerLook.new makes it; pose puts it on a body and three feet (CrawlerRules bends the legs).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("CrawlerRules"))

local CrawlerLook = {}
local V, turn, rad = Vector3.new, CFrame.Angles, math.rad
CrawlerLook.RED, CrawlerLook.HOT, CrawlerLook.AMBER = Color3.fromRGB(255, 62, 38), Color3.fromRGB(255, 222, 200), Color3.fromRGB(255, 150, 46)
local DARK, DEAD = Color3.fromRGB(46, 47, 51), Color3.fromRGB(38, 16, 13)

-- One thing that moves as a whole, from where its joint is. lights: what glows in it.
export type Piece = { parts: { BasePart }, rel: { CFrame }, lights: { BasePart }, gone: boolean? }
export type Look = {
	model: Model, body: Piece, eye: Piece, lids: { Piece }, cores: { Piece }, plates: { Piece }, uppers: { Piece }, knees: { Piece }, lowers: { Piece }, feet: { Piece }, all: { Piece },
	pose: (body: CFrame, feet: { Vector3 }, open: number) -> (),
}

function CrawlerLook.new(kit: Instance): Look
	local model = Instance.new("Model")
	model.Name = "CrawlerLook"
	local all: { Piece } = {}
	local function piece(): Piece
		local p: Piece = { parts = {}, rel = {}, lights = {} }
		table.insert(all, p)
		return p
	end
	local function put(to: Piece, part: BasePart, rel: CFrame, light: boolean?)
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Parent = true, false, false, false, not light, model
		table.insert(to.parts, part)
		table.insert(to.rel, rel)
		if light then
			table.insert(to.lights, part)
		end
	end
	-- A piece of the tank, `size` times as big along each side, its own origin at `at`.
	local function mesh(to: Piece, name: string, at: CFrame, size: Vector3)
		for _, n in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(n)
			if src and src:IsA("BasePart") then
				local part = src:Clone()
				part.Size = src.Size * size
				local pivot = src.PivotOffset
				put(to, part, at * (pivot.Rotation + pivot.Position * size):Inverse(), n ~= name)
			end
		end
	end
	local function shape(to: Piece, kind: Enum.PartType, size: Vector3, at: CFrame, color: Color3?, light: boolean?)
		local part = Instance.new("Part")
		part.Name, part.Shape, part.Size, part.Color, part.Material = "Crawler", kind, size, color or DARK, if light then Enum.Material.Neon else Enum.Material.Metal
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		put(to, part, at, light)
	end
	local BALL, DISC, BLOCK = Enum.PartType.Ball, Enum.PartType.Cylinder, Enum.PartType.Block
	local flat = turn(0, 0, rad(90)) -- a cylinder lying as a plate

	local body = piece()
	shape(body, DISC, V(2.6, 12.6, 12.6), CFrame.new(0, -0.9, 0) * flat)
	shape(body, DISC, V(0.5, 13.1, 13.1), CFrame.new(0, 0, 0) * flat, CrawlerLook.RED, true)
	shape(body, DISC, V(1.4, 11.8, 11.8), CFrame.new(0, 0.8, 0) * flat)
	shape(body, DISC, V(1.6, 8, 8), CFrame.new(0, -2.6, 0) * flat)
	shape(body, DISC, V(0.4, 5.2, 5.2), CFrame.new(0, -3.3, 0) * flat, CrawlerLook.RED, true)
	mesh(body, "Turret", CFrame.new(0, 0.9, 0.3), V(1.42, 0.85, 1.2))

	local eye = piece()
	shape(eye, DISC, V(2.8, 5, 5), CFrame.new(0, 0, 1) * turn(0, rad(90), 0))
	shape(eye, DISC, V(0.5, 4.2, 4.2), CFrame.new(0, 0, -0.35) * turn(0, rad(90), 0), CrawlerLook.RED, true)
	shape(eye, BALL, Vector3.one * 3.2, CFrame.new(0, 0, -0.35), CrawlerLook.RED, true)
	local lids = {}
	for i = 1, 2 do -- over and under the eye
		lids[i] = piece()
		shape(lids[i], BLOCK, V(5.3, 2.1, 1.3), CFrame.new(0, 1.45, -1.4) * turn(rad(-14), 0, 0))
		shape(lids[i], BLOCK, V(4, 0.9, 1.9), CFrame.new(0, 2.2, -0.9) * turn(rad(-30), 0, 0), Color3.fromRGB(88, 90, 95))
	end

	local cores, plates, uppers, knees, lowers, feet = {}, {}, {}, {}, {}, {}
	for i = 1, 3 do
		cores[i] = piece()
		shape(cores[i], BALL, Vector3.one * 3.2, CFrame.identity, CrawlerLook.AMBER, true)
		shape(cores[i], DISC, V(0.5, 3.8, 3.8), CFrame.new(0, -0.9, 0) * flat)
		for k = 0, 2 do -- a cage round it
			local a = turn(0, k * rad(120) + rad(60), 0)
			shape(cores[i], BLOCK, V(0.6, 3.6, 0.5), a * CFrame.new(0, 0, -1.7) * turn(rad(-12), 0, 0), Color3.fromRGB(88, 90, 95))
		end
		plates[i] = piece() -- between the hip and the reactor
		mesh(plates[i], "Plate", CFrame.new(0, -1.9, -1.2) * turn(0, rad(90), 0), V(1.3, 0.95, 1.6))

		uppers[i] = piece() -- along -Z, from the hip to the knee
		shape(uppers[i], BALL, Vector3.one * 4, CFrame.identity)
		mesh(uppers[i], "Gun", CFrame.new(0, 0, 0.6), V(3, 3.2, (Rules.UPPER + 0.6) / 7.45))
		mesh(uppers[i], "Pod", CFrame.new(0, 1.5, -Rules.UPPER * 0.52), V(1.9, 1.4, 2.5))
		knees[i] = piece()
		shape(knees[i], BALL, Vector3.one * 3.5, CFrame.identity)
		shape(knees[i], DISC, V(3.9, 1.7, 1.7), CFrame.identity, CrawlerLook.RED, true)
		lowers[i] = piece() -- along -Z, from the knee to the foot
		mesh(lowers[i], "Gun", CFrame.new(0, 0, 0.4), V(2.5, 2.6, (Rules.LOWER + 0.9) / 7.45))
		mesh(lowers[i], "Plate", CFrame.new(-0.2, 0, -3.8) * turn(rad(90), 0, rad(90)), V(1.1, 1.8, 0.9))
		feet[i] = piece() -- standing on the ground
		mesh(feet[i], "Repulsor", CFrame.new(0, 1.2, 0), V(1.9, 1.7, 1.9))
		for k = 0, 2 do
			shape(feet[i], BLOCK, V(1, 0.9, 3.2), turn(0, k * rad(120), 0) * CFrame.new(0, 0.6, -2) * turn(rad(-14), 0, 0))
		end
	end

	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	local function set(p: Piece, at: CFrame)
		if not p.gone then
			for i, part in p.parts do
				table.insert(parts, part)
				table.insert(frames, at * p.rel[i])
			end
		end
	end
	return {
		model = model, body = body, eye = eye, lids = lids, cores = cores, plates = plates, uppers = uppers, knees = knees, lowers = lowers, feet = feet, all = all,
		-- open: how far its eye is, 0 to 1
		pose = function(at, stand, open)
			table.clear(parts)
			table.clear(frames)
			set(body, at)
			local front = at * CFrame.new(Rules.BOXES.Eye.at)
			set(eye, front)
			for i, lid in lids do
				set(lid, front * turn(0, 0, if i == 1 then 0 else math.pi) * turn(rad(38 * open), 0, 0) * CFrame.new(0, 0.75 * open - 0.25, 0))
			end
			local up = at.UpVector
			for i = 1, 3 do
				local hip = at * Rules.HIPS[i]
				local out = at * turn(0, -Rules.WAYS[i], 0)
				set(cores[i], out.Rotation + at * Rules.BOXES["Core" .. i].at)
				set(plates[i], out.Rotation + hip)
				local knee, foot = Rules.leg(hip, stand[i] + V(0, 1.2, 0), up)
				local side = (knee - hip):Cross(foot - knee)
				side = if side.Magnitude > 0.01 then side.Unit else out.RightVector
				local thigh, shin = (knee - hip).Unit, (foot - knee).Unit
				set(uppers[i], CFrame.fromMatrix(hip, -side, side:Cross(thigh), -thigh))
				set(knees[i], CFrame.fromMatrix(knee, -side, side:Cross(thigh), -thigh))
				set(lowers[i], CFrame.fromMatrix(knee, -side, side:Cross(shin), -shin))
				set(feet[i], CFrame.new(foot - V(0, 1.2, 0)) * out.Rotation)
			end
			Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end,
	}
end

function CrawlerLook.light(p: Piece, color: Color3)
	for _, part in p.lights do
		part.Color = color
	end
end

-- Its power is gone.
function CrawlerLook.dark(p: Piece)
	for _, part in p.lights do
		part.Material, part.Color = Enum.Material.Metal, DEAD
	end
end

return CrawlerLook
