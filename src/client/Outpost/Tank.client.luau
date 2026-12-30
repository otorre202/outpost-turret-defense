--!strict
-- Draws the enemy's hover tanks for every model in Workspace.EnemyArmor (server/Tanks): the ride on its lift pads, the dust, the turret
-- that follows its prey, the red line before a salvo and the shells. Side plates come off as it takes damage; when it is finished it
-- goes one of three ways (TankRules.fate): its turret flies, it digs its nose in, or it burns out from inside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("TankRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local blast = require(script.Parent:WaitForChild("Blast"))
local Burning = require(script.Parent:WaitForChild("Burning"))
local Debris = require(script.Parent:WaitForChild("Debris"))
local Rubble = require(script.Parent:WaitForChild("Rubble"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("HoverTank")
local state = ReplicatedStorage:WaitForChild("GameState")

local V, turn = Vector3.new, CFrame.Angles
local RED, WHITE = Color3.fromRGB(255, 62, 38), Color3.fromRGB(255, 214, 190)
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local WRECK, BURNS = 22, 22 -- seconds the pieces lie there, and the fire on the hull: it burns until it sinks
local FLIGHT = 2.7 -- seconds the turret is in the air
local BACK = 1.1 -- studs a gun slides back

type Group = { parts: { BasePart }, rel: { CFrame }, at: CFrame, gone: boolean? } -- at: from the hull, the turret or a gun
type Look = { model: Model, hull: Group, engine: Group, plates: { Group }, lifts: { Group }, turret: Group, guns: { [number]: Group }, pods: { Group } }
type Tank = {
	model: Model, body: BasePart, look: Look, at: CFrame, yaw: number, tilt: number, kicks: { [number]: number }, lean: number, move: Vector3, speed: Vector3, -- move: right now; speed: the same, slower
	lost: number, dead: boolean,
	heart: BasePart, lamp: PointLight, wash: ParticleEmitter, smoke: ParticleEmitter, flame: ParticleEmitter, lines: { Beam }, ends: { Attachment }, starts: { Attachment }, drive: SoundRecipes.Handle, charged: boolean, whirred: number,
}
local tanks: { [Instance]: Tank } = {}

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
end

local function build(): Look
	local model = Instance.new("Model")
	model.Name = "TankLook"
	local function group(name: string, at: CFrame): Group
		local g: Group = { parts = {}, rel = {}, at = at }
		for _, piece in { name, name .. "Glow" } do
			local src = kit:FindFirstChild(piece)
			if src and src:IsA("BasePart") then
				local p = src:Clone()
				still(p)
				p.CastShadow, p.Parent = not piece:find("Glow"), model
				table.insert(g.parts, p)
				table.insert(g.rel, src.PivotOffset:Inverse())
			end
		end
		return g
	end
	local look: Look = {
		model = model, hull = group("Hull", CFrame.identity), engine = group("Engine", CFrame.identity),
		plates = { group("Plate", CFrame.new(-4.15, 0, 0.33)), group("Plate", CFrame.new(4.15, 0, 0.33) * turn(0, math.pi, 0)) },
		lifts = {}, turret = group("Turret", CFrame.new(Rules.RING)), guns = {}, pods = {},
	}
	for _, side in { -1, 1 } do
		look.guns[side] = group("Gun", CFrame.new(Rules.GUN * V(side, 1, 1)))
		table.insert(look.pods, group("Pod", CFrame.new(3.95 * side, 1.55, 1.75) * turn(math.rad(14), 0, 0)))
		for _, z in { -6.3, -3.7, 4, 6.5 } do
			table.insert(look.lifts, group("Repulsor", CFrame.new(3.8 * side, 0.42, z)))
		end
	end
	return look
end

local parts, places = {} :: { BasePart }, {} :: { CFrame } -- everything that moves this frame, in one go
local function put(g: Group, frame: CFrame)
	if not g.gone then
		for i, p in g.parts do
			table.insert(parts, p)
			table.insert(places, frame * g.rel[i])
		end
	end
end

-- Off it comes. Groups thrown together stay together.
local function throw(list: { Group }, speed: Vector3, spin: number, life: number)
	local loose = {}
	for _, g in list do
		if not g.gone then
			g.gone = true
			for _, p in g.parts do
				if p.Name:find("Glow") then -- no power
					p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(46, 14, 12)
				end
				local skin = p:FindFirstChildOfClass("SurfaceAppearance")
				if skin then
					skin.Color = Color3.fromRGB(120, 108, 102) -- scorched
				end
				table.insert(loose, p)
			end
		end
	end
	if loose[1] then
		Debris.throw(loose, speed, V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit * spin, life)
	end
end

local mark = require(script.Parent:WaitForChild("InterceptMarker"))
local function add(model: Instance)
	if model.Name ~= "Tank" then -- the crawler is drawn by Crawler.client
		return
	end
	local body = model:WaitForChild("Body", 5)
	local top = model:WaitForChild("Top", 5)
	if not (model:IsA("Model") and body and body:IsA("BasePart") and top and top:IsA("BasePart")) or tanks[model] then
		return
	end
	body.CanCollide, top.CanCollide = true, true -- you can't walk through it; for the troopers' paths it isn't there
	local look = build()
	local heart = Instance.new("Part") -- carries the light, the noise, the dust and the lines
	heart.Name, heart.Size, heart.Transparency, heart.CastShadow, heart.CFrame = "Heart", V(9, 1, 16), 1, false, body.CFrame
	still(heart)
	heart.Parent = look.model
	mark(model, heart, 9)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Parent = RED, 16, 0.8, heart
	local wash = Instance.new("ParticleEmitter")
	wash.Texture, wash.Rate, wash.Lifetime, wash.Speed, wash.EmissionDirection, wash.SpreadAngle, wash.Drag = PUFF, 0, NumberRange.new(0.8, 1.6), NumberRange.new(9, 17), Enum.NormalId.Right, Vector2.new(8, 180), 1.8
	wash.Size, wash.Rotation, wash.RotSpeed = NumberSequence.new(1.6, 6.5), NumberRange.new(0, 360), NumberRange.new(-40, 40)
	wash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.7), NumberSequenceKeypoint.new(1, 1) })
	wash.Color, wash.LightInfluence, wash.Parent = ColorSequence.new(Color3.fromRGB(150, 122, 100)), 1, heart
	local vent = Instance.new("Attachment")
	vent.Position, vent.Parent = V(0, 3, 6), heart
	local flame, smoke = Burning.emitters(vent, 2.6)
	local lines, starts, ends = {}, {}, {}
	for i = 1, 2 do
		local a, b, line = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Parent, b.Parent = heart, heart
		line.Attachment0, line.Attachment1, line.FaceCamera, line.Width0, line.Width1, line.LightEmission, line.LightInfluence = a, b, true, 0.12, 0.12, 1, 0
		line.Color, line.Enabled, line.Parent = ColorSequence.new(RED), false, heart
		starts[i], ends[i], lines[i] = a, b, line
	end
	look.model.Parent = model -- so the flash of a hit finds it
	local drive = SoundRecipes.play("TankDrive", heart, 1, 1.5)
	tanks[model] = {
		model = model, body = body, look = look, at = body.CFrame * CFrame.new(-Rules.HULL.at), yaw = 0, tilt = 0, kicks = { [-1] = 0, [1] = 0 }, lean = 0, move = Vector3.zero, speed = Vector3.zero, lost = 0, dead = false,
		heart = heart, lamp = lamp, wash = wash, smoke = smoke, flame = flame, lines = lines, starts = starts, ends = ends, drive = drive, charged = false, whirred = 0,
	}
	model:GetAttributeChangedSignal("Stunned"):Connect(function()
		if model:GetAttribute("Stunned") then
			SoundRecipes.play("TankStunned", heart)
		end
	end)
