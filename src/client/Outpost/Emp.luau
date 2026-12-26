--!strict
-- The EMP: what it looks like going off, and over whoever it froze. Layers: a flash, a thin shell and a ring that run out to its reach,
-- lightning that crawls over the ground and jumps to those it caught, violet vapour, and the last sparks on the ground.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lightning = require(script.Parent:WaitForChild("Lightning"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local smooth = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("Cine")).smooth

local Emp = {}
local V, curve = Vector3.new, Sheets.curve
local VIOLET, WHITE = Color3.fromRGB(150, 105, 255), Color3.fromRGB(240, 236, 255)
local BOLTS, CAUGHT, FROZEN = 7, 5, 6 -- over the ground; to enemies; how many frozen ones have moving arcs at once
local JUMP = 0.045 -- seconds between two shapes of a bolt
local OUT = 0.3 -- seconds until it has reached everything

local ground = RaycastParams.new()
ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
local function onGround(at: Vector3): Vector3
	local hit = Workspace:Raycast(at + V(0, 6, 0), V(0, -14, 0), ground)
	return (if hit then hit.Position else at) + V(0, 0.35, 0)
end

local function ghost(name: string, at: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Parent = name, Vector3.one, at, 1, true, false, false, false, false, Workspace
	return p
end

function Emp.burst(at: Vector3, reach: number)
	local touch, calm = UserInputService.PreferredInput == Enum.PreferredInput.Touch, GuiService.ReducedMotionEnabled
	local spot = ghost("EmpBurst", at + V(0, 0.8, 0))
	local from = spot.Position
	local shell = Instance.new("Part")
	shell.Shape, shell.Material, shell.Color, shell.Anchored, shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.CastShadow = Enum.PartType.Ball, Enum.Material.ForceField, VIOLET, true, false, false, false, false
	shell.Position, shell.Parent = from, spot
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Shadows, light.Parent = VIOLET, math.clamp(reach * 2.6, 30, 60), false, spot
	local wave = Ring.new(spot, 0.32, VIOLET)

	Sheets.emitter(spot, Sheets.SPARK, {
		Lifetime = NumberRange.new(0.09), Size = NumberSequence.new(reach * 0.7, reach * 0.35), Speed = NumberRange.new(0), Color = ColorSequence.new(WHITE), LightEmission = 1, LightInfluence = 0, Brightness = 4, ZOffset = 2,
	}):Emit(2)
	Sheets.emitter(spot, Sheets.SPARK, {
		Lifetime = NumberRange.new(0.25, 0.7), Size = NumberSequence.new(0.7, 0), Squash = NumberSequence.new(2), Orientation = Enum.ParticleOrientation.VelocityParallel, Speed = NumberRange.new(18, 60), SpreadAngle = Vector2.new(80, 80),
		Drag = 2, Acceleration = V(0, -50, 0), Color = ColorSequence.new(WHITE, VIOLET), LightEmission = 1, LightInfluence = 0, Brightness = 2,
	}):Emit(if touch then 14 else 28)
	local vapour = Sheets.emitter(spot, Sheets.SMOKE_GLOW, {
		EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(10, 180), Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(reach * 1.4, reach * 2.6), Drag = 4, Acceleration = V(0, 3, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
		Size = curve({ 0, reach * 0.12, 0.3, reach * 0.34, 1, reach * 0.55 }), Color = ColorSequence.new(Color3.fromRGB(190, 150, 255), Color3.fromRGB(90, 60, 220)), LightEmission = 1, LightInfluence = 0, Brightness = 0.8, ZOffset = 1, Transparency = curve({ 0, 1, 0.1, 0.55, 0.4, 0.75, 1, 1 }),
	})
	vapour:Emit(if touch then 5 else 9)

	local bolts: { { bolt: Lightning.Bolt, to: Vector3, start: number, stop: number, rough: number } } = {}
	local turn = math.random() * 2 * math.pi
	for i = 1, if calm then 0 elseif touch then 4 else BOLTS do
		local a = turn + (i + 0.6 * math.random()) / BOLTS * 2 * math.pi * (if touch then BOLTS / 4 else 1)
		local far = reach * (0.65 + 0.3 * math.random())
		table.insert(bolts, { bolt = Lightning.new(spot, 6, 0.2, VIOLET), to = onGround(at + V(math.cos(a), 0, math.sin(a)) * far), start = 0.02, stop = 0.3 + 0.25 * math.random(), rough = 1.3 })
	end
	task.delay(0.1, function() -- the server has told us by now who stands still
		for _, name in { "ActiveRobots", "EnemyArmor" } do
			local folder = Workspace:FindFirstChild(name)
			for _, model in if folder then folder:GetChildren() else {} do
				if #bolts < BOLTS + CAUGHT and spot.Parent and model:IsA("Model") and model:GetAttribute("Stunned") and (model:GetPivot().Position - at).Magnitude < reach + 6 then
					table.insert(bolts, { bolt = Lightning.new(spot, 5, 0.26, VIOLET), to = model:GetPivot().Position + V(0, 1, 0), start = 0.1, stop = 0.55, rough = 1 })
				end
			end
		end
	end)

	SoundRecipes.play("EmpBurst", spot)
	jolt(0.5, at, 60)
	local born, jump = os.clock(), 0
	local loop
	loop = RunService.PreRender:Connect(function()
		local t = os.clock() - born
		local u = 1 - (1 - math.min(t / OUT, 1)) ^ 2
		shell.Size, shell.Transparency = Vector3.one * 2 * math.max(0.5, reach * u), 0.45 + 0.55 * smooth(0.1, 0.4, t)
		light.Brightness = 6 * math.exp(-t * 5) * (if t > 0.08 and not calm then 0.7 + 0.3 * math.random() else 1)
		wave.move(math.max(0.5, reach * u))
		wave.fade(0.75 * (1 - smooth(0.2, 0.6, t)))
		if t >= jump then
			jump = t + JUMP
			for _, b in bolts do
				local alive = t >= b.start and t < b.stop
				if alive then
					b.bolt.strike(from, from:Lerp(b.to, math.min(1, (t - b.start) / 0.12)), b.rough)
				end
				b.bolt.show(if alive then (1 - 0.6 * smooth(b.start, b.stop, t)) * (if math.random() < 0.8 then 1 else 0.25) else 0)
			end
		end
		if t > 1.6 then
			loop:Disconnect()
			spot:Destroy()
		end
	end)
end

-- ===== who stands frozen: arcs that run over the armour until it is over
type Frozen = { spot: Part, body: BasePart, half: Vector3, bolts: { Lightning.Bolt } }
local frozen: { [Instance]: Frozen } = {}
local count, again = 0, 0

local function thaw(model: Instance)
	local f = frozen[model]
	if f then
		frozen[model] = nil
		count -= 1
		f.spot:Destroy()
	end
end

local function freeze(model: Instance)
	thaw(model)
	local tank = model:FindFirstChild("Body")
	local body = tank or model:FindFirstChild("UpperTorso")
	if not model:GetAttribute("Stunned") or not body or not body:IsA("BasePart") then
		return
	end
	local spot = ghost("EmpFrozen", body.Position)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = VIOLET, if tank then 22 else 11, 2.5, false, spot
	Sheets.emitter(spot, Sheets.SPARK, {
		Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(5, 14), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -30, 0), Size = NumberSequence.new(if tank then 0.5 else 0.28, 0), Squash = NumberSequence.new(1.5), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Color = ColorSequence.new(WHITE, VIOLET), LightEmission = 1, LightInfluence = 0, Brightness = 2,
	}).Rate = if tank then 26 else 10
	local bolts = {}
	for i = 1, if count >= FROZEN or GuiService.ReducedMotionEnabled then 0 elseif tank then 4 else 2 do
		bolts[i] = Lightning.new(spot, 6, if tank then 0.09 else 0.035, VIOLET)
	end
	count += 1
	frozen[model] = { spot = spot, body = body, half = if tank then body.Size / 2 else V(1.4, 2.9, 1), bolts = bolts }
end

RunService.PreRender:Connect(function()
	if os.clock() < again then
		return
	end
	again = os.clock() + 0.07
	for model, f in frozen do
		if not f.body:IsDescendantOf(Workspace) then
			thaw(model)
			continue
		end
		f.spot.Position = f.body.Position
		local function over(): Vector3 -- somewhere on his outside
			local d = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			return (f.body.CFrame * CFrame.new(d * f.half * 1.15)).Position
		end
		for _, bolt in f.bolts do
			bolt.show(if math.random() < 0.7 then 1 else 0)
			bolt.strike(over(), over(), f.half.X * 0.28)
		end
	end
end)

function Emp.watch(model: Instance)
	model:GetAttributeChangedSignal("Stunned"):Connect(function()
		freeze(model)
	end)
	model.Destroying:Once(function()
		thaw(model)
	end)
	freeze(model)
end

return Emp
