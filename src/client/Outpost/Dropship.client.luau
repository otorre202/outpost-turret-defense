--!strict
-- Draws the enemy's dropship for every folder in Workspace.EnemyAir (server/Dropships): the flight from DropshipRules, ramps, lift
-- engines, the dust under it, its light and its noise.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("DropshipRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Dropship")
local state = ReplicatedStorage:WaitForChild("GameState")

local turn = CFrame.Angles
local HALF = turn(0, math.pi, 0)
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local WASH_FROM = 34 -- studs up: lower than this it stirs the ground

-- Where every piece hangs, from the export (Dropship_v01).
local HANG: { { any } } = { { "Bay", CFrame.identity }, { "Cockpit", CFrame.identity }, { "Aft", CFrame.identity }, { "Glass", CFrame.identity } }
for _, z in { 10.4, -10.5 } do
	table.insert(HANG, { "Pod", CFrame.new(-10.9, 6.4, z) })
	table.insert(HANG, { "Pod", HALF * CFrame.new(-10.9, 6.4, -z) })
end
for _, z in { 13, -13.2 } do
	table.insert(HANG, { "Lift", CFrame.new(-6.6, 1.5, z) * turn(0, 0, math.rad(-32)) })
	table.insert(HANG, { "Lift", HALF * CFrame.new(-6.6, 1.5, -z) * turn(0, 0, math.rad(-32)) })
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

local function fly(folder: Instance)
	local field, clock = folder:GetAttribute("Field"), folder:GetAttribute("Clock")
	if typeof(field) ~= "Vector3" or typeof(clock) ~= "number" then
		return
	end
	local ground = CFrame.new(field)
	local model = Instance.new("Model")
	model.Name = "DropshipLook"
	local parts, hangs, ramps, guns = {} :: { BasePart }, {} :: { CFrame }, {} :: { { any } }, {} :: { { any } }
	local function add(name: string, at: CFrame): { number }
		local mine = {}
		for _, piece in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(piece)
			if src and src:IsA("BasePart") then
				local p = src:Clone()
				still(p)
				p.CastShadow = not piece:find("Glow")
				p.Parent = model
				table.insert(parts, p)
				hangs[#parts] = at * src.PivotOffset:Inverse()
				table.insert(mine, #parts)
			end
		end
		return mine
	end
	for _, h in HANG do
		add(h[1], h[2])
	end
	for _, side in { CFrame.identity, HALF } do
		table.insert(ramps, { add("Ramp", CFrame.identity), side * CFrame.new(-Rules.HINGE.X, Rules.HINGE.Y, 0), (kit :: any).Ramp.PivotOffset:Inverse() })
	end
	for i, z in { -9.3, 9.3 } do
		table.insert(guns, { add("Gun", CFrame.identity), CFrame.new(0, 12.95, z), (kit :: any).Gun.PivotOffset:Inverse(), i })
	end

	-- its lamp, the red light in the bay, and dust that runs out from under it
	local heart = Instance.new("Part")
	heart.Name, heart.Size, heart.Transparency, heart.CastShadow = "Heart", Vector3.one, 1, false
	still(heart)
	heart.Parent = model
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Angle, lamp.Range, lamp.Brightness, lamp.Color, lamp.Shadows = Enum.NormalId.Bottom, 100, 60, 0, Color3.fromRGB(255, 196, 170), true
	lamp.Parent = heart
	local inside = Instance.new("PointLight")
	inside.Range, inside.Brightness, inside.Color = 18, 1.6, Color3.fromRGB(255, 58, 40)
	inside.Parent = heart
	local floor = Instance.new("Part")
	floor.Name, floor.Size, floor.Transparency, floor.CastShadow, floor.CFrame = "Wash", Vector3.new(26, 1, 40), 1, false, ground + Vector3.new(0, 1, 0)
	still(floor)
	floor.Parent = model
	local wash = Instance.new("ParticleEmitter")
	wash.Texture, wash.Rate, wash.Lifetime, wash.Speed = PUFF, 0, NumberRange.new(1.1, 2), NumberRange.new(22, 38)
	wash.EmissionDirection, wash.SpreadAngle, wash.Drag, wash.Acceleration = Enum.NormalId.Right, Vector2.new(6, 180), 1.6, Vector3.new(0, 3, 0)
	wash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 13) })
	wash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.62), NumberSequenceKeypoint.new(1, 1) })
	wash.Color, wash.LightInfluence, wash.Rotation, wash.RotSpeed = ColorSequence.new(Color3.fromRGB(150, 122, 100)), 1, NumberRange.new(0, 360), NumberRange.new(-40, 40)
	wash.Parent = floor
	model.Parent = Workspace

	local drive = SoundRecipes.play("DropshipDrive", heart, 1, 3)
	for _, p in drive.players do
		p.Looping = true
	end
	local played: { [string]: boolean } = {}
	local function once(name: string, recipe: string, when: number, t: number)
		if t >= when and not played[name] then
			played[name] = true
			if t < when + 1 then -- not for somebody who joined after it
				SoundRecipes.play(recipe, heart)
			end
		end
	end

	local t = clock
	local places = table.create(#parts, CFrame.identity)
	local step = RunService.PreRender:Connect(function(dt)
		if not state:GetAttribute("Paused") then
			t += dt
		end
		local told = folder:GetAttribute("Clock") :: number
		if math.abs(told + 0.25 - t) > 0.8 then -- the server's word goes, but only when we are well off it
			t = told
		end
		local ship = ground * Rules.at(t)
		local up = ship.Position.Y - field.Y
		if up < 3 then
			ship *= CFrame.new(0, 0.18 * math.sin(t * 2.1), 0) * turn(math.rad(0.5 * math.sin(t * 1.3)), 0, math.rad(0.7 * math.sin(t * 1.7)))
		end
		for i, at in hangs do
			places[i] = ship * at
		end
		local ramp = math.rad(Rules.ramp(t))
		for _, r in ramps do
			for _, i in r[1] do
				places[i] = ship * r[2] * turn(0, 0, ramp) * r[3]
			end
		end
		for _, g in guns do -- they look about
			for _, i in g[1] do
				places[i] = ship * g[2] * turn(0, (if g[4] == 1 then 0 else math.pi) + 0.7 * math.sin(t * 0.5 + g[4] * 2), 0) * g[3]
			end
		end
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		heart.CFrame = ship * CFrame.new(0, 5, 0)
		local low = math.clamp(1 - up / WASH_FROM, 0, 1)
		wash.Rate = 60 * low
		lamp.Brightness = 5 * math.clamp(1.6 - up / 60, 0, 1)
		jolt(0.16 * low + 0.05, ship.Position, 130)
		once("over", "DropshipPass", Rules.IN * 0.3, t)
		once("open", "DropshipRamp", Rules.LANDED - 1.2, t)
		once("shut", "DropshipRamp", Rules.LEAVES - 1.2, t)
		once("away", "DropshipPass", Rules.LEAVES + 0.5, t)
	end)
	folder.Destroying:Once(function()
		step:Disconnect()
		SoundRecipes.fade(drive, 0.6)
		model:Destroy()
	end)
end

local function watch(air: Instance)
	for _, folder in air:GetChildren() do
		task.spawn(fly, folder)
	end
	air.ChildAdded:Connect(fly)
end
local air = Workspace:FindFirstChild("EnemyAir")
if air then
	watch(air)
end
Workspace.ChildAdded:Connect(function(child)
	if child.Name == "EnemyAir" then
		watch(child)
	end
end)