end

-- Everything where it hangs. ring: the turret's frame; droop: its guns, up (degrees); lean: the lift pads.
local function arrange(t: Tank, hull: CFrame, ring: CFrame, droop: number, lean: number)
	local look = t.look
	put(look.hull, hull)
	put(look.engine, hull)
	for _, g in look.plates do
		put(g, hull * g.at)
	end
	for _, g in look.lifts do
		put(g, hull * g.at * turn(math.rad(lean), 0, 0))
	end
	put(look.turret, ring)
	for _, g in look.pods do
		put(g, ring * g.at)
	end
	for side, g in look.guns do
		put(g, ring * g.at * turn(math.rad(droop), 0, 0) * CFrame.new(0, 0, t.kicks[side] * BACK))
	end
end

-- Off the side it hangs on.
local function side(at: CFrame, g: Group, push: number): Vector3
	local out = at:VectorToWorldSpace(g.at.Position * V(1, 0, 0.3))
	return (if out.Magnitude > 0.5 then out.Unit else Vector3.xAxis) * push + V(0, 10 + 8 * math.random(), 0)
end

local function shed(t: Tank, every: number) -- some of its pads
	for i, g in t.look.lifts do
		if i % every == 1 then
			throw({ g }, side(t.at, g, 14 + 10 * math.random()), 9, WRECK - 6 + 3 * math.random())
		end
	end
