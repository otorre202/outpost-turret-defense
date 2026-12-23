--!strict
-- Turrets as you see and hear them: the pod coming down and unfolding, the sweep, the bolts and the wreck.
-- The server owns every turret (TurretService); this follows its model's attributes and runs the same aim (TurretRules).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local CYAN, HEAT = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local DROP, SEEN = 260, 1 -- studs up, and seconds before the hit, when the pod comes into view
local BLOW = 0.3 -- seconds after the hit: the pod bursts and the turret unfolds
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

type Turret = {
	model: Model, look: TurretLook.Look, at: CFrame, born: number, last: number, yaw: number, pitch: number, kicks: { number }, dead: number?,
	rig: BasePart, sight: Beam, spot: { Beam }, spotLight: PointLight, muzzles: { Attachment }, flash: PointLight, dust: ParticleEmitter, sparks: ParticleEmitter, smoke: ParticleEmitter, fire: ParticleEmitter,
}
local turrets: { [Model]: Turret } = {}
local jolt = 0 -- studs the camera is thrown by a landing near you

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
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
	local look = TurretLook.build(1, true)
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

	local gunFlash = (ReplicatedStorage :: any).GunneryAssets.PlasmaMG:FindFirstChild("Muzzle", true)
	local muzzles = {}
	for i, side in { 1, -1 } do
		local m = point(TurretLook.MUZZLE * Vector3.new(side, 0, 1) + Vector3.new(0, TurretLook.MUZZLE.Y - TurretLook.PIVOT, 0), rig)
		for _, name in { "Flash", "PlasmaSparks" } do
			local fx = gunFlash and gunFlash:FindFirstChild(name)
			if fx then
				local copy = fx:Clone() :: ParticleEmitter
				copy.Enabled, copy.Parent = false, m
			end
		end
		muzzles[i] = m
	end
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness, flash.Parent = CYAN, 16, 0, rig

	look.model.Parent = Workspace
	turrets[model] = {
		model = model, look = look, at = at, born = born, last = Workspace:GetServerTimeNow() - born, yaw = 0, pitch = 0, kicks = { 0, 0 }, dead = nil,
		rig = rig, sight = sight, spot = spot, spotLight = spotLight, muzzles = muzzles, flash = flash,
		dust = emitter(base, SMOKE, {
			Size = NumberSequence.new(3, 11), Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(9, 26), SpreadAngle = Vector2.new(75, 75), Drag = 3, Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30), Color = ColorSequence.new(Color3.fromRGB(96, 84, 78)), LightInfluence = 1, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		}),
		sparks = emitter(rig, "rbxasset://textures/particles/sparkles_main.dds", {
			Size = NumberSequence.new(0.45, 0), Lifetime = NumberRange.new(0.3, 0.9), Speed = NumberRange.new(14, 34), SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -50, 0), Color = ColorSequence.new(HEAT), LightEmission = 1, LightInfluence = 0,
		}),
		smoke = emitter(rig, SMOKE, {
			Size = NumberSequence.new(1.4, 6), Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(14, 14), Acceleration = Vector3.new(1.5, 2, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
			Color = ColorSequence.new(Color3.fromRGB(38, 36, 38)), LightInfluence = 0.8, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.6, 0.65), NumberSequenceKeypoint.new(1, 1) }),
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
		t.look.model:Destroy()
	end
end

