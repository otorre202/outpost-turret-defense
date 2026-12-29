--!strict
-- The rest of the war, all round you and out of reach: their guns hose the sky, flak bursts, the hills light up and the boom comes after, and
-- the Long Watch hangs in the haze and fires over your head at what is behind the ridge. Only a picture: nothing here hits anything, and
-- none of it comes down where you fight. Theirs is red, ours is cyan. On this client only, while you are on the ground.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local player = Players.LocalPlayer

local V, C = Vector3.new, Color3.fromRGB
local emitter, curve = Sheets.emitter, Sheets.curve
local RED, CYAN, HOT = C(255, 84, 44), C(120, 235, 255), C(255, 196, 128)
local MID = V(0, 0, -100) -- of the ground you fight on
local SOUND = 420 -- studs a second: light first, then the boom
local EAR = 120 -- studs: a sound is played at most this far away, on the way to where it is, or it can't be heard at all

-- Where guns stand, all behind a ridge or out at sea: { where, whose, degrees it leans over at most }.
local GUNS = {
	{ V(-170, 30, -430), RED, 26 }, { V(70, 45, -470), RED, 22 }, { V(260, 50, -330), RED, 30 }, { V(-40, 60, -560), RED, 18 },
	{ V(350, 40, -60), CYAN, 34 }, { V(-420, 8, -190), CYAN, 34 },
} :: { { any } }
-- Where things blow up: { degrees east of north from MID, from and to; studs away, from and to; height; how often }.
local FRONTS = { { -34, 52, 400, 520, 82, 0.72 }, { 58, 112, 330, 440, 58, 0.16 }, { -100, -62, 520, 680, 10, 0.12 } }
local SHIP = { at = CFrame.lookAt(V(-300, 262, -560), V(330, 170, -760)), scale = 0.8 }
local SALVO, FIRST = { 24, 42 }, 7 -- seconds between two of its salvos; to the first

local SMOG = C(128, 106, 80) -- brown: plain grey looks purple against this sky
local SOFT = "rbxasset://textures/particles/smoke_main.dds" -- a round glow: the haze lit from inside
local BOOM = Takes.new({ -- Deep Hits Big Reverberant Booms, three, Artillery Distant 1 and 2, twice
	{ id = 9125484367, loud = 0.323 }, { id = 9125484743, loud = 0.482 }, { id = 9125484871, loud = 0.402 },
	{ id = 9113169429, from = 0.6, loud = 0.283 }, { id = 9113169432, from = 0.3, loud = 0.055 }, { id = 9113169252, from = 1.2, loud = 0.088 },
})
local CANNON = Takes.new({ { id = 9114344096, loud = 0.2 }, { id = 9114428742, loud = 0.2 } }) -- Energy Presence 6 and Fireball Whoosh By 1

local rng = Random.new()
local function few(): number -- a phone gets half
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1
end
local function out(): boolean
	return player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Riding")
end