end

-- Moves the wreck for `seconds`, then lets it lie there. pose: its hull and its turret, from the seconds gone.
local function act(t: Tank, seconds: number, pose: (u: number) -> (CFrame, CFrame, number), done: () -> ())
	local gone = 0
	local loop
	loop = RunService.PreRender:Connect(function(dt)
		if state:GetAttribute("Paused") then
			return
		end
		gone = math.min(gone + math.min(dt, 0.1), seconds)
		table.clear(parts)
		table.clear(places)
		local hull, ring, droop = pose(gone)
		arrange(t, hull, ring, droop, 0)
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		if gone >= seconds then
			loop:Disconnect()
			done()
		end
	end)
end

local function pops(at: CFrame) -- and again, from inside
	for i = 1, 3 do
		task.delay(0.5 * i + 0.3 * math.random(), blast, at * V(math.random(-4, 4), 3, math.random(-6, 6)), 6, false, true)
	end
end

local FATES: { [string]: (t: Tank) -> () } = {}

-- Something big hit it standing: it drops, and its ammunition throws the turret into the air.
function FATES.Toss(t: Tank)
	local look, at = t.look, t.at
	SoundRecipes.play("TankLost", at.Position)
	blast(at * V(0, 3, 2), 12, false, true, "Fuel")
	jolt(1.4, at.Position, 170)
	for _, g in look.plates do
		throw({ g }, side(at, g, 20), 5, WRECK - 4 + 3 * math.random())
	end
	shed(t, 2)
	throw({ look.hull, look.engine, table.unpack(look.lifts) }, Vector3.zero, 0.01, WRECK) -- it drops where it stands
	Burning.leave(at.Position + V(0, 3.2 - Rules.HOVER, 0), 7, BURNS, true)
	task.delay(0.35, function() -- and now the ammunition
		blast(at * V(0, 4.5, 0.5), 16, false, true, "Fuel")
		jolt(1.8, at.Position, 200)
		local lean = at:VectorToWorldSpace(V(math.random() - 0.5, 0, 0.6)).Unit
		throw({ look.turret, look.guns[-1], look.guns[1], look.pods[1], look.pods[2] }, V(0, 56, 0) + lean * 8, 3.2, WRECK - 2)
		Burning.trail(look.turret.parts[1], 4.5, FLIGHT)
		pops(at)
	end)
end

