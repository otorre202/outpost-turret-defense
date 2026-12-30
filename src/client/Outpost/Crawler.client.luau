--!strict
-- The crawler as you see it (server/Crawler has only boxes): its legs find the ground by themselves and stay where they stand
-- (CrawlerRules), the eye opens before it fires, a red ring shows where a leg comes down, reactors blow, and the end. Each client draws
-- its own; only the slam's place and time are the server's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("CrawlerRules"))
local TankRules = require(Shared.Rules:WaitForChild("TankRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local CrawlerLook = require(script.Parent:WaitForChild("CrawlerLook"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local blast = require(script.Parent:WaitForChild("Blast"))
local Burning = require(script.Parent:WaitForChild("Burning"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local mark = require(script.Parent:WaitForChild("InterceptMarker"))
local Ring = require(script.Parent:WaitForChild("Ring"))
local Sheets = require(script.Parent:WaitForChild("Sheets"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("HoverTank")
local state = ReplicatedStorage:WaitForChild("GameState")

local V = Vector3.new
local FLAT = V(1, 0, 1)
local WRECK = 20 -- seconds the pieces lie there
local DROP = 0.16 -- seconds a slamming leg takes to come down
local OVER = 13 -- studs it hangs over you before that

type Beast = {
	model: Model, body: BasePart, look: CrawlerLook.Look, at: CFrame, move: Vector3, legs: { Rules.Leg }, dip: number, open: number, broken: { [number]: boolean },
	heart: BasePart, lamp: PointLight, line: Beam, tip: Attachment, smoke: ParticleEmitter, flame: ParticleEmitter, charged: boolean,
	slam: number?, leg: number?, lifted: Vector3, spot: BasePart, rim: Ring.Ring, closing: Ring.Ring,
}
local beasts: { [Instance]: Beast } = {}

local params = RaycastParams.new()
params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
local function ground(at: Vector3): Vector3
	local hit = Workspace:Raycast(V(at.X, at.Y + 14, at.Z), V(0, -50, 0), params)
	return if hit then hit.Position else V(at.X, at.Y - Rules.HIGH, at.Z)
end

local function ghost(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.CastShadow, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Parent = name, size, 1, false, true, false, false, false, parent
	return p
end

-- A foot comes down: dust, a thud, and the ground shakes.
local function thud(at: Vector3, force: number)
	local spot = ghost("Step", V(3, 0.5, 3), Workspace)
	spot.Position = at
	Sheets.emitter(spot, Sheets.SMOKE, {
		EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(8, 180), Lifetime = NumberRange.new(0.9, 1.6), Speed = NumberRange.new(7 * force, 13 * force), Drag = 3.5, Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new(1.6 * force, 5 * force), Color = ColorSequence.new(Color3.fromRGB(214, 176, 146)), LightInfluence = 1, Transparency = NumberSequence.new(0.45, 1),
	}):Emit(math.ceil(7 * force))
	jolt(0.3 * force, at, 70 * force)
	SoundRecipes.play("TurretLand", at, 0.4 * force)
	task.delay(2, spot.Destroy, spot)
end

-- How much is left of it: over its back, but never off the screen when it stands close, nor in the mission's plate.
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder, gui.Enabled, gui.Parent = "Boss", false, true, 6, false, Players.LocalPlayer:WaitForChild("PlayerGui")
local holder, scale = Instance.new("Frame"), Instance.new("UIScale")
holder.AnchorPoint, holder.Size, holder.BackgroundTransparency, holder.Parent = Vector2.new(0.5, 1), UDim2.fromOffset(260, 36), 1, gui
scale.Parent = holder
Holo.haze(holder, 0.3)
local name = Instance.new("TextLabel")
name.FontFace, name.TextSize, name.Text, name.TextColor3, name.TextStrokeTransparency, name.BackgroundTransparency, name.Size, name.Parent = Fonts.display(), 17, "CRAWLER", Color3.fromRGB(239, 245, 249), 0.5, 1, UDim2.new(1, 0, 0, 20), holder
local track = Instance.new("Frame")
track.Position, track.Size, track.BackgroundTransparency, track.Parent = UDim2.fromOffset(0, 24), UDim2.fromOffset(260, 10), 1, holder
local bar = Holo.bar(track, 20, 260, 10)
local function showBar(at: Vector3, share: number)
	local camera = Workspace.CurrentCamera :: Camera
	local screen, spot = camera.ViewportSize, camera:WorldToViewportPoint(at)
	gui.Enabled = spot.Z > 0 and spot.X > 0 and spot.X < screen.X and Players.LocalPlayer:GetAttribute("Aboard") == false
	scale.Scale = Marker.scale(screen)
	holder.Position = UDim2.fromOffset(math.clamp(spot.X, screen.X * 0.25, screen.X * 0.75), math.clamp(spot.Y, screen.Y * 0.32, screen.Y * 0.8))
	bar(share, if share <= Rules.RAGE then Holo.HEAT else CrawlerLook.RED)
end

local function add(model: Instance)
	if not model:IsA("Model") or model.Name ~= "Crawler" or beasts[model] then
		return
	end
	local body = model:WaitForChild("Body", 5)
	if not body or not body:IsA("BasePart") then
		return
	end
	local look = CrawlerLook.new(kit)
	local at = body.CFrame * CFrame.new(-Rules.BOXES.Body.at)
	local heart = ghost("Heart", V(6, 2, 6), look.model)
	heart.CFrame = at
	mark(model, heart, 17)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Parent = CrawlerLook.RED, 24, 1, heart
	local from, tip, vent, line = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	from.Position, vent.Position = Rules.BOXES.Eye.at - V(0, 0, 1.6), V(0, 3, 2)
	from.Parent, tip.Parent, vent.Parent = heart, heart, heart
	line.Attachment0, line.Attachment1, line.FaceCamera, line.LightEmission, line.LightInfluence, line.Color, line.Enabled, line.Parent = from, tip, true, 1, 0, ColorSequence.new(CrawlerLook.RED), false, heart
	local flame, smoke = Burning.emitters(vent, 3.4)
	local spot = ghost("Slam", V(1, 1, 1), look.model)

	look.model.Parent = model -- so the flash of a hit finds it
	beasts[model] = {
		model = model, body = body, look = look, at = at, move = Vector3.zero, legs = Rules.legs(at, ground), dip = 0, open = 0, broken = {},
		heart = heart, lamp = lamp, line = line, tip = tip, smoke = smoke, flame = flame, charged = false,
		slam = nil, leg = nil, lifted = Vector3.zero, spot = spot, rim = Ring.new(spot, 0.9, CrawlerLook.RED, 0.6), closing = Ring.new(spot, 0.5, CrawlerLook.HOT, 0.7),
	}
	local b = beasts[model]
	b.rim.fade(0)
	b.closing.fade(0)
	SoundRecipes.play("TankStunned", heart, 1.4)
end

local function loose(p: CrawlerLook.Piece, speed: Vector3, spin: number, life: number)
	if p.gone then
		return
	end
	p.gone = true
	CrawlerLook.dark(p)
	for _, part in p.parts do
		local skin = part:FindFirstChildOfClass("SurfaceAppearance")
		if skin then
			skin.Color = Color3.fromRGB(120, 108, 102) -- scorched
		end
	end
	Debris.throw(p.parts, speed, V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit * spin, life)
end

local function finish(b: Beast)
	beasts[b.model] = nil
	local look, at = b.look, b.at
	look.model.Parent = Workspace -- the server takes its model away soon
	b.line.Enabled, b.lamp.Enabled, b.smoke.Rate, b.flame.Rate = false, false, 0, 0
	b.rim.fade(0)
	b.closing.fade(0)
	gui.Enabled = false
	CrawlerLook.dark(look.eye)
	local feet = {}
	for i, leg in b.legs do
		feet[i] = ground(leg.foot)
	end
	-- it goes down on its knees, something bursts in it three times, and then all of it
	SoundRecipes.play("TankStunned", at.Position, 1.3)
	local began, burst = os.clock(), 0
	local loop
	loop = RunService.PreRender:Connect(function()
		local t = os.clock() - began
		local sink = math.min(1, t / 1.1) ^ 2
		look.pose(at * CFrame.new(0, -5 * sink, 0) * CFrame.Angles(0.12 * math.sin(t * 21) * (1 - sink) + 0.2 * sink, 0, 0.16 * sink), feet, 1)
		if burst < 3 and t > 0.15 + 0.35 * burst then
			burst += 1
			local hip = at * (Rules.HIPS[burst] + V(0, 1 - 4 * sink, 0))
			blast(hip, 7, false, true)
			loose(look.plates[burst], (hip - at.Position).Unit * 16 + V(0, 18, 0), 6, WRECK - 6)
		end
		if t < 1.35 then
			return
		end
		loop:Disconnect()
		local heart = at.Position - V(0, 4, 0)
		SoundRecipes.play("TankLost", heart, 1.3)
		blast(heart, 20, false, true, "Fuel")
		jolt(2.4, heart, 260)
		loose(look.body, V(0, 26, 0), 1.2, WRECK)
		loose(look.eye, at.LookVector * 24 + V(0, 34, 0), 7, WRECK - 3)
		Burning.trail(look.body.parts[1], 5, 2)
		for _, lid in look.lids do
			loose(lid, at.LookVector * 18 + V(0, 22 + 10 * math.random(), 0), 9, WRECK - 5)
		end
		for i = 1, 3 do
			local out = ((at * Rules.HIPS[i] - at.Position) * FLAT).Unit
			loose(look.cores[i], out * 12 + V(0, 40, 0), 6, WRECK - 7)
			loose(look.uppers[i], out * 22 + V(0, 24, 0), 3, WRECK - 1)
			loose(look.knees[i], out * 26 + V(0, 30, 0), 6, WRECK - 5)
			loose(look.lowers[i], out * 14 + V(0, 12, 0), 2, WRECK - 1)
			loose(look.feet[i], out * 6 + V(0, 8, 0), 3, WRECK - 3)
		end
		Burning.leave(ground(at.Position) + V(0, 2.5, 0), 9, WRECK, true)
		task.delay(WRECK + 6, look.model.Destroy, look.model)
	end)
end

-- The leg that goes up over somebody and comes down where the ring is. Returns the leg that is busy.
local function slamming(b: Beast): number?
	local when, where, which = b.model:GetAttribute("Slam"), b.model:GetAttribute("SlamAt"), b.model:GetAttribute("SlamLeg")
	if typeof(when) == "number" and typeof(where) == "Vector3" and typeof(which) == "number" and when ~= b.slam then
		b.slam, b.leg = when, which
		b.lifted, b.legs[which].to = b.legs[which].foot, where
		b.spot.CFrame = CFrame.new(where)
		b.rim.move(Rules.SLAM.radius)
		SoundRecipes.play("TankTurret", b.heart, 1.4)
	end
	local i = b.leg
	if not i or not b.slam then
		return nil
	end
	local leg, left = b.legs[i], b.slam - Workspace:GetServerTimeNow()
	if b.model:GetAttribute("Stunned") and left > 0 then -- you stopped it
		b.leg = nil
		Rules.send(leg, Rules.home(b.at, i, ground))
	elseif left <= 0 then
		b.leg = nil
		leg.foot, leg.from, leg.u = leg.to, leg.to, 1
		thud(leg.to, 2)
		jolt(1.3, leg.to, 60)
	else
		local over = leg.to + V(0, OVER, 0)
		local up = math.clamp(1 - (left - DROP) / (Rules.SLAM.wind - DROP), 0, 1)
		leg.u = 0
		leg.foot = if left > DROP then b.lifted:Lerp(over, 1 - (1 - up) ^ 3) else leg.to:Lerp(over, (left / DROP) ^ 0.5)
		b.rim.fade(0.9)
		b.closing.fade(0.7)
		b.closing.move(Rules.SLAM.radius * math.clamp(1 - left / Rules.SLAM.wind, 0.05, 1))
		return i
	end
	b.rim.fade(0)
	b.closing.fade(0)
	return nil
end

local function draw(b: Beast, dt: number)
	local want = b.body.CFrame * CFrame.new(-Rules.BOXES.Body.at)
	local place, move = TankRules.follow(b.at.Position, b.move, want.Position, dt)
	b.at, b.move = b.at.Rotation:Lerp(want.Rotation, 1 - math.exp(-6 * dt)) + place, move
	local held = slamming(b)
	local landed = Rules.walk(b.legs, b.at, move * FLAT, dt, ground, held)
	if landed then
		thud(b.legs[landed].foot, 1)
		b.dip = 0.5
	end
	b.dip *= math.exp(-6 * dt)

	-- the body leans away from the leg it lifts
	local now, lean = os.clock(), Vector3.zero
	local feet = {}
	for i, leg in b.legs do
		feet[i] = leg.foot
		if leg.u < 1 then
			local hip = Rules.HIPS[i] * FLAT
			lean -= hip.Unit * (if held == i then 0.13 else 0.05 * math.sin(math.pi * leg.u))
		end
	end
	local stunned = b.model:GetAttribute("Stunned") == true
	local shiver = if stunned then 0.03 * math.sin(now * 37) else 0
	local frame = b.at * CFrame.new(0, 0.2 * math.sin(now * 1.9) - b.dip, 0) * CFrame.Angles(-lean.Z + shiver, 0, lean.X + shiver)

	-- the eye: open before it fires, and while it is down
	local charge = b.model:GetAttribute("Charge")
	local left = if typeof(charge) == "number" then charge - Workspace:GetServerTimeNow() else nil
	if left and not b.charged then
		SoundRecipes.play("TankCharge", b.heart, 1.3)
	end
	b.charged = left ~= nil
	local full = if left then math.clamp(1 - left / Rules.CHARGE, 0, 1) else 0
	b.open += ((if left then 1 elseif stunned then 0.7 else 0.25) - b.open) * (1 - math.exp(-9 * dt))
	b.look.pose(frame, feet, b.open)
	b.heart.CFrame = frame
	CrawlerLook.light(b.look.eye, if stunned and now % 0.3 < 0.12 then CrawlerLook.AMBER else CrawlerLook.RED:Lerp(CrawlerLook.HOT, 0.85 * full))
	b.lamp.Brightness = 1 + 4 * full
	local aimed = b.model:FindFirstChild("Target")
	local prey = if aimed and aimed:IsA("ObjectValue") then aimed.Value else nil
	b.line.Enabled = left ~= nil and prey ~= nil and prey:IsA("Model")
	if b.line.Enabled and prey and prey:IsA("Model") then
		b.tip.WorldPosition = prey:GetPivot().Position
		b.line.Width0, b.line.Width1, b.line.Transparency = 0.1 + 0.2 * full, 0.1 + 0.1 * full, NumberSequence.new(0.7 - 0.5 * full)
	end

	-- what you did to it
	for i = 1, 3 do
		if b.model:GetAttribute("Broken" .. i) then
			if not b.broken[i] then
				b.broken[i] = true
				local at = frame * Rules.BOXES["Core" .. i].at
				blast(at, 9, false, true)
				SoundRecipes.play("TankPlate", at)
				CrawlerLook.dark(b.look.cores[i])
				CrawlerLook.dark(b.look.uppers[i])
				loose(b.look.plates[i], ((at - frame.Position) * FLAT).Unit * 18 + V(0, 20, 0), 6, 10)
			end
		else
			CrawlerLook.light(b.look.cores[i], CrawlerLook.AMBER:Lerp(CrawlerLook.HOT, 0.25 + 0.25 * math.sin(now * 4 + i * 2)))
		end
	end
	local share = (b.model:GetAttribute("Health") or 1) :: number
	b.smoke.Rate, b.flame.Rate = if share < 0.6 then 12 else 0, if share < Rules.RAGE then 16 else 0
	showBar(b.at.Position + V(0, 13, 0), share)
	if b.model:GetAttribute("Dead") then
		finish(b)
	end
end

RunService.PreRender:Connect(function(dt)
	if not state:GetAttribute("Paused") then
		for _, b in beasts do
			draw(b, math.min(dt, 0.1))
		end
	end
end)

local armor = Workspace:WaitForChild("EnemyArmor")
armor.ChildAdded:Connect(add)
armor.ChildRemoved:Connect(function(model)
	local b = beasts[model]
	beasts[model] = nil
	if b then -- the mission is over
		b.look.model:Destroy()
		gui.Enabled = false
	end
end)
for _, model in armor:GetChildren() do
	task.spawn(add, model)
end
