--!strict
-- Draws the enemy's dropship for every model in Workspace.EnemyAir (server/Dropships): the flight from DropshipRules, ramps, lift
-- engines, the dust under it, its light and its noise; its roof guns, their red line and the dust where they hit. Shot down: an engine comes off, it falls (three ways, DropshipRules.way) and breaks up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("DropshipRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local blast = require(script.Parent:WaitForChild("Blast"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local Burning = require(script.Parent:WaitForChild("Burning"))
local Domes = require(ReplicatedStorage.Shared:WaitForChild("Domes"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Dropship")
local state = ReplicatedStorage:WaitForChild("GameState")

local turn = CFrame.Angles
local HALF = turn(0, math.pi, 0)
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local WASH_FROM = 34 -- studs up: lower than this it stirs the ground
local WRECK, BURNS = 20, 15 -- seconds its pieces lie there, and the fire among them
local ENGINE = Vector3.new(10.9, 6.4, 10.4) -- the one that goes first; it rolls over to that side
local RED = Color3.fromRGB(255, 46, 30)
local HULL = { Bay = true, Cockpit = true, Aft = true } -- what a bolt stops at

local BREAKS: { [string]: { { string } } } = { Spin = { { "Cockpit", "Glass" }, { "Aft", "Bay", "Ramp" } }, Tail = { { "Bay", "Cockpit", "Glass", "Ramp" } } } -- on its belly it breaks in two; on its tail it loses that, and the rest falls flat

local flashes: { [Instance]: () -> () } = {} -- a ship -> the flash of its gun

-- Where every piece hangs, from the export (Dropship_v01).
local HANG: { { any } } = { { "Bay", CFrame.identity }, { "Cockpit", CFrame.identity }, { "Aft", CFrame.identity }, { "Glass", CFrame.identity } }
for _, at in Rules.PODS do
	table.insert(HANG, { "Pod", at })
end
for _, z in { 13, -13.2 } do
	table.insert(HANG, { "Lift", CFrame.new(-6.6, 1.5, z) * turn(0, 0, math.rad(-32)) })
	table.insert(HANG, { "Lift", HALF * CFrame.new(-6.6, 1.5, -z) * turn(0, 0, math.rad(-32)) })
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

local mark = require(script.Parent:WaitForChild("InterceptMarker"))
local function fly(folder: Instance)
	local field, flight, born = Rules.read(folder)
	if not field then
		return
	end
	local ground, tour = field, flight.tour
	local model = Instance.new("Model")
	model.Name = "DropshipLook"
	local parts, hangs, ramps, guns = {} :: { BasePart }, {} :: { CFrame }, {} :: { { any } }, {} :: { { any } }
	local pieces, called = {} :: { { number } }, {} :: { string } -- what comes apart, and its names
	local function add(name: string, at: CFrame): { number }
		local mine = {}
		for _, piece in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(piece)
			if src and src:IsA("BasePart") then
				local p = src:Clone()
				still(p)
				p.CanQuery = HULL[piece] == true
				p.CastShadow = not piece:find("Glow")
				p:SetAttribute("NoMotionBlur", piece:find("Glow") ~= nil) -- small lights would break up into dots
				p.Parent = model
				table.insert(parts, p)
				hangs[#parts] = at * src.PivotOffset:Inverse()
				table.insert(mine, #parts)
			end
		end
		table.insert(pieces, mine)
		table.insert(called, name)
		return mine
	end
	for _, h in HANG do
		add(h[1], h[2])
	end
	for _, side in { CFrame.identity, HALF } do
		table.insert(ramps, { add("Ramp", CFrame.identity), side * CFrame.new(-Rules.HINGE.X, Rules.HINGE.Y, 0), (kit :: any).Ramp.PivotOffset:Inverse() })
	end
	for i in Rules.GUNS do
		table.insert(guns, { add("Gun", CFrame.identity), (kit :: any).Gun.PivotOffset:Inverse(), if i == 1 then 0 else math.pi, 0 }) -- parts, how they hang, turn, tilt
	end

	-- its lamp, the red light in the bay, and dust that runs out from under it
	local heart = Instance.new("Part")
	heart.Name, heart.Size, heart.Transparency, heart.CastShadow = "Heart", Vector3.one, 1, false
	still(heart)
	heart.Parent = model
	mark(folder, heart, 10)
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Angle, lamp.Range, lamp.Brightness, lamp.Color, lamp.Shadows = Enum.NormalId.Bottom, 100, 60, 0, Color3.fromRGB(255, 196, 170), #(folder.Parent :: Instance):GetChildren() == 1 -- one of them throws shadows
	lamp.Parent = heart
	local inside = Instance.new("PointLight")
	inside.Range, inside.Brightness, inside.Color = 18, 1.6, Color3.fromRGB(255, 58, 40)
	inside.Parent = heart
	local muzzle, there, line = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam") -- of the gun that fires; OutpostSound's bolts start there
	muzzle.Name, muzzle.Parent, there.Parent = "Muzzle", heart, heart
	line.Attachment0, line.Attachment1, line.FaceCamera, line.Width0, line.Width1, line.LightEmission, line.LightInfluence = muzzle, there, true, 0.16, 0.3, 1, 0
	line.Color, line.Enabled, line.Parent = ColorSequence.new(RED), false, heart
	local shine = Instance.new("PointLight")
	shine.Color, shine.Range, shine.Brightness, shine.Parent = RED, 26, 0, muzzle
	local spark = Instance.new("ParticleEmitter")
	spark.Texture, spark.Rate, spark.Lifetime, spark.Speed, spark.LightEmission, spark.LightInfluence = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.05, 0.11), NumberRange.new(0, 6), 1, 0
	spark.Size, spark.Color, spark.Rotation, spark.Parent = NumberSequence.new(4.5, 1), ColorSequence.new(Color3.fromRGB(255, 190, 150), RED), NumberRange.new(0, 360), muzzle
	flashes[folder] = function()
		shine.Brightness = 9
		spark:Emit(3)
	end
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
	local flame, smoke = Burning.emitters(burn, 5)
	model.Parent = folder -- so the flash of a hit finds it

	local drive = SoundRecipes.play("DropshipDrive", heart, 1, 3)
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
			Debris.scatter(mine, from, speed, push, life)
		end
	end

	local lost = false -- the engine
	-- These stay together, the rest goes its own way. from: the middle of the bang.
	local function part(names: { string }, from: Vector3, push: number)
		local whole = {}
		for _, name in names do
			for i, piece in pieces do
				if called[i] == name then
					table.move(piece, 1, #piece, #whole + 1, whole)
				end
			end
		end
		throw(whole, from, Vector3.zero, push, WRECK + 3)
	end
	local function crash(at: Vector3, way: string)
		for _, names in BREAKS[way] or {} do
			part(names, at, 34)
		end
		for _, piece in pieces do
			throw(piece, at, Vector3.zero, 26 + 10 * math.random(), WRECK + 3 * math.random())
		end
		blast(at, Rules.CRASH, false, true, "Fuel")
		SoundRecipes.play(`DropshipCrash{way}`, at)
		jolt(1.7, at, 260)
		for i = 1, 3 do -- and again, from inside the wreck
			task.delay(0.25 * i + 0.2 * math.random(), blast, at + Vector3.new(math.random(-9, 9), 2, math.random(-9, 9)), 9, false, true)
		end
		for i = 1, 3 do
			Burning.leave(at + CFrame.Angles(0, i * 2.1, 0).LookVector * 7, if i == 1 then 9 else 6, BURNS + i, i == 1)
		end
	end

	local t = Workspace:GetServerTimeNow() - born
	folder:GetAttributeChangedSignal("Fires"):Connect(function()
		SoundRecipes.play("DropshipAim", heart)
	end)
	local whole = (folder:GetAttribute("Health") or 1) :: number -- at its last groan
	folder:GetAttributeChangedSignal("Health"):Connect(function()
		local health = (folder:GetAttribute("Health") or 1) :: number
		if whole - health >= 0.2 and not folder:GetAttribute("Down") then
			whole = health
			SoundRecipes.play("DropshipHurt", heart)
		end
	end)
	folder:GetAttributeChangedSignal("Born"):Connect(function() -- a pause is over
		born = folder:GetAttribute("Born") :: number
	end)
	local places = table.create(#parts, CFrame.identity)
	local landed = field * Rules.at(Rules.LANDED, flight)
	local bunks: { [BasePart]: CFrame } = {} -- its troopers, from the ship: the server has them where they will be when it is down
	local touched = false
	local step
	step = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			born += dt
		end
		t = Workspace:GetServerTimeNow() - born
		local down, fall, spot = folder:GetAttribute("Down") :: number?, folder:GetAttribute("Fall") :: number, folder:GetAttribute("Spot") :: Vector3
		local way = folder:GetAttribute("Way") :: string
		if down and way == "Tail" and t >= down + fall and not touched then -- its tail folds under it
			touched = true
			local tail = parts[pieces[3][1]].Position * Vector3.new(1, 0, 1) + Vector3.new(0, spot.Y, 0)
			part({ "Aft" }, tail, 20)
			blast(tail, 13, false, true, "Ground")
			SoundRecipes.play("DropshipTail", tail)
			jolt(1.1, tail, 200)
		end
		if down and t >= down + Rules.ends(fall, way) then
			step:Disconnect()
			SoundRecipes.fade(drive, 0.2)
			crash(spot, way)
			model:Destroy()
			return
		end
		local ship = ground * (if down then Rules.falling(down, math.max(t - down, 0), fall, field:PointToObjectSpace(spot), flight, way) else Rules.at(t, flight))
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
		local fires, aim = folder:GetAttribute("Fires") :: number?, folder:GetAttribute("Aim") :: Vector3?
		local early = if fires and aim and not down then t - fires else 99 -- seconds since the first bolt of a burst
		local at = if early < Rules.BURST * Rules.BEAT + 0.2 and aim then Rules.row(ship.Position, aim, 1 + math.max(early, 0) / Rules.BEAT) else nil
		local over = tour and t > Rules.LEAVES + Rules.JOIN / 2 -- the beachhead is off its side
		for i, g in guns do
			local yaw, tilt = 0, 0
			if at and folder:GetAttribute("Gun") == i then
				yaw, tilt = Rules.aim(ship, i, at)
			elseif over and tour then
				yaw, tilt = (if flight.mirror then 1 else -1) * tour.side * math.pi / 2 + 0.35 * math.sin(t * 0.7 + i * 2), -0.1
			else -- they look about
				yaw = (if i == 1 then 0 else math.pi) + 0.7 * math.sin(t * 0.5 + i * 2)
			end
			local swift = 1 - math.exp(-9 * dt)
			g[3] += ((yaw - g[3] + math.pi) % (2 * math.pi) - math.pi) * swift
			g[4] += (math.max(tilt, -Rules.DIP) - g[4]) * swift
			for _, k in g[1] do
				places[k] = Rules.gun(ship, i, g[3], g[4]) * g[2]
			end
		end
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		for _, robot in folder:GetChildren() do
			local root = if robot:IsA("Model") and robot:GetAttribute("Riding") then robot.PrimaryPart else nil
			if root then
				bunks[root] = bunks[root] or landed:ToObjectSpace(root.CFrame)
				root.CFrame = ship * bunks[root]
			end
		end
		heart.CFrame = ship * CFrame.new(0, 5, 0)
		burn.CFrame = CFrame.new(ship * ENGINE)
		shine.Brightness *= math.exp(-28 * dt)
		line.Enabled = at ~= nil and early < 0
		if at then
			local i = folder:GetAttribute("Gun") :: number
			muzzle.WorldPosition, there.WorldPosition = Rules.muzzle(ship, i, guns[i][3], guns[i][4]), at
		end
		local health = folder:GetAttribute("Health") :: number? or 1
		smoke.Rate, flame.Rate = if down then 46 elseif health < 1 then 20 else 0, if down then 40 elseif health < 0.6 then 14 else 0
		if down and not lost then
			lost = true
			for _, piece in pieces do -- the engine that was hit goes its own way
				if (parts[piece[1]].Position - ship * ENGINE).Magnitude < 1.5 then
					throw(piece, ship.Position, field:VectorToWorldSpace(Rules.speed(down, flight)) * 0.6, 22, 9)
				end
			end
			blast(ship * ENGINE, 12, false, true)
			SoundRecipes.play("DropshipHit", heart)
			SoundRecipes.play(`DropshipFalling{way}`, heart)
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
		once("brake", "DropshipBrake", Rules.IN - 0.3, t)
		once("alarm", "DropshipAlarm", Rules.OPENS - 1.6, t)
		once("open", "DropshipOpen", Rules.OPENS, t)
		once("shut", "DropshipShut", Rules.LEAVES - 1.2, t)
		once("lift", "DropshipLift", Rules.LEAVES + 0.2, t)
		once("away", "DropshipPass", Rules.LEAVES + 0.5, t)
		if tour then
			once("gone", "DropshipPass", Rules.total(flight) - Rules.EXIT, t)
		end
	end)
	folder.Destroying:Once(function()
		step:Disconnect()
		flashes[folder] = nil
		SoundRecipes.fade(drive, 0.6)
	end)
end

-- Dirt thrown up where its bolts land. One emitter for all of them: they come one at a time.
local dirt = Instance.new("Part")
dirt.Name, dirt.Size, dirt.Transparency, dirt.CastShadow = "Dirt", Vector3.new(1.5, 0.2, 1.5), 1, false
still(dirt)
dirt.Parent = Workspace
local puff = Instance.new("ParticleEmitter")
puff.Texture, puff.Rate, puff.Lifetime, puff.Speed, puff.SpreadAngle, puff.Acceleration, puff.Drag = PUFF, 0, NumberRange.new(0.6, 1.4), NumberRange.new(14, 30), Vector2.new(22, 22), Vector3.new(0, -26, 0), 1.5
puff.Size, puff.Rotation, puff.RotSpeed = NumberSequence.new(2, 8), NumberRange.new(0, 360), NumberRange.new(-60, 60)
puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.4, 0.62), NumberSequenceKeypoint.new(1, 1) })
puff.Color, puff.LightInfluence, puff.Parent = ColorSequence.new(Color3.fromRGB(112, 92, 78)), 0.12, dirt -- hardly lit: at dusk it would be black, and pink beside the bolts
local grit = Instance.new("ParticleEmitter") -- and hot sparks in it
grit.Texture, grit.Rate, grit.Lifetime, grit.Speed, grit.SpreadAngle, grit.Acceleration = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.2, 0.45), NumberRange.new(16, 38), Vector2.new(48, 48), Vector3.new(0, -70, 0)
grit.Size, grit.Squash, grit.Orientation = NumberSequence.new(0.8, 0), NumberSequence.new(1.8), Enum.ParticleOrientation.VelocityParallel
grit.Color, grit.LightEmission, grit.LightInfluence, grit.Parent = ColorSequence.new(Color3.fromRGB(255, 200, 160), RED), 1, 0, dirt
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter: any, from: Vector3, velocity: Vector3)
	local flash = if typeof(shooter) == "Instance" then flashes[shooter] else nil
	if not flash then
		return
	end
	flash()
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { shooter.Parent }
	local hit = Workspace:Raycast(from, velocity.Unit * Rules.REACH, params)
	if hit and not Domes.stop(from, hit.Position) and hit.Instance:IsA("Terrain") then
		task.delay(hit.Distance / velocity.Magnitude, function()
			dirt.CFrame = CFrame.new(hit.Position, hit.Position + hit.Normal) * turn(-math.pi / 2, 0, 0)
			puff:Emit(8)
			grit:Emit(7)
		end)
	end
end)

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