-- Hit on the move: the front pads die, it ploughs in nose first and slews round, and its engine is torn off over the back.
function FATES.Nose(t: Tank)
	local look, at, yaw, tilt = t.look, t.at, t.yaw, t.tilt
	local speed = t.speed * V(1, 0, 1)
	local way = if speed.Magnitude > 2 then speed.Unit else at.LookVector
	local far, slew = math.min(speed.Magnitude, Rules.SPEED) * 0.55, (if math.random() < 0.5 then -1 else 1) * (18 + 10 * math.random())
	local bow = if way:Dot(at.LookVector) >= 0 then -1 else 1 -- backing off, it is the other end
	SoundRecipes.play("TankNose", at.Position)
	blast(at * V(0, 2, 7 * bow), 10, false, true)
	jolt(1.2, at.Position, 170)
	shed(t, 4)
	local function pose(u: number): (CFrame, CFrame, number)
		local s = math.clamp(u / 0.85, 0, 1)
		local dug, ran = math.min(u / 0.22, 1) ^ 2, 1 - (1 - s) ^ 2.2
		local back = 0.35 * math.exp(-6 * math.max(u - 0.22, 0)) * math.sin(math.min(math.max(u - 0.22, 0) * 14, math.pi)) -- it rebounds once
		local hull = (at.Rotation + at.Position + way * far * ran - V(0, 0.5 * dug, 0)) * turn(0, math.rad(slew * ran), 0) * turn(math.rad((12 * dug - 8 * back) * bow), 0, math.rad(-0.28 * slew * ran))
		return hull, hull * look.turret.at * turn(0, math.rad(yaw + slew * 1.4 * ran), 0), tilt + (-11 - tilt) * s
	end
	local color = Color3.fromRGB(116, 92, 74)
	for k = 0, 6 do -- the furrow
		task.delay(0.12 + k * 0.1, function()
			local hull = pose(0.12 + k * 0.1)
			local front = hull * V(3 * (math.random() - 0.5), 0, 8.5 * bow)
			local floor = V(front.X, at.Position.Y - Rules.HOVER, front.Z)
			Rubble.spray(floor, 5, 1.1, 24, color, 2)
		end)
	end
	act(t, 0.85, pose, function()
		local hull = pose(0.85)
		blast(hull * V(0, 3, -5 * bow), 15, false, true, "Fuel")
		jolt(1.6, hull.Position, 200)
		throw({ look.engine }, V(0, 30, 0) - way * 16, 3, WRECK - 3)
		if look.engine.parts[1] then
			Burning.trail(look.engine.parts[1], 3.6, 1.6)
		end
		for _, g in look.plates do
			throw({ g }, side(hull, g, 13), 5, WRECK - 4 + 3 * math.random())
		end
		throw({ look.hull, look.turret, look.guns[-1], look.guns[1], look.pods[1], look.pods[2], table.unpack(look.lifts) }, Vector3.zero, 0.01, WRECK)
		Burning.leave((hull * CFrame.new(0, 1.5, 4)).Position, 6.5, BURNS, true)
	end)
end

-- Shot to bits: it settles, fire hisses out of every hatch, and what is inside goes. The turret only jumps and slumps.
function FATES.Cook(t: Tank)
	local look, at, yaw, tilt = t.look, t.at, t.yaw, t.tilt
	local WAIT, JUMP = 1.45, 0.42
	SoundRecipes.play("TankCook", at.Position)
	blast(at * V(1.5, 4, 3), 8, false, true)
	jolt(0.8, at.Position, 150)
	local list = if math.random() < 0.5 then -1 else 1
	local function hull(u: number): CFrame
		local s = math.min(u / 0.5, 1) ^ 2
		return at * CFrame.new(0, -Rules.HOVER * 0.8 * s, 0) * turn(math.rad(-2 * s + 0.35 * math.sin(u * 47) * u), 0, math.rad(3.5 * list * s + 0.4 * math.sin(u * 39) * u)) -- it shakes, more and more
	end
	local jets = {}
	for i, spot in { V(0, 5.6, 1.8), V(-3.6, 3.2, 5.5), V(3.6, 3.2, 5.5), V(0, 3.4, -4.6) } do -- its hatches
		local out = Instance.new("Attachment")
		out.Parent = look.hull.parts[1]
		out.WorldCFrame = CFrame.new(at * spot) * turn(0, 0, math.rad(-7 * spot.X))
		local fire, smoke = Burning.emitters(out, 1.5)
		fire.Speed, fire.SpreadAngle, fire.Lifetime = NumberRange.new(20, 32), Vector2.new(5, 5), NumberRange.new(0.18, 0.42)
		task.delay(0.22 * i, function()
			fire.Rate, smoke.Rate = 80, 9
		end)
		table.insert(jets, fire)
		table.insert(jets, smoke)
	end
	act(t, WAIT, function(u)
		local h = hull(u)
		return h, h * look.turret.at * turn(0, math.rad(yaw), 0), tilt + (-6 - tilt) * math.min(u / 0.6, 1)
	end, function()
		local h = hull(WAIT)
		blast(h * V(0, 4, 0.5), 14, false, true, "Fuel")
		jolt(1.7, at.Position, 200)
		for _, e in jets do
			e.Rate = 0
		end
		for _, g in look.plates do -- straight out of its sides
			throw({ g }, side(h, g, 34), 7, WRECK - 4 + 3 * math.random())
		end
		shed(t, 3)
		act(t, JUMP, function(u)
			local s = u / JUMP
			local ring = h * look.turret.at * CFrame.new(1.3 * list * s, 7 * s * (1 - s) - 0.35 * s, 0.5 * s) * turn(math.rad(5 * s), math.rad(yaw + 14 * list * s), math.rad(-15 * list * s))
			return h, ring, -6 - 6 * s
		end, function()
			SoundRecipes.play("TankPlate", h.Position)
			throw({ look.hull, look.engine, look.turret, look.guns[-1], look.guns[1], look.pods[1], look.pods[2], table.unpack(look.lifts) }, Vector3.zero, 0.01, WRECK)
			Burning.leave((h * CFrame.new(-2 * list, 3.4, 1)).Position, 7, BURNS, true)
			pops(h)
		end)
	end)
