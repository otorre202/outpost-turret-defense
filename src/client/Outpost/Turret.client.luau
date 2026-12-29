--!strict
-- Turrets as you see and hear them: the pod coming down and unfolding, the sweep, the bolts, and the pieces it loses on the way to being a wreck.
-- The server owns every turret (TurretService); this follows its model's attributes and runs the same aim (TurretRules).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local MortarRules = require(Shared.Rules:WaitForChild("MortarRules"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local DropshipRules = require(Shared.Rules:WaitForChild("DropshipRules"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local Shield = require(script.Parent:WaitForChild("Shield"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local groundHit = require(script.Parent:WaitForChild("Landing"))
local Muzzle = require(script.Parent:WaitForChild("Muzzle"))
local turretBar = require(script.Parent:WaitForChild("TurretBar"))
local missile = require(script.Parent:WaitForChild("Missile"))

local EMPTY = Color3.fromRGB(14, 30, 34) -- plasma glass without power
local CYAN, HEAT = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local DROP, SEEN = 260, 1 -- studs up, and seconds before the hit, when the pod comes into view
local BAR = { MG = 8.5, Mortar = 8, Shield = 10, Sam = 11 } :: { [string]: number } -- studs up: where its health bar hangs
local BLOW = 0.3 -- seconds after the hit: the pod bursts and the turret unfolds
local SMOKE, emitter = Sheets.SMOKE, Sheets.emitter