local stage = Instance.new("Part") -- carries it all
stage.Name, stage.Size, stage.CFrame, stage.Transparency = "War", Vector3.one, CFrame.identity, 1
stage.Anchored, stage.CanCollide, stage.CanQuery, stage.CanTouch, stage.CastShadow, stage.Parent = true, false, false, false, false, Workspace
local function point(at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position, a.Parent = at, stage
	return a
end

local function hear(set: Takes.Set, at: Vector3, volume: number, pitch: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local off = at - camera.CFrame.Position
	task.delay(off.Magnitude / SOUND, function()
		if out() then
			Takes.play(set, { at = Workspace.CurrentCamera.CFrame.Position + off.Unit * EAR, bus = "Environmental", volume = volume, pitch = pitch, spread = 0.12 })
		end
	end)
end

-- wide: studs across the fire. ours: the ship's plasma, else a fire.
local function burst(at: Vector3, wide: number, ours: boolean?)
	local a = point(at)
	emitter(a, SOFT, {
		Lifetime = NumberRange.new(0.5), Size = curve({ 0, wide * 2, 0.15, wide * 5, 1, wide * 4 }), Speed = NumberRange.new(0), Color = ColorSequence.new(if ours then CYAN else HOT), LightEmission = 1, LightInfluence = 0, Brightness = 5,
		Transparency = curve({ 0, 0.3, 0.12, 0.45, 1, 1 }),
	}):Emit(2)
	Sheets.film(a, if ours then Sheets.PLASMA else Sheets.FIREBALL, 1.7, {
		Size = curve({ 0, wide * 0.3, 0.1, wide * 0.8, 0.4, wide * 1.1, 1, wide * 1.3 }), Speed = NumberRange.new(5), SpreadAngle = Vector2.zero, LightInfluence = 0, LightEmission = 0.35, Brightness = 3.2,
	}, 0, 0.95)
	emitter(a, Sheets.SMOKE, {
		Lifetime = NumberRange.new(5, 8), Size = curve({ 0, wide * 0.4, 0.3, wide * 1.1, 1, wide * 1.7 }), Speed = NumberRange.new(7, 16), SpreadAngle = Vector2.new(16, 16), Acceleration = V(2, 0.5, 0), Drag = 0.4,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-5, 5), Color = ColorSequence.new(SMOG), LightInfluence = 1, Transparency = curve({ 0, 1, 0.12, 0.35, 0.6, 0.6, 1, 1 }),
	}):Emit(math.ceil(4 * few()))
	task.delay(8.5, a.Destroy, a)
end

-- ===== the hills light up =====
local function somewhere(): Vector3
	local roll, front = rng:NextNumber(), FRONTS[1]
	for _, f in FRONTS do
		front = f
		roll -= f[6]
		if roll <= 0 then
			break
		end
	end
	local a, far = math.rad(rng:NextNumber(front[1], front[2])), rng:NextNumber(front[3], front[4])
	return MID + V(math.sin(a) * far, front[5] + rng:NextNumber(-10, 14), -math.cos(a) * far)
end
task.spawn(function()
	while true do
		task.wait(rng:NextNumber(1.2, 4.2) / few())
		if out() then
			local at = somewhere()
			for i = 1, if rng:NextNumber() < 0.3 then rng:NextInteger(2, 4) else 1 do -- sometimes a stick of them walks along the ridge
				local spot = at + V(26 * (i - 1), rng:NextNumber(-6, 6), 0)
				local wide = rng:NextNumber(48, 96)
				burst(spot, wide)
				if i % 2 == 1 then
					hear(BOOM, spot, 0.5 + wide / 190, 0.75)
				end
				task.wait(rng:NextNumber(0.18, 0.45))
			end
		end
	end
end)

-- ===== guns that hose the sky =====
local puff = point(Vector3.zero)
local pop = emitter(puff, Sheets.SPARK, { Lifetime = NumberRange.new(0.1), Size = NumberSequence.new(70, 40), Speed = NumberRange.new(0), Color = ColorSequence.new(HOT), LightEmission = 1, LightInfluence = 0, Brightness = 4 })
local soot = emitter(puff, Sheets.SMOKE, {
	Lifetime = NumberRange.new(4, 6), Size = curve({ 0, 7, 0.1, 21, 1, 36 }), Speed = NumberRange.new(0, 2), Rotation = NumberRange.new(0, 360), Color = ColorSequence.new(SMOG), LightInfluence = 1, Transparency = curve({ 0, 0.2, 0.5, 0.55, 1, 1 }),
})
for i, gun in GUNS do
	task.spawn(function()
		local a = point(gun[1])
		local rounds = emitter(a, Sheets.SPARK, {
			EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-2.4), Size = curve({ 0, 12, 0.7, 11, 1, 6 }), Lifetime = NumberRange.new(1.9, 2.3), Speed = NumberRange.new(255, 265),
			SpreadAngle = Vector2.new(0.8, 0.8), Acceleration = V(0, -22, 0), Color = ColorSequence.new(gun[2]), LightEmission = 1, LightInfluence = 0, Brightness = 12, Transparency = curve({ 0, 0, 0.85, 0.1, 1, 1 }),
		})
		task.wait(i * 0.7)
		while true do
			if not out() or few() < 1 and i % 2 == 0 then
				task.wait(1)
				continue
			end
			local yaw, lean = rng:NextNumber(0, 2 * math.pi), math.rad(rng:NextNumber(6, gun[3]))
			local turn, tip = rng:NextNumber(-0.9, 0.9), rng:NextNumber(-0.12, 0.12) -- it follows something across the sky: the stream bends
			for _ = 1, rng:NextInteger(1, 4) do
				rounds.Rate = 16
				local ends = os.clock() + rng:NextNumber(0.5, 1.3)
				while os.clock() < ends do
					local dt = task.wait()
					yaw += turn * dt
					lean += tip * dt
					a.CFrame = CFrame.new(gun[1]) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(lean, 0, 0)
				end
				rounds.Rate = 0
				local at = a.WorldPosition + a.WorldCFrame.UpVector * rng:NextNumber(300, 440) + V(rng:NextNumber(-30, 30), 0, rng:NextNumber(-30, 30))
				if gun[2] == RED then
					task.delay(1.4, function()
						puff.Position = at
						pop:Emit(1)
						soot:Emit(2)
					end)
				end
				task.wait(rng:NextNumber(0.2, 0.6))
			end
			task.wait(rng:NextNumber(1, 3.6))
		end
	end)
