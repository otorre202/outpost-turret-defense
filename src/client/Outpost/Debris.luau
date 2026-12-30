--!strict
-- Pieces that come off things. Each client throws its own: a short flight, one bounce, then it lies there, sinks and is gone.
-- Worked out here instead of by the physics engine, so nobody can trip over them and a phone pays almost nothing.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Debris = {}

local MOST = 70 -- groups lying around at once; the oldest goes first
local GRAVITY = -52
local SINK = 1.4 -- seconds; a hull takes longer

type Group = { parts: { BasePart }, rel: { CFrame }, at: CFrame, speed: Vector3, spin: Vector3, half: number, sink: number, age: number, life: number, still: boolean, bounced: boolean, lands: ((Vector3, number) -> ())? }
local groups: { Group } = {}
local folder = Instance.new("Folder")
folder.Name = "Debris"

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Workspace.Terrain }

local function drop(i: number)
	for _, p in groups[i].parts do
		p:Destroy()
	end
	table.remove(groups, i)
end

local function step(g: Group, dt: number)
	g.age += dt
	if not g.still then
		g.speed += Vector3.new(0, GRAVITY * dt, 0)
		local move = g.speed * dt
		local hit = if g.speed.Y < 0 then Workspace:Raycast(g.at.Position, move - Vector3.new(0, g.half, 0), params) else nil
		local turn = CFrame.fromAxisAngle(if g.spin.Magnitude > 0 then g.spin.Unit else Vector3.yAxis, g.spin.Magnitude * dt)
		g.at = CFrame.new(g.at.Position + move) * turn * g.at.Rotation
		if hit then
			g.at = g.at.Rotation + Vector3.new(g.at.X, hit.Position.Y + g.half, g.at.Z)
			if g.lands then
				local lands = g.lands
				g.lands = nil
				task.spawn(lands, hit.Position, -g.speed.Y)
			end
			if g.bounced or g.speed.Y > -14 then
				g.still = true
			else
				g.bounced = true
				g.speed, g.spin = Vector3.new(g.speed.X * 0.5, -g.speed.Y * 0.28, g.speed.Z * 0.5), g.spin * 0.45
			end
		end
	end
	local sunk = math.clamp((g.age - g.life) / g.sink, 0, 1)
	for i, p in g.parts do
		p.CFrame = (g.at - Vector3.new(0, sunk * sunk * (g.half * 2 + 1), 0)) * g.rel[i]
	end
end

-- parts move as one, from where they are now. life: seconds before it sinks. lands: called the first time it hits the ground, with how fast.
function Debris.throw(parts: { BasePart }, speed: Vector3, spin: Vector3, life: number, lands: ((Vector3, number) -> ())?)
	local main = parts[1]
	if #groups >= MOST then
		drop(1)
	end
	folder.Parent = Workspace
	local at, rel = main.CFrame, {}
	for i, p in parts do
		rel[i] = at:ToObjectSpace(p.CFrame)
		p.Parent = folder
	end
	local s = main.Size
	local half = math.min(s.X, s.Y, s.Z) / 2
	table.insert(groups, { parts = table.clone(parts), rel = rel, at = at, speed = speed, spin = spin, half = half, sink = math.max(SINK, half * 0.7), age = 0, life = life, still = false, bounced = false, lands = lands })
end

-- The same, blown away from `from`: big pieces go slower and hardly turn. push: studs a second for a small one.
function Debris.scatter(parts: { BasePart }, from: Vector3, speed: Vector3, push: number, life: number)
	local out = (parts[1].Position - from) * Vector3.new(1, 0, 1)
	local heavy = math.clamp(parts[1].Size.Magnitude / 12, 1, 3)
	local wild = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
	Debris.throw(parts, speed + (if out.Magnitude > 1 then out.Unit else Vector3.zero) * push / heavy + Vector3.new(0, push / heavy, 0), wild * (9 / heavy ^ 2), life)
end

RunService.Heartbeat:Connect(function(dt)
	for i = #groups, 1, -1 do
		step(groups[i], math.min(dt, 0.05))
		if groups[i].age > groups[i].life + groups[i].sink then
			drop(i)
		end
	end
end)

return Debris
