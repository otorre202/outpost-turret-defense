--!strict
-- Draws the enemy's dropship for every model in Workspace.EnemyAir (server/Dropships): the flight from DropshipRules, ramps, lift
-- engines, the dust under it, its light and its noise. Shot down: an engine comes off, it rolls over and falls, and breaks up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("DropshipRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local blast = require(script.Parent:WaitForChild("Blast"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Dropship")
local state = ReplicatedStorage:WaitForChild("GameState")

local turn = CFrame.Angles
local HALF = turn(0, math.pi, 0)
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local FLAME = "rbxasset://textures/particles/fire_main.dds"
local WASH_FROM = 34 -- studs up: lower than this it stirs the ground
local WRECK, BURNS = 20, 15 -- seconds its pieces lie there, and the fire among them
local ENGINE = Vector3.new(10.9, 6.4, 10.4) -- the one that goes first; it rolls over to that side
local HULL = { Bay = true, Cockpit = true, Aft = true } -- what a bolt stops at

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

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end
-- size: studs across the fire.
local function burning(parent: Instance, size: number): (ParticleEmitter, ParticleEmitter)
	return emitter(parent, FLAME, {
		Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(size, size * 2), SpreadAngle = Vector2.new(18, 18), Rotation = NumberRange.new(-25, 25), RotSpeed = NumberRange.new(-30, 30),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.7), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, size * 0.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 96), Color3.fromRGB(226, 74, 20)), LightEmission = 1, LightInfluence = 0, Brightness = 3,
	}), emitter(parent, PUFF, {
		Lifetime = NumberRange.new(1.8, 3.4), Speed = NumberRange.new(size, size * 1.8), SpreadAngle = Vector2.new(16, 16), Acceleration = Vector3.new(2, 3, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
		Size = NumberSequence.new(size * 0.8, size * 3), Color = ColorSequence.new(Color3.fromRGB(34, 32, 34)), LightInfluence = 0.8,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) }),
	})
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