type Turret = {
	model: Model, look: TurretLook.Look, at: CFrame, born: number, last: number, yaw: number, pitch: number, kicks: { number }, locked: boolean, dead: number?, packed: number?, beep: number, whirred: number, hum: SoundRecipes.Handle?, lost: number, loose: { { any } }, rest: { { any } }, arcs: ((boolean) -> ())?, dome: ((number, boolean, number) -> ())?, bar: (share: number?, power: number?) -> (),
	rig: BasePart, sight: Beam, spot: { Beam }, spotLight: PointLight, muzzles: { Attachment }, flash: PointLight, dust: ParticleEmitter, sparks: ParticleEmitter, smoke: ParticleEmitter, fire: ParticleEmitter,
}
local turrets: { [Model]: Turret } = {}

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function add(model: Instance)
	if not model:IsA("Model") or turrets[model] or not model:IsDescendantOf(Workspace) then
		return
	end
	local body = model:WaitForChild("Body", 5)
	local born = model:GetAttribute("Born")
	if not (body and body:IsA("BasePart")) or typeof(born) ~= "number" or turrets[model] then
		return
	end
	local at = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
	local kind = (model:GetAttribute("Kind") or "MG") :: string
	local look = TurretLook.build(kind, 1, true)
	local loose, rest = TurretLook.loose(look)
	TurretLook.settle(look, at)

	local rig = Instance.new("Part") -- carries the effects that turn with the head
	rig.Name, rig.Anchored, rig.CanCollide, rig.CanQuery, rig.CanTouch, rig.Transparency, rig.Size = "Rig", true, false, false, false, 1, Vector3.one * 0.2
	rig.Parent = look.model
	local function point(at: Vector3, parent: Instance): Attachment
		local a = Instance.new("Attachment")
		a.Position, a.Parent = at, parent
		return a
	end
	local function line(from: Attachment, to: Attachment, width: number, clear: NumberSequence): Beam
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.Width0, b.Width1, b.FaceCamera, b.LightEmission, b.LightInfluence = from, to, width, width, true, 1, 0
		b.Color, b.Transparency, b.Enabled, b.Parent = ColorSequence.new(CYAN), clear, false, look.model
		return b
	end
	local sight = line(point(TurretLook.EYE, rig), point(Vector3.new(0, 0, -TurretRules.RANGE), rig), 0.14, NumberSequence.new(0.35, 1))

	local base = Instance.new("Part") -- stays on the ground
	base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency = "Ground", true, false, false, false, 1
	base.Size, base.CFrame, base.Parent = Vector3.new(4, 0.4, 4), at * CFrame.new(0, 0.3, 0), look.model
	local spot, foot, sky = {}, point(Vector3.zero, base), point(Vector3.new(0, 90, 0), base)
	for i = 1, 8 do -- nested, each faint, so the column has no edge
		table.insert(spot, line(foot, sky, 0.35 * i, NumberSequence.new(1)))
	end
	local spotLight = Instance.new("PointLight")
	spotLight.Color, spotLight.Range, spotLight.Brightness, spotLight.Parent = CYAN, 14, 0, base

	local muzzles = {}
	for i, side in if kind == "MG" then { 1, -1 } else {} do
		local m = point(TurretLook.MUZZLE * Vector3.new(side, 0, 1) + Vector3.new(0, TurretLook.MUZZLE.Y - TurretLook.PIVOT, 0), rig)
		muzzles[i] = m
	end
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness, flash.Parent = CYAN, 16, 0, rig

	look.model.Parent = Workspace
	turrets[model] = {
		model = model, look = look, at = at, born = born, last = Workspace:GetServerTimeNow() - born, yaw = 0, pitch = 0, kicks = { 0, 0, 0, 0 }, locked = false, dead = nil, packed = nil, beep = 0, whirred = 0, hum = nil, lost = 0, loose = loose, rest = rest,
		arcs = if kind == "Shield" then Shield.arcs(look) else nil, dome = if kind == "Shield" then Shield.dome(look.model, at.Position) else nil,
		bar = turretBar(body, kind, BAR[kind] or 9),
		rig = rig, sight = sight, spot = spot, spotLight = spotLight, muzzles = muzzles, flash = flash,
		dust = emitter(base, SMOKE, {
			Size = NumberSequence.new(3, 11), Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(9, 26), SpreadAngle = Vector2.new(75, 75), Drag = 3, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30), Color = ColorSequence.new(Color3.fromRGB(172, 148, 122)), LightInfluence = 1, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		}),
		sparks = emitter(rig, "rbxasset://textures/particles/sparkles_main.dds", {
			Size = NumberSequence.new(0.6, 0), Squash = NumberSequence.new(2), Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(0.3, 0.9), Speed = NumberRange.new(14, 34), SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -50, 0), Color = ColorSequence.new(HEAT), LightEmission = 1, LightInfluence = 0,
		}),
		smoke = emitter(rig, SMOKE, {
			Size = NumberSequence.new(1.4, 6), Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(14, 14), Acceleration = Vector3.new(1.5, 2, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
			Color = ColorSequence.new(Sheets.SOOT), LightInfluence = 0.8, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.65), NumberSequenceKeypoint.new(1, 1) }),
		}),
		fire = emitter(rig, "rbxasset://textures/particles/fire_main.dds", {
			Size = NumberSequence.new(1.8, 0.3), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(16, 16), Rotation = NumberRange.new(0, 360), Color = ColorSequence.new(HEAT), LightEmission = 0.9, LightInfluence = 0,
		}),
	}
end

local function remove(model: Instance)
	local t = turrets[model :: Model]
	if t then
		turrets[model :: Model] = nil
		SoundRecipes.fade(t.hum, 0.3)
		t.look.model:Destroy()
	end
end

-- One piece comes off, away from the middle. push: studs a second.
local function tear(t: Turret, group: { any }, push: number)
	local parts = {}
	for _, piece in group do
		if not piece.gone then
			piece.gone = true
			table.insert(parts, piece.part)
		end
	end
	local main = parts[1]
	if not main then
		return
	end
	local out = (main.Position - t.at.Position) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 0.3 then out.Unit else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
	local light = math.clamp(3 / main.Size.Magnitude, 0.5, 1.4) -- small ones fly, big ones drop
	Debris.throw(parts, (out * (0.5 + math.random() * 0.7) + Vector3.new(0, 0.7 + math.random() * 0.7, 0)) * push * light, Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18 * light, 5 + math.random() * 2)
end

