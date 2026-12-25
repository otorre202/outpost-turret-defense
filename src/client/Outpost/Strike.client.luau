--!strict
-- Draws the air strikes for every model named Strike in Workspace.FriendlyAir (server/Strikes): a Guardian on StrikeRules' path. The strafing
-- run: the nose cannon's stream, the ground thrown up along the line, and only then the sound of the gun, as with the real one. The bombing
-- run: eight bombs and what they do. What is hit is the server's business.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("StrikeRules"))
local GuardianLook = require(script.Parent:WaitForChild("GuardianLook"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local blast = require(script.Parent:WaitForChild("Blast"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Guardian")
local state = ReplicatedStorage:WaitForChild("GameState")

local V, turn = Vector3.new, CFrame.Angles
local CYAN, PALE = Color3.fromRGB(70, 225, 255), Color3.fromRGB(210, 248, 255)
local PUFF, SPARK = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds"
local FLY = math.rad(6)
local LATE = 0.75 -- seconds after the first hit until you hear the gun
local RATE = 65 -- shots a second, which is the note it sings
local CRACK = 0.185 -- seconds into its clip: where the shot itself is (measured with GetWaveformAsync; before it there is only room noise)

local land = RaycastParams.new()
land.FilterType, land.FilterDescendantsInstances, land.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, false

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- The gun, from beside your ears toward the craft: it is loud wherever you stand.
local function sing(from: Vector3, seconds: number)
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	local gun = SoundRecipes.play("StrikeGun", eye + (from - eye).Unit * 30)
	for _, p in gun.players do
		p.LoopRegion, p.Looping = NumberRange.new(CRACK, CRACK + p.PlaybackSpeed / RATE), true
		p.TimePosition = CRACK
	end
	SoundRecipes.play("StrikeRoar", eye + (from - eye).Unit * 40)
	task.delay(seconds, SoundRecipes.fade, gun, 0.35)
end

local function add(folder: Instance)
	local name, born, spot, way = folder:GetAttribute("Kind"), folder:GetAttribute("Born"), folder:GetAttribute("Spot"), folder:GetAttribute("Way")
	local kind = if typeof(name) == "string" then Rules.KINDS[name] else nil
	if folder.Name ~= "Strike" or not kind or typeof(name) ~= "string" or typeof(born) ~= "number" or typeof(spot) ~= "Vector3" or typeof(way) ~= "number" then
		return
	end
	local guns = name == "Strafe"
	local line = Rules.frame(spot, way)
	local look = GuardianLook(if guns then "Missile" else "Bomb")
	local heart = look.heart
	-- the wings draw two lines in the damp air as it pulls up
	local streaks = {}
	for _, s in { -1, 1 } do
		local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Position, b.Position, a.Parent, b.Parent = V(s * 12.8, 4.6, 1), V(s * 12.8, 4.2, 1), heart, heart
		trail.Attachment0, trail.Attachment1, trail.FaceCamera, trail.Lifetime, trail.LightInfluence, trail.LightEmission = a, b, true, 1.1, 0.4, 0.4
		trail.Color, trail.Transparency = ColorSequence.new(Color3.fromRGB(214, 226, 236)), NumberSequence.new(0.45, 1)
		trail.WidthScale, trail.Enabled, trail.Parent = NumberSequence.new(1, 2.4), false, heart
		table.insert(streaks, trail)
	end
	local dust = Instance.new("Part") -- carries what comes up from the ground
	dust.Name, dust.Size, dust.Transparency, dust.CastShadow, dust.CFrame = "Dust", Vector3.one, 1, false, CFrame.new(spot)
	dust.Anchored, dust.CanCollide, dust.CanQuery, dust.CanTouch, dust.Parent = true, false, false, false, look.model
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Parent = CYAN, 34, 0, dust
	look.model.Parent = folder

	local drive = SoundRecipes.play("GuardianDrive", heart, 1.6, 1.5)
	for _, p in drive.players do
		p.Looping = true
	end
	folder:GetAttributeChangedSignal("Born"):Connect(function() -- a pause is over
		born = folder:GetAttribute("Born") :: number
	end)

	local where: { Vector3 } = {} -- on the ground, once it is close enough to be loaded
	local function ground(k: number): Vector3
		if not where[k] then
			local at = line * Rules.where(kind, k)
			local hit = Workspace:Raycast(V(at.X, 300, at.Z), V(0, -400, 0), land)
			where[k] = if hit then hit.Position else at
		end
		return where[k]
	end
	local function churn(at: Vector3) -- one hit of the cannon
		local a = Instance.new("Attachment")
		a.Parent = dust
		a.WorldPosition = at
		emitter(a, PUFF, { -- the ground, straight up
			Lifetime = NumberRange.new(0.7, 1.7), Speed = NumberRange.new(16, 52), SpreadAngle = Vector2.new(9, 9), Drag = 2.2, Acceleration = V(0, -22, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 9) }), Color = ColorSequence.new(Color3.fromRGB(120, 100, 86)), LightInfluence = 0.35,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		}):Emit(9)
		emitter(a, SPARK, {
			Lifetime = NumberRange.new(0.2, 0.55), Speed = NumberRange.new(25, 65), SpreadAngle = Vector2.new(55, 55), Acceleration = V(0, -90, 0), Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NumberSequence.new(1.1, 0), Squash = NumberSequence.new(2), Color = ColorSequence.new(PALE, CYAN), LightEmission = 1, LightInfluence = 0,
		}):Emit(9)
		dust.Position, glow.Brightness = at + V(0, 3, 0), 9
		jolt(0.45, at, 120)
	end

	type Falling = { part: BasePart, rel: CFrame, from: Vector3, to: Vector3, start: number, time: number, bomb: boolean }
	local falling: { [Falling]: true } = {}
	-- half: the other barrel's, half a beat later. It is only there to be seen.
	local function shoot(from: Vector3, k: number, half: number)
		local bolt = Instance.new("Part")
		bolt.Name, bolt.Material, bolt.Color, bolt.Size, bolt.CastShadow = "Slug", Enum.Material.Neon, if half == 0 and k % 3 == 0 then PALE else CYAN, V(0.55, 0.55, 15), false
		bolt.Anchored, bolt.CanCollide, bolt.CanQuery, bolt.CanTouch, bolt.Parent = true, false, false, false, look.model
		falling[{ part = bolt, rel = CFrame.identity, from = from, to = ground(k) + V(half * 5, 0, half * 5), start = Rules.when(kind, k + half) - kind.fly, time = kind.fly, bomb = false }] = true
		look.shine.Brightness = 12
		look.spark:Emit(3)
	end
	local function drop(k: number, ship: CFrame)
		local rail = look.rails[(k - 1) % #look.rails + 1]
		local src = kit:FindFirstChild("Bomb") :: BasePart
		local bomb = src:Clone()
		bomb.Anchored, bomb.CanCollide, bomb.CanQuery, bomb.CanTouch, bomb.Parent = true, false, false, false, look.model
		if k > #look.rails then -- the second round takes the ones you see under the wings
			for _, p in rail.parts do
				p.Transparency = 1
				for _, paint in p:GetChildren() do
					paint:Destroy()
				end
			end
		end
		falling[{ part = bomb, rel = src.PivotOffset:Inverse(), from = ship * rail.at.Position, to = ground(k), start = Rules.when(kind, k) - kind.fly, time = kind.fly, bomb = true }] = true
	end

	local t = Workspace:GetServerTimeNow() - born
	local k, hits = 0, 0 -- what has left it, and what has landed
	while k < kind.count and t > Rules.when(kind, k + 1) - kind.fly + 0.3 do -- for somebody who comes in late
		k, hits = k + 1, hits + 1
	end
	local spin, played = 0, {} :: { [string]: boolean }
	local function once(what: string, at: number, act: () -> ())
		if t >= at and not played[what] then
			played[what] = true
			if t < at + 0.7 then
				act()
			end
		end
	end
	local over = -kind.path(0).Z / kind.speed -- when it is right over the spot
	local step
	step = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			born += dt
			return
		end
		t = Workspace:GetServerTimeNow() - born
		local ship = line * Rules.pose(name, math.min(t, kind.total))
		local firing = guns and Rules.firing(kind, t)
		spin += (if firing then 60 else 6) * dt
		look.place(ship, FLY, spin, 0, if k % 2 == 0 then 1 else -1)
		look.shine.Brightness *= math.exp(-20 * dt)
		glow.Brightness *= math.exp(-9 * dt)
		for _, trail in streaks do
			trail.Enabled = t > over - 1.2 and t < over + 2.6
		end
		while k < kind.count and t >= Rules.when(kind, k + 1) - kind.fly do
			k += 1
			if guns then
				shoot(look.muzzle.WorldPosition, k, 0)
				shoot(ship * V(if k % 2 == 0 then -2.3 else 2.3, 0.9, -20.4), k, 0.5)
			else
				drop(k, ship)
			end
		end
		for f in falling do
			local u = math.clamp((t - f.start) / f.time, 0, 1)
			if u >= 1 then
				falling[f] = nil
				f.part:Destroy()
				continue
			end
			local way3 = f.to - f.from
			if f.bomb then -- it keeps the craft's speed and only then falls
				local at = f.from + way3 * V(u, u * u, u)
				f.part.CFrame = CFrame.lookAlong(at, way3 * V(1, 2 * u, 1)) * f.rel
			else
				f.part.CFrame = CFrame.lookAlong(f.from + way3 * u, way3)
			end
		end
		while hits < k and t >= Rules.when(kind, hits + 1) do
			hits += 1
			if guns then
				churn(ground(hits))
			else
				blast(ground(hits), kind.radius)
			end
		end
		jolt(0.35 * math.clamp(1 - math.abs(t - over) / 1.2, 0, 1), ship.Position, 170)
		once("pass", over - 1.1, function()
			SoundRecipes.play("StrikePass", heart)
		end)
		if guns then
			once("hits", kind.first, function()
				SoundRecipes.play("StrikeHits", spot)
			end)
			once("gun", kind.first + LATE, function()
				sing(ship.Position, kind.count * kind.beat)
			end)
		else
			once("fall", kind.first - kind.fly, function()
				SoundRecipes.play("BombFalls", spot)
			end)
		end
	end)
	folder.Destroying:Once(function()
		step:Disconnect()
		SoundRecipes.fade(drive, 0.6)
	end)
end

local air = Workspace:WaitForChild("FriendlyAir")
air.ChildAdded:Connect(add)
for _, folder in air:GetChildren() do
	task.spawn(add, folder)
end