local function fly(folder: Instance)
	local field, born = folder:GetAttribute("Field"), folder:GetAttribute("Born")
	if typeof(field) ~= "Vector3" or typeof(born) ~= "number" then
		return
	end
	local ground = CFrame.new(field)
	local model = Instance.new("Model")
	model.Name = "DropshipLook"
	local parts, hangs, ramps, guns = {} :: { BasePart }, {} :: { CFrame }, {} :: { { any } }, {} :: { { any } }
	local pieces = {} :: { { number } } -- what comes apart, and what stays together
	local function add(name: string, at: CFrame): { number }
		local mine = {}
		for _, piece in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(piece)
			if src and src:IsA("BasePart") then
				local p = src:Clone()
				still(p)
				p.CanQuery = HULL[piece] == true
				p.CastShadow = not piece:find("Glow")
				p.Parent = model
				table.insert(parts, p)
				hangs[#parts] = at * src.PivotOffset:Inverse()
				table.insert(mine, #parts)
			end
		end
		table.insert(pieces, mine)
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
	local burn = Instance.new("Part")
	burn.Name, burn.Size, burn.Transparency, burn.CastShadow = "Burn", Vector3.new(3, 1, 3), 1, false
	still(burn)
	burn.Parent = model
	local flame, smoke = burning(burn, 5)
	model.Parent = folder -- so the flash of a hit finds it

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

	-- A piece on its own: thrown out from `from`, with what the ship was doing.
	local function throw(piece: { number }, from: Vector3, speed: Vector3, push: number, life: number)
		local mine = {}
		for _, i in piece do
			local p = parts[i]
			local loose = p:Clone()
			loose.CanQuery = false
			if p.Name:find("Glow") then -- no power
				loose.Material, loose.Color = Enum.Material.Metal, Color3.fromRGB(46, 14, 12)
			end
			table.insert(mine, loose)
			p.Transparency = 1
			if p.CanQuery then
				p.CanQuery = false
			end
			for _, look in p:GetChildren() do -- a painted part hides only with its paint gone
				look:Destroy()
			end
		end
		local main = mine[1]
		if main and main.Transparency < 1 then
			local out = (main.Position - from) * Vector3.new(1, 0, 1)
			local heavy = math.clamp(main.Size.Magnitude / 12, 1, 3)
			local wild = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			Debris.throw(mine, speed + (if out.Magnitude > 1 then out.Unit else Vector3.zero) * push / heavy + Vector3.new(0, push / heavy, 0), wild * (9 / heavy ^ 2), life)
		end
	end

	local lost = false -- the engine
	local function crash(at: Vector3)
		for _, piece in pieces do
			throw(piece, at, Vector3.zero, 26 + 10 * math.random(), WRECK + 3 * math.random())
		end
		blast(at, Rules.CRASH, false, true)
		SoundRecipes.play("DropshipCrash", at)
		jolt(1.7, at, 260)
		for i = 1, 3 do -- and again, from inside the wreck
			task.delay(0.25 * i + 0.2 * math.random(), blast, at + Vector3.new(math.random(-9, 9), 2, math.random(-9, 9)), 9, false, true)
		end
		for i = 1, 3 do
			local fire = burn:Clone()
			fire:ClearAllChildren()
			fire.Size, fire.CFrame, fire.Parent = Vector3.new(7, 1, 7), CFrame.new(at + CFrame.Angles(0, i * 2.1, 0).LookVector * 7), Workspace
			local f, s = burning(fire, if i == 1 then 9 else 6)
			f.Rate, s.Rate = 14, 9
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness, glow.Parent = Color3.fromRGB(255, 140, 60), 30, 3, fire
			task.delay(BURNS + i, function()
				f.Rate, s.Rate, glow.Enabled = 0, 0, false
			end)
			game:GetService("Debris"):AddItem(fire, BURNS + i + 4)
		end
	end

	local t = Workspace:GetServerTimeNow() - born
	folder:GetAttributeChangedSignal("Born"):Connect(function() -- a pause is over
		born = folder:GetAttribute("Born") :: number
	end)
	local places = table.create(#parts, CFrame.identity)
	local step
	step = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			born += dt
		end
		t = Workspace:GetServerTimeNow() - born
		local down, fall, spot = folder:GetAttribute("Down") :: number?, folder:GetAttribute("Fall") :: number, folder:GetAttribute("Spot") :: Vector3
		if down and t >= down + fall then
			step:Disconnect()
			SoundRecipes.fade(drive, 0.2)
			crash(spot)
			model:Destroy()
			return
		end
		local ship = ground * (if down then Rules.falling(down, math.max(t - down, 0), fall, spot - field) else Rules.at(t))
		local up = ship.Position.Y - field.Y
		if up < 3 and not down then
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
		burn.CFrame = CFrame.new(ship * ENGINE)
		local health = folder:GetAttribute("Health") :: number? or 1
		smoke.Rate, flame.Rate = if down then 46 elseif health < 1 then 20 else 0, if down then 40 elseif health < 0.6 then 14 else 0
		if down and not lost then
			lost = true
			for _, piece in pieces do -- the engine that was hit goes its own way
				if (parts[piece[1]].Position - ship * ENGINE).Magnitude < 1.5 then
					throw(piece, ship.Position, Rules.speed(down) * 0.6, 22, 9)
				end
			end
			blast(ship * ENGINE, 12, false, true)
			SoundRecipes.play("DropshipHit", heart)
			jolt(0.7, ship.Position, 200)
		end
		local low = math.clamp(1 - up / WASH_FROM, 0, 1)
		wash.Rate = 60 * low
		lamp.Brightness = 5 * math.clamp(1.6 - up / 60, 0, 1)
		jolt(0.16 * low + 0.05, ship.Position, 130)
		if down then
			lamp.Brightness = 0
			return
		end
		once("over", "DropshipPass", Rules.IN * 0.3, t)
		once("open", "DropshipRamp", Rules.LANDED - 1.2, t)
		once("shut", "DropshipRamp", Rules.LEAVES - 1.2, t)
		once("away", "DropshipPass", Rules.LEAVES + 0.5, t)
	end)
	folder.Destroying:Once(function()
		step:Disconnect()
		SoundRecipes.fade(drive, 0.6)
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
