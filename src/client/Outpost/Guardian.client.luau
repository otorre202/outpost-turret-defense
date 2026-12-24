--!strict
-- Draws our Guardians for every model in Workspace.FriendlyAir (server/Guardians): the flight from AirRules, engines that swing down to
-- hover and back to fly, spinning guns, a top turret that looks about, and the missiles that leave its rails. Hurt, an engine smokes and
-- burns; shot down, it rolls over, falls and breaks up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("AirRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local DropshipRules = require(Shared.Rules:WaitForChild("DropshipRules"))
local Burning = require(script.Parent:WaitForChild("Burning"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local blast = require(script.Parent:WaitForChild("Blast"))
local missile = require(script.Parent:WaitForChild("Missile"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Guardian")
local state = ReplicatedStorage:WaitForChild("GameState")

local V, turn = Vector3.new, CFrame.Angles
local CYAN, PALE = Color3.fromRGB(70, 225, 255), Color3.fromRGB(210, 248, 255)
local FLY, HANG = math.rad(6), math.rad(68) -- how far its engines point down
local WRECK, BURNS = 14, 11 -- seconds its pieces lie there, and the fire among them
local PODS = { V(7, 4.48, 0), V(8.5, 4.22, 0) } -- the rocket pods, on the right

type Piece = { at: CFrame, parts: { BasePart }, rel: { CFrame } }
type Craft = { shot: () -> (), launch: (which: number, to: Vector3, time: number) -> (), stop: () -> () }
local crafts: { [Instance]: Craft } = {}

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

local function add(folder: Instance)
	local born, side, target = folder:GetAttribute("Born"), folder:GetAttribute("Side"), folder:WaitForChild("Target", 5)
	if typeof(born) ~= "number" or typeof(side) ~= "number" or not (target and target:IsA("ObjectValue")) or crafts[folder] then
		return
	end
	local look = Instance.new("Model")
	look.Name = "GuardianLook"
	local parts, places = {} :: { BasePart }, {} :: { CFrame }
	local function piece(name: string, at: CFrame): Piece
		local it: Piece = { at = at, parts = {}, rel = {} }
		for _, mesh in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(mesh)
			if src and src:IsA("BasePart") then
				local p = src:Clone()
				still(p)
				p.CastShadow, p.Parent = not mesh:find("Glow"), look
				table.insert(it.parts, p)
				table.insert(it.rel, src.PivotOffset:Inverse())
			end
		end
		return it
	end
	local body = { piece("Nose", CFrame.identity), piece("Glass", CFrame.identity), piece("Core", CFrame.identity), piece("Tail", CFrame.identity), piece("WingL", CFrame.new(-5.5, 6.1, 0)), piece("WingR", CFrame.new(5.5, 6.1, 0)) }
	for _, at in PODS do
		for _, s in { 1, -1 } do
			table.insert(body, piece("RocketPod", CFrame.new(at * V(s, 1, 1))))
		end
	end
	local rails = {}
	for i, at in Rules.RAILS do
		rails[i] = piece("Missile", CFrame.new(at.X, 4.21, 0))
	end
	local engines = { piece("Engine", CFrame.new(-4.05, 2.95, 2.6)), piece("Engine", CFrame.new(4.05, 2.95, 2.6)) }
	local barrels = { [-1] = piece("Barrels", CFrame.new(-2.3, 0.9, -14.2)), [1] = piece("Barrels", CFrame.new(2.3, 0.9, -14.2)) }
	local top = piece("Turret", CFrame.new(0, 9.3, 0))

	local heart = Instance.new("Part") -- carries its lights, its noise and its fire
	heart.Name, heart.Size, heart.Transparency, heart.CastShadow = "Heart", V(4, 1, 4), 1, false
	still(heart)
	heart.Parent = look
	local muzzle = Instance.new("Attachment") -- OutpostSound's bolts start here
	muzzle.Name, muzzle.Parent = "Muzzle", heart
	local shine, spark = Instance.new("PointLight"), Instance.new("ParticleEmitter")
	shine.Color, shine.Range, shine.Brightness, shine.Parent = CYAN, 24, 0, muzzle
	spark.Texture, spark.Rate, spark.Lifetime, spark.Speed, spark.LightEmission, spark.LightInfluence = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.04, 0.09), NumberRange.new(0, 5), 1, 0
	spark.Size, spark.Color, spark.Rotation, spark.Parent = NumberSequence.new(3.4, 0.8), ColorSequence.new(PALE, CYAN), NumberRange.new(0, 360), muzzle
	local under = Instance.new("PointLight")
	under.Color, under.Range, under.Brightness, under.Parent = CYAN, 22, 1.4, heart
	local plumes = {} :: { Attachment }
	for i = 1, 2 do -- the plasma out of an engine
		local jet, flame = Instance.new("Attachment"), Instance.new("ParticleEmitter")
		flame.Texture, flame.Rate, flame.Lifetime, flame.Speed, flame.SpreadAngle = "rbxasset://textures/particles/fire_main.dds", 70, NumberRange.new(0.1, 0.2), NumberRange.new(26, 34), Vector2.new(4, 4)
		flame.Size, flame.Rotation, flame.RotSpeed = NumberSequence.new(2.5, 0.7), NumberRange.new(0, 360), NumberRange.new(-200, 200)
		flame.Color, flame.Transparency = ColorSequence.new(PALE, Color3.fromRGB(30, 130, 255)), NumberSequence.new(0.35, 1)
		flame.LightEmission, flame.LightInfluence, flame.Brightness, flame.LockedToPart, flame.Parent, jet.Parent = 1, 0, 2.5, true, jet, heart
		plumes[i] = jet
	end
	local burn = Instance.new("Part") -- the engine that catches it
	burn.Name, burn.Size, burn.Transparency, burn.CastShadow = "Burn", V(2, 1, 2), 1, false
	still(burn)
	burn.Parent = look
	local flame, smoke = Burning.emitters(burn, 3)
	look.Parent = folder

	local drive = SoundRecipes.play("GuardianDrive", heart, 1, 2)
	for _, p in drive.players do
		p.Looping = true
	end
	local yaw, spin, gun, fast = Rules.facing(Workspace:GetServerTimeNow() - born, side), 0, 1, 0
	local tilt, gaze = FLY, 0
	local nozzles = {} :: { CFrame }
	local ship = CFrame.identity
	folder:GetAttributeChangedSignal("Born"):Connect(function() -- a pause is over
		born = folder:GetAttribute("Born") :: number
	end)
	local function put(it: Piece, at: CFrame)
		for i, p in it.parts do
			table.insert(parts, p)
			table.insert(places, at * it.rel[i])
		end
	end
	local function crash(at: Vector3)
		local all = { top, engines[1], engines[2], barrels[-1], barrels[1] }
		for _, list in { body, rails } do
			for _, it in list do
				table.insert(all, it)
			end
		end
		for _, it in all do
			for _, p in it.parts do
				if p.Name:find("Glow") then -- no power
					p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(22, 34, 38)
				end
			end
			if it.parts[1] then
				Debris.scatter(it.parts, at, Vector3.zero, 24 + 10 * math.random(), WRECK + 3 * math.random())
			end
		end
		blast(at, Rules.CRASH, false, true)
		SoundRecipes.play("DropshipCrash", at)
		jolt(1.3, at, 220)
		Burning.leave(at, 6, BURNS)
	end
	local passed = { false, false }
	local fell: CFrame? = nil -- how it stood when it was shot down
	local step
	step = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			born += dt
			return
		end
		local t = Workspace:GetServerTimeNow() - born
		local prey = target.Value
		local root = if prey then prey:FindFirstChild("HumanoidRootPart") else nil
		local at = if root and root:IsA("BasePart") then root.Position else nil
		local down, fall, spot = folder:GetAttribute("Down") :: number?, folder:GetAttribute("Fall") :: number, folder:GetAttribute("Spot") :: Vector3
		if down then
			if not fell then
				fell = Rules.pose(down, side, yaw)
				blast(burn.Position, 9, false, true)
				SoundRecipes.play("DropshipHit", heart)
			end
			if t >= down + fall then
				step:Disconnect()
				SoundRecipes.fade(drive, 0.2)
				crash(spot)
				look:Destroy()
				return
			end
			ship = DropshipRules.tumble(fell :: CFrame, Rules.speed(down, side), math.max(t - down, 0), fall, spot)
		else
			yaw = Rules.turn(yaw, Rules.facing(t, side, at), dt)
			ship = Rules.pose(t, side, yaw) * CFrame.new(0, 0.35 * math.sin(t * 1.9), 0) * turn(0, 0, 0.012 * math.sin(t * 1.4))
		end
		local share = (folder:GetAttribute("Health") :: number? or 1) / (folder:GetAttribute("MaxHealth") :: number? or 1)
		smoke.Rate, flame.Rate = if down then 40 elseif share < 0.6 then 16 else 0, if down then 34 elseif share < 0.3 then 14 else 0
		table.clear(parts)
		table.clear(places)
		for _, it in body do
			put(it, ship * it.at)
		end
		for _, it in rails do
			put(it, ship * it.at)
		end
		tilt += (FLY + (HANG - FLY) * Rules.hover(t) - tilt) * (1 - math.exp(-5 * dt))
		for i, it in engines do
			local jet = ship * it.at * turn(tilt, 0, 0)
			put(it, jet)
			nozzles[i] = jet * CFrame.new(0, 0, 3.6) * turn(math.pi / 2, 0, 0)
		end
		fast *= math.exp(-3 * dt)
		spin += 40 * fast * dt
		for s, it in barrels do
			put(it, ship * it.at * turn(0, 0, spin * s))
		end
		gaze += ((if at then 0 else 0.7 * math.sin(t * 0.6)) - gaze) * (1 - math.exp(-3 * dt))
		put(top, ship * top.at * turn(0, gaze, 0))
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		heart.CFrame = ship * CFrame.new(0, 2, 0)
		burn.CFrame = CFrame.new(ship * V(4.05, 4, 3))
		for i, jet in plumes do
			jet.WorldCFrame = nozzles[i]
		end
		muzzle.WorldPosition = ship * (Rules.GUN * V(gun, 1, 1))
		shine.Brightness *= math.exp(-26 * dt)
		jolt(0.07, ship.Position, 120)
		for i, when in { Rules.IN * 0.55, Rules.LEAVES + 0.3 } do
			if t >= when and not passed[i] then
				passed[i] = true
				if t < when + 1 then -- not for somebody who joined after it
					SoundRecipes.play("GuardianPass", heart)
				end
			end
		end
	end)

	crafts[folder] = {
		shot = function()
			gun, fast, shine.Brightness = -gun, 1, 7
			spark:Emit(2)
		end,
		launch = function(which, to, time)
			local rail = rails[which]
			if rail then
				for _, p in rail.parts do
					p:Destroy()
				end
				rail.parts = {}
				local from = ship * rail.at
				SoundRecipes.play("SamFire", from.Position)
				missile(from.Position, (from.LookVector - Vector3.yAxis * 0.25).Unit, to, time)
			end
		end,
		stop = function()
			step:Disconnect()
			SoundRecipes.fade(drive, 0.8)
		end,
	}
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
remotes:WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter: any)
	local c = if typeof(shooter) == "Instance" then crafts[shooter] else nil
	if c then
		c.shot()
	end
end)
remotes:WaitForChild("AirShot").OnClientEvent:Connect(function(model: any, which: any, to: any, time: any)
	local c = if typeof(model) == "Instance" then crafts[model] else nil
	if c and typeof(which) == "number" and typeof(to) == "Vector3" and typeof(time) == "number" then
		c.launch(which, to, time)
	end
end)

local air = Workspace:WaitForChild("FriendlyAir")
air.ChildAdded:Connect(add)
air.ChildRemoved:Connect(function(folder)
	local c = crafts[folder]
	crafts[folder] = nil
	if c then
		c.stop()
	end
end)
for _, folder in air:GetChildren() do
	task.spawn(add, folder)
end