-- The enemy ship a SAM site can reach: where the middle of its hull is.
local function aircraft(from: Vector3): Vector3?
	local air = Workspace:FindFirstChild("EnemyAir")
	for _, ship in if air then air:GetChildren() else {} do
		local field, flight, born = DropshipRules.read(ship)
		if field and not ship:GetAttribute("Down") then
			local at = field * DropshipRules.at(Workspace:GetServerTimeNow() - born, flight) * DropshipRules.HULL_AT
			if ((at - from) * Vector3.new(1, 0, 1)).Magnitude <= SamRules.RANGE then
				return at
			end
		end
	end
	return nil
end

local function step(t: Turret, dt: number)
	local now = Workspace:GetServerTimeNow() - t.born
	local function passed(moment: number): boolean
		return t.last < moment and now >= moment
	end
	local hit, open = TurretRules.FALL, TurretRules.FALL + BLOW
	local at, up = t.at, 1
	if now < hit then
		local left = math.clamp((hit - now) / SEEN, 0, 1)
		at, up = at + Vector3.new(0, DROP * left, 0), 0
	else
		up = math.clamp((now - open) / (TurretRules.RISE - BLOW - 0.1), 0, 1)
	end
	if t.packed or t.model:GetAttribute("Packed") then -- moved: it folds up and jumps back into the sky
		local since = now - (t.packed or now)
		if not t.packed then
			t.packed = now
			t.sparks:Emit(14)
			SoundRecipes.play("TurretRise", t.at.Position)
		end
		up = 1 - smooth(since / 0.7)
		if since >= 0.7 and t.last - t.packed < 0.7 then
			t.dust:Emit(30)
			SoundRecipes.play("TurretIncoming", t.at.Position)
			jolt(0.4, t.at.Position)
		end
		at = t.at + Vector3.new(0, DROP * math.clamp((since - 0.7) / 0.9, 0, 1) ^ 2, 0)
	end
	if passed(hit - SEEN) then
		SoundRecipes.play("TurretIncoming", t.at.Position)
	end
	if passed(hit) then
		groundHit(t.dust.Parent :: BasePart, 5, if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.5 else 1, true)
		SoundRecipes.play("TurretLand", t.at.Position)
		jolt(0.9, t.at.Position)
	end
	if passed(open) then
		t.sparks:Emit(26)
		t.dust:Emit(14) -- hides the pod turning into the turret
		t.flash.Color, t.flash.Brightness = HEAT, 9 -- explosive bolts
		SoundRecipes.play("TurretRise", t.at.Position)
		SoundRecipes.play("TurretWakes", t.at.Position)
	end
	-- the place it will hit, until it does
	local marked = math.clamp(now * 3, 0, 1) * math.clamp((hit - now) * 6, 0, 1)
	t.spotLight.Brightness = 3 * marked * (0.75 + 0.25 * math.sin(now * 14))
	if marked > 0 or t.spot[1].Enabled then
		for _, b in t.spot do
			b.Enabled, b.Transparency = marked > 0, NumberSequence.new(1 - 0.16 * marked, 1)
		end
	end

	local health = t.model:GetAttribute("Health")
	if not t.dead and t.model:GetAttribute("Dead") then
		t.dead = now
		for _, p in t.look.parts do -- its power is gone
			if p.Material == Enum.Material.Neon then
				p.Material, p.Color = Enum.Material.Glass, EMPTY
			end
		end
		if t.look.ball then
			t.look.ball.Transparency = 1
			SoundRecipes.play("ShieldDown", t.at.Position)
		end
		t.sparks:Emit(60)
		t.dust:Emit(16)
		t.flash.Color, t.flash.Range, t.flash.Brightness = HEAT, 40, 14
		SoundRecipes.play("TurretLost", t.at.Position)
		jolt(1.1, t.at.Position)
		for _, group in t.loose do
			tear(t, group, 20)
		end
		for _, group in t.rest do
			tear(t, group, 24)
		end
	end
	local share = if typeof(health) == "number" then health / (t.model:GetAttribute("MaxHealth") or TurretRules.HEALTH) else 1
	local broken = if t.dead or t.packed or up < 1 then t.lost else TurretRules.broken(share)
	while t.lost < math.min(broken, #t.loose) do -- armour goes before the turret does
		t.lost += 1
		tear(t, t.loose[t.lost], 13)
		t.sparks:Emit(18)
		SoundRecipes.play("TurretBreak", t.at.Position)
	end
	local online = now >= TurretRules.FALL + TurretRules.RISE and not t.dead and not t.packed
	local power = t.model:GetAttribute("Left")
	if online then
		t.bar(share, if typeof(power) == "number" then power / (t.model:GetAttribute("Life") or 60) else nil)
	else
		t.bar(nil)
	end
	if online and typeof(power) == "number" and power <= TurretRules.WARN and power ~= t.beep then -- its last seconds
		t.beep = power
		t.flash.Color, t.flash.Range, t.flash.Brightness = HEAT, 24, 40
		SoundRecipes.play("TurretWarn", t.at.Position)
	end
	if t.look.kind == "Mortar" then
		-- points where it was told to: the server's AimAt, or a player's own while they are choosing (Mortar.client)
		local spot = t.model:GetAttribute("AimAt")
		local want, tilt = 0, TurretLook.REST
		if online and typeof(spot) == "Vector3" then
			local _, speed = MortarRules.solve(t.at.Position + TurretLook.MORTAR, spot)
			want, tilt = (TurretRules.bearing(t.at, spot)), math.deg(math.asin(speed.Unit.Y))
		end
		if not t.dead then
			t.yaw += ((want - t.yaw + 180) % 360 - 180) * math.min(1, dt * 11)
			t.pitch += (tilt - t.pitch) * math.min(1, dt * 11)
		end
	elseif online and t.look.kind == "Sam" then
		local prey = aircraft(t.at.Position)
		local want, tilt = 55 * math.sin((now - TurretRules.FALL - TurretRules.RISE) * 0.5), SamRules.IDLE -- looks round the sky
		if prey then
			local bearing, away = TurretRules.bearing(t.at, prey)
			want, tilt = bearing, math.clamp(math.deg(math.atan2(prey.Y - t.at.Position.Y - TurretLook.SAM.Y, math.max(away, 1))), SamRules.LOW, SamRules.HIGH)
		end
		if t.locked ~= (prey ~= nil) then
			t.locked = prey ~= nil
			if prey then
				SoundRecipes.play("SamLock", t.at.Position)
			end
		end
		local off = (want - t.yaw + 180) % 360 - 180
		t.yaw += math.clamp(off * math.min(1, dt * 9), -200 * dt, 200 * dt)
		t.pitch += (tilt - t.pitch) * math.min(1, dt * 5)
		local loaded = (t.model:GetAttribute("Rounds") or SamRules.TUBES) :: number
		for i, tube in t.look.guns do -- a tube glows while it holds a missile
			local glow = tube[2].part
			glow.Color = glow.Color:Lerp(if i <= loaded then CYAN else EMPTY, math.min(1, dt * (if i <= loaded then 1.5 else 12)))
		end
	elseif online and t.look.kind == "MG" then
		local aim = t.model:FindFirstChild("Target")
		local prey = if aim and aim:IsA("ObjectValue") then aim.Value else nil
		local want, tilt = TurretRules.sweep(now - TurretRules.FALL - TurretRules.RISE), -4
		if prey and prey:IsA("Model") then
			local root = prey:FindFirstChild("HumanoidRootPart") :: BasePart?
			local there = if root then root.Position else prey:GetPivot().Position
			local bearing, away = TurretRules.bearing(t.at, there)
			want, tilt = bearing, math.deg(math.atan2(there.Y - t.at.Position.Y - TurretLook.PIVOT, math.max(away, 1)))
		end
		local was = t.yaw
		t.yaw = TurretRules.turn(t.yaw, want, dt)
		if prey and math.abs(t.yaw - was) > 60 * dt and now - t.whirred > 0.9 then
			t.whirred = now
			SoundRecipes.play("TurretTurns", t.at.Position)
		end
		t.pitch += (math.clamp(tilt, -30, 30) - t.pitch) * math.min(1, dt * 10)
	end
	if t.dead then -- only the hull is left: it slumps, burns and sinks
		at = at * CFrame.new(0, -0.35 * smooth((now - t.dead) / 0.35) - 5 * smooth((now - t.dead - 2.4) / 1.5), 0) * CFrame.Angles(math.rad(7) * smooth((now - t.dead) / 0.35), 0, math.rad(-5) * smooth((now - t.dead) / 0.35))
	end
	if t.arcs and t.dome then
		if passed(TurretRules.FALL + TurretRules.RISE) then
			SoundRecipes.play("ShieldUp", t.at.Position)
		end
		t.arcs(up >= 1 and not t.dead)
		local stands = t.model:GetAttribute("Dome") == true and not t.dead
		if stands and not t.hum then
			t.hum = SoundRecipes.play("ShieldHum", t.rig, 1, 1.5)
		elseif not stands and t.hum then
			SoundRecipes.fade(t.hum, 0.5)
			t.hum = nil
		end
		t.dome(dt, t.model:GetAttribute("Dome") == true, share)
	end
	t.sight.Enabled = online and t.look.kind == "MG"
	local burning = t.dead ~= nil and now - t.dead < 2.6
	t.smoke.Rate = if burning then 26 elseif not t.dead and share < 0.45 then 9 else 0
	t.fire.Rate = if burning then 22 else 0
	t.flash.Brightness *= math.exp(-dt * (if t.dead or online and t.beep > 0 then 5 else 30))
	for i in t.kicks do
		t.kicks[i] *= math.exp(-dt * (if t.look.kind == "Mortar" then 6 elseif t.look.kind == "Sam" then 5 else 16))
	end
	t.rig.CFrame = TurretLook.pose(t.look, at, up, t.yaw, t.pitch, t.kicks)
	if t.dead then
		t.rig.CFrame = at * CFrame.new(0, 3, 0) -- the hull is what burns
	end
	t.last = now
end

RunService.Heartbeat:Connect(function(dt)
	for _, t in turrets do
		step(t, dt)
	end
end)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
remotes:WaitForChild("MortarShot").OnClientEvent:Connect(function(model: any)
	local t = if typeof(model) == "Instance" then turrets[model] else nil
	if t then
		t.kicks[1], t.flash.Color, t.flash.Brightness = 1.1, CYAN, 7
	end
end)

remotes:WaitForChild("SamShot").OnClientEvent:Connect(function(model: any, tube: any, to: any, time: any)
	local t = if typeof(model) == "Instance" then turrets[model] else nil
	if not t or typeof(to) ~= "Vector3" or typeof(time) ~= "number" or not TurretLook.TUBES[tube] then
		return
	end
	local mouth = t.rig.CFrame * CFrame.new(TurretLook.TUBES[tube] - Vector3.new(0, 0, TurretLook.TUBE))
	t.kicks[tube], t.flash.Color, t.flash.Brightness = 0.5, CYAN, 8
	t.dust:Emit(9)
	SoundRecipes.play("SamFire", mouth.Position)
	missile(mouth.Position, mouth.LookVector, to, time)
end)

remotes:WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter: any, origin: Vector3)
	local t = if typeof(shooter) == "Instance" and shooter:IsA("Model") then turrets[shooter] else nil
	if not t or typeof(origin) ~= "Vector3" or not t.muzzles[2] then
		return
	end
	local i = if (t.muzzles[1].WorldPosition - origin).Magnitude < (t.muzzles[2].WorldPosition - origin).Magnitude then 1 else 2
	t.kicks[i], t.flash.Color, t.flash.Brightness = 0.6, CYAN, 5
	Muzzle.fire(t.muzzles[i], "Fork", 1.5)
end)

CollectionService:GetInstanceAddedSignal("Turret"):Connect(add)
for _, model in CollectionService:GetTagged("Turret") do
	task.spawn(add, model)
end
Workspace:WaitForChild("Turrets").ChildRemoved:Connect(remove)