local function near(at: Vector3): number -- 1 on top of it, 0 from 90 studs
	local camera = Workspace.CurrentCamera
	return if camera then math.clamp(1 - (camera.CFrame.Position - at).Magnitude / 90, 0, 1) else 0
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
	if passed(hit - SEEN) then
		SoundRecipes.play("TurretIncoming", t.at.Position)
	end
	if passed(hit) then
		t.dust:Emit(34)
		SoundRecipes.play("TurretLand", t.at.Position)
		jolt = math.max(jolt, 0.9 * near(t.at.Position))
	end
	if passed(open) then
		t.sparks:Emit(26)
		t.dust:Emit(22) -- hides the pod turning into the turret
		t.flash.Color, t.flash.Brightness = HEAT, 9 -- explosive bolts
		SoundRecipes.play("TurretRise", t.at.Position)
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
				p.Material, p.Color = Enum.Material.Glass, Color3.fromRGB(14, 30, 34)
			end
		end
		t.sparks:Emit(60)
		t.dust:Emit(16)
		t.flash.Color, t.flash.Range, t.flash.Brightness = HEAT, 40, 14
		SoundRecipes.play("TurretLost", t.at.Position)
		jolt = math.max(jolt, 0.7 * near(t.at.Position))
	end
	local online = now >= TurretRules.FALL + TurretRules.RISE and not t.dead
	if online then
		local aim = t.model:FindFirstChild("Target")
		local prey = if aim and aim:IsA("ObjectValue") then aim.Value else nil
		local want, tilt = TurretRules.sweep(now - TurretRules.FALL - TurretRules.RISE), -4
		if prey and prey:IsA("Model") then
			local root = prey:FindFirstChild("HumanoidRootPart") :: BasePart?
			local there = if root then root.Position else prey:GetPivot().Position
			local bearing, away = TurretRules.bearing(t.at, there)
			want, tilt = bearing, math.deg(math.atan2(there.Y - t.at.Position.Y - TurretLook.PIVOT, math.max(away, 1)))
		end
		t.yaw = TurretRules.turn(t.yaw, want, dt)
		t.pitch += (math.clamp(tilt, -30, 30) - t.pitch) * math.min(1, dt * 10)
	elseif t.dead then
		t.pitch += (-16 - t.pitch) * math.min(1, dt * 5) -- the guns drop
		at -= Vector3.new(0, 7 * smooth((now - t.dead - 2.4) / 1.5), 0)
	end
	t.sight.Enabled = online
	local hurt = if typeof(health) == "number" then health / (t.model:GetAttribute("MaxHealth") or TurretRules.HEALTH) else 1
	local burning = t.dead ~= nil and now - t.dead < 2.6
	t.smoke.Rate = if burning then 26 elseif not t.dead and hurt < 0.45 then 9 else 0
	t.fire.Rate = if burning then 22 else 0
	t.flash.Brightness *= math.exp(-dt * (if t.dead then 5 else 30))
	for i = 1, 2 do
		t.kicks[i] *= math.exp(-dt * 16)
	end
	t.rig.CFrame = TurretLook.pose(t.look, at, up, t.yaw, t.pitch, t.kicks)
	t.last = now
end

RunService.Heartbeat:Connect(function(dt)
	for _, t in turrets do
		step(t, dt)
	end
end)

-- Only moves the view, never turns it: the camera script starts each frame from where it last looked.
RunService:BindToRenderStep("TurretJolt", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if jolt > 0.01 and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") then
		local t = os.clock() * 38
		(Workspace.CurrentCamera :: Camera).CFrame += Vector3.new(math.noise(t, 1), math.noise(t, 2) * 1.4, math.noise(t, 3)) * jolt
	end
	jolt *= math.exp(-dt * 7)
end)

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter: any, origin: Vector3)
	local t = if typeof(shooter) == "Instance" and shooter:IsA("Model") then turrets[shooter] else nil
	if not t or typeof(origin) ~= "Vector3" then
		return
	end
	local i = if (t.muzzles[1].WorldPosition - origin).Magnitude < (t.muzzles[2].WorldPosition - origin).Magnitude then 1 else 2
	t.kicks[i], t.flash.Color, t.flash.Brightness = 0.6, CYAN, 5
	for _, fx in t.muzzles[i]:GetChildren() do
		if fx:IsA("ParticleEmitter") then
			fx:Emit(5)
		end
	end
end)

CollectionService:GetInstanceAddedSignal("Turret"):Connect(add)
for _, model in CollectionService:GetTagged("Turret") do
	task.spawn(add, model)
end
Workspace:WaitForChild("Turrets").ChildRemoved:Connect(remove)