end

local function finish(t: Tank)
	t.dead = true
	SoundRecipes.fade(t.drive, 0.3)
	t.body.CanCollide = false
	local top = t.model:FindFirstChild("Top")
	if top and top:IsA("BasePart") then
		top.CanCollide = false
	end
	for _, line in t.lines do
		line.Enabled = false
	end
	t.lamp.Enabled, t.wash.Rate, t.smoke.Rate, t.flame.Rate = false, 0, 0, 0
	t.look.model.Parent = Workspace -- the server takes its model away soon
	local go = FATES[t.model:GetAttribute("Fate") :: string] or FATES.Toss
	go(t)
	task.delay(WRECK + 8, t.look.model.Destroy, t.look.model)
end

local function draw(t: Tank, dt: number)
	local want = t.body.CFrame * CFrame.new(-Rules.HULL.at)
	local place, move = Rules.follow(t.at.Position, t.move, want.Position, dt)
	t.at, t.move = t.at.Rotation:Lerp(want.Rotation, 1 - math.exp(-7 * dt)) + place, move
	t.speed = t.speed:Lerp(move, 1 - math.exp(-3 * dt))
	local push = t.at:VectorToObjectSpace(move - t.speed).Z -- speeding up lifts its nose
	t.lean += (math.clamp(-push * 0.9, -4, 4) - t.lean) * (1 - math.exp(-3 * dt))
	local now = os.clock()
	local hull = t.at * CFrame.new(0, 0.16 * math.sin(now * 2.3), 0) * turn(math.rad(t.lean + 0.5 * math.sin(now * 1.7)), 0, math.rad(0.7 * math.sin(now * 1.3)))

	local aimed, spot = t.model:FindFirstChild("Target"), t.model:GetAttribute("Spot")
	local prey = if aimed and aimed:IsA("ObjectValue") then aimed.Value else nil
	local aim: Vector3? = if typeof(spot) == "Vector3" then spot elseif prey and prey:IsA("Model") then (if prey.PrimaryPart then prey.PrimaryPart.Position else prey:GetPivot().Position) else nil
	local yaw, tilt = 0, 0
	if aim then
		yaw, tilt = Rules.aim(hull, aim)
	end
	local was = t.yaw
	t.yaw = Rules.turn(t.yaw, yaw, dt)
	if math.abs(t.yaw - was) > 12 * dt and now - t.whirred > 1.7 then
		t.whirred = now
		SoundRecipes.play("TankTurret", t.heart)
	end
	t.tilt += (tilt - t.tilt) * math.min(1, dt * 5)

	local look = t.look
	local ring = hull * look.turret.at * turn(0, math.rad(t.yaw), 0)
	for side in look.guns do
		t.kicks[side] *= math.exp(-5 * dt)
	end
	arrange(t, hull, ring, t.tilt, math.clamp(t.at:VectorToObjectSpace(t.speed).Z * 1.2, -14, 14)) -- the pads lean the way it goes
	t.heart.CFrame = hull * CFrame.new(0, 0.6, 0)

	-- the warning
	local charge = t.model:GetAttribute("Charge")
	local left = if typeof(charge) == "number" then charge - Workspace:GetServerTimeNow() else nil
	if left and not t.charged then
		SoundRecipes.play("TankCharge", t.heart)
	end
	t.charged = left ~= nil
	local full = if left then math.clamp(1 - left / Rules.CHARGE, 0, 1) else 0
	for i, side in { -1, 1 } do
		local line = t.lines[i]
		line.Enabled = left ~= nil and aim ~= nil
		if left and aim then
			t.starts[i].WorldPosition, t.ends[i].WorldPosition = Rules.muzzle(hull, t.yaw, t.tilt, side), aim
			local held = left <= Rules.FROZEN -- it holds still now: it flickers
			line.Width0, line.Width1 = 0.06 + 0.08 * full, 0.06 + 0.08 * full
			line.Transparency = NumberSequence.new(if held and now % 0.1 < 0.05 then 0 else 0.7 - 0.5 * full)
		end
	end
	t.lamp.Brightness = 0.8 + 2.4 * full
	for _, g in look.guns do
		for _, p in g.parts do
			if p.Name:find("Glow") then
				p.Color = RED:Lerp(WHITE, 0.8 * full)
			end
		end
	end

	local share = (t.model:GetAttribute("Health") or 1) :: number
	t.wash.Rate = 14 + 26 * math.clamp(t.speed.Magnitude / Rules.SPEED, 0, 1)
	t.smoke.Rate, t.flame.Rate = if share < 0.66 then 12 else 0, if share < 0.4 then 14 else 0
	for i, at in Rules.PLATES do
		if share <= at and t.lost < i then
			t.lost = i
			local g = look.plates[i]
			blast(hull * (g.at.Position + V(0, 2, 0)), 5, false, true)
			SoundRecipes.play("TankPlate", t.heart)
			throw({ g }, hull:VectorToWorldSpace(V(math.sign(g.at.X) * 18, 12, 2)), 5, 9)
		end
	end
	if t.model:GetAttribute("Dead") then
		finish(t)
	end