end

-- ===== the Long Watch =====
local ship: Model? = nil
type Bolt = { part: Part, from: Vector3, to: Vector3, born: number, time: number }
local bolts: { Bolt } = {}
local function fire(from: Vector3, to: Vector3)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Material, p.Color, p.Shape = "Bolt", V(80, 5, 5), Enum.Material.Neon, CYAN, Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = CFrame.lookAt(from, to) * CFrame.Angles(0, math.pi / 2, 0)
	p.Parent = Workspace
	table.insert(bolts, { part = p, from = from, to = to, born = os.clock(), time = (to - from).Magnitude / 620 })
	local a = point(from)
	emitter(a, Sheets.SPARK, { Lifetime = NumberRange.new(0.22), Size = NumberSequence.new(130, 20), Speed = NumberRange.new(0), Color = ColorSequence.new(CYAN), LightEmission = 1, LightInfluence = 0, Brightness = 5, ZOffset = 30 }):Emit(1)
	task.delay(1, a.Destroy, a)
end
RunService.PreRender:Connect(function()
	local here = out()
	if here and not ship then
		local m = (ReplicatedStorage :: any).Assets.LongWatchExterior:Clone() :: Model
		m:ScaleTo(SHIP.scale)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
			end
		end
		m.Name = "WarShip"
		m:PivotTo(SHIP.at)
		m.Parent = Workspace
		ship = m
	elseif not here and ship then -- the films have one of their own
		ship:Destroy()
		ship = nil
	end
	for i = #bolts, 1, -1 do
		local b = bolts[i]
		local u = (os.clock() - b.born) / b.time
		if u >= 1 or not here then
			b.part:Destroy()
			table.remove(bolts, i)
			if here then
				burst(b.to, rng:NextNumber(80, 120), true)
				hear(BOOM, b.to, 1.15, 0.6)
			end
		else
			b.part.CFrame = CFrame.lookAt(b.from:Lerp(b.to, u), b.to) * CFrame.Angles(0, math.pi / 2, 0)
		end
	end
end)
task.spawn(function()
	local due = 0
	while true do
		repeat
			task.wait(0.5)
			if not out() then
				due = os.clock() + FIRST
			end
		until os.clock() > due and ship
		local target = MID + V(rng:NextNumber(-60, 190), 78, -rng:NextNumber(400, 480))
		for i = 1, rng:NextInteger(4, 6) do
			if not ship then
				break
			end
			local from = SHIP.at * V(rng:NextNumber(-20, 20), -26, -70 + 24 * i)
			fire(from, target + V(rng:NextNumber(-55, 55), 0, rng:NextNumber(-20, 20)))
			hear(CANNON, from, 1.6, 0.5)
			task.wait(rng:NextNumber(0.22, 0.4))
		end
		due = os.clock() + rng:NextNumber(SALVO[1], SALVO[2])
	end
end)