end

RunService.PreRender:Connect(function(dt)
	if state:GetAttribute("Paused") then
		return
	end
	table.clear(parts)
	table.clear(places)
	for _, t in tanks do
		if not t.dead then
			draw(t, math.min(dt, 0.1))
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- ===== its shells
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TankShot").OnClientEvent:Connect(function(model: any, side: any, to: any, time: any, origin: any)
	if typeof(to) ~= "Vector3" or typeof(time) ~= "number" then
		return
	end
	local t = if typeof(model) == "Instance" then tanks[model] else nil
	local from = to + V(0, 1, 0)
	if t and t.kicks[side] then
		from = Rules.muzzle(t.at, t.yaw, t.tilt, side)
		t.kicks[side] = 1
		SoundRecipes.play("TankFire", from)
		jolt(0.5, from, 70)
	elseif typeof(origin) == "Vector3" then
		from = origin
		SoundRecipes.play("TankFire", from)
		jolt(0.4, from, 70)
	end
	local shell = Instance.new("Part")
	shell.Name, shell.Shape, shell.Material, shell.Color, shell.Size, shell.CastShadow, shell.CFrame = "TankShell", Enum.PartType.Ball, Enum.Material.Neon, WHITE, Vector3.one * 1.1, false, CFrame.new(from)
	still(shell)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = RED, 22, 5, shell
	local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
	a.Position, b.Position, a.Parent, b.Parent = V(0, 0.45, 0), V(0, -0.45, 0), shell, shell
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera, trail.LightEmission, trail.LightInfluence = a, b, 0.2, true, 1, 0
	trail.Color, trail.Transparency, trail.WidthScale, trail.Parent = ColorSequence.new(WHITE, RED), NumberSequence.new(0.1, 1), NumberSequence.new(1, 0.1), shell
	shell.Parent = Workspace
	local gone = 0
	local loop
	loop = RunService.Heartbeat:Connect(function(dt)
		if state:GetAttribute("Paused") then
			return
		end
		gone += dt
		if gone >= time then
			loop:Disconnect()
			shell:Destroy()
			blast(to, Rules.SPLASH, false, true, "Ground")
			return
		end
		shell.CFrame = CFrame.new(from:Lerp(to, gone / time))
	end)
end)

local armor = Workspace:WaitForChild("EnemyArmor")
armor.ChildAdded:Connect(add)
armor.ChildRemoved:Connect(function(model)
	local t = tanks[model]
	tanks[model] = nil
	if t and not t.dead then -- the mission is over
		SoundRecipes.fade(t.drive, 0.3)
		t.look.model:Destroy()
	end
end)
for _, model in armor:GetChildren() do
	task.spawn(add, model)
end
