--!strict
-- The crawler, on the server (CrawlerRules): one at a time, down a tank's road. It fires a volley from its eye, slams a leg on whoever is
-- close, and goes down on its belly each time one of its three reactors blows. Everything that can hit a tank reaches it through Tanks.
-- Clients draw it (Outpost/Crawler.client) from a model in Workspace.EnemyArmor: unseen boxes to shoot at (Body, Eye, Core1 to Core3),
-- Health (its share left), Charge (server time the volley leaves), Slam, SlamAt and SlamLeg (when, where and with which leg), Broken1 to
-- Broken3, Rage, Target (ObjectValue), Stunned and Dead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("CrawlerRules"))
local TankRules = require(Shared.Rules:WaitForChild("TankRules"))

local Crawler = {}
Crawler.onLost = nil :: ((by: Player, at: Vector3, target: Model) -> ())? -- PhaseService pays for these two
Crawler.onCore = nil :: ((by: Player, at: Vector3) -> ())?

export type Help = { -- what it shares with the tanks
	folder: Folder,
	targets: () -> { Model }, hit: (prey: Model, damage: number, from: Vector3) -> (),
	middle: (prey: Model) -> Vector3, floor: (at: Vector3) -> number, sight: () -> RaycastParams,
	launch: (model: Model, from: Vector3, to: Vector3) -> (),
}
type Beast = {
	model: Model, boxes: { [string]: BasePart }, cores: { number }, points: { Vector3 }, far: number, s: number, speed: number, goal: number, at: CFrame, yaw: number, high: number,
	prey: Model?, aimed: ObjectValue, look: number, rest: number, charge: number?, slam: number?, slamAt: Vector3, slamRest: number, stun: number, health: number, most: number,
}

local WRECKED = 6 -- seconds its model stays
local help: Help
local beast: Beast? = nil

function Crawler.init(given: Help)
	help = given
end

function Crawler.up(): boolean
	return beast ~= nil
end

function Crawler.clear()
	beast = nil -- its model goes with the folder's
end

local function place(b: Beast)
	local parts, frames = {}, {}
	for name, box in b.boxes do
		table.insert(parts, box)
		table.insert(frames, b.at * CFrame.new(Rules.BOXES[name].at))
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function stand(b: Beast)
	local on = TankRules.along(b.points, b.s)
	local turn = CFrame.Angles(0, b.yaw, 0)
	local sum = 0
	for _, hip in Rules.HIPS do
		sum += help.floor(on + turn * (hip * 2))
	end
	b.at = CFrame.new(on.X, sum / 3 + b.high, on.Z) * turn
end

function Crawler.call(points: { Vector3 }, coop: number): Model
	local model, health = Instance.new("Model"), Rules.health(coop)
	model.Name, model.ModelStreamingMode = "Crawler", Enum.ModelStreamingMode.Persistent
	local boxes: { [string]: BasePart } = {}
	for name, box in Rules.BOXES do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency, p.CastShadow, p.Anchored = name, box.size, 1, false, true
		p.CanCollide, p.CanTouch, p.CanQuery, p.Parent = false, false, true, model
		boxes[name] = p
	end
	model.PrimaryPart = boxes.Body
	local aimed = Instance.new("ObjectValue")
	aimed.Name, aimed.Parent = "Target", model
	model:SetAttribute("Health", 1)
	local far = TankRules.length(points)
	local _, way = TankRules.along(points, 0)
	local reactor = health * Rules.REACTOR
	local b: Beast = {
		model = model, boxes = boxes, cores = { reactor, reactor, reactor }, points = points, far = far, s = 0, speed = 0, goal = far, at = CFrame.identity, yaw = math.atan2(-way.X, -way.Z), high = Rules.HIGH,
		prey = nil, aimed = aimed, look = 0, rest = 3, charge = nil, slam = nil, slamAt = Vector3.zero, slamRest = 0, stun = 0, health = health, most = health,
	}
	stand(b)
	place(b)
	model.Parent = help.folder
	beast = b
	return model
end

-- ===== being hit
local function calm(b: Beast) -- whatever it was about to do is off
	b.charge, b.slam = nil, nil
	for _, name in { "Charge", "Slam", "SlamAt", "SlamLeg" } do
		b.model:SetAttribute(name, nil)
	end
end

local function reel(b: Beast, seconds: number)
	calm(b)
	b.stun = math.max(b.stun, seconds)
	b.model:SetAttribute("Stunned", true)
end

-- zone: what the hit marker says. core: which reactor took it, and how much. least: what it is left with at worst.
local function harm(b: Beast, by: Player, damage: number, zone: string?, core: number?, least: number?)
	if beast ~= b or damage <= 0 then
		return
	end
	local blown = false
	if core and b.cores[core] > 0 then
		b.cores[core] -= damage
		if b.cores[core] <= 0 then
			blown = true
			damage += b.most * Rules.LOSS
			b.boxes["Core" .. core].CanQuery = false
			b.model:SetAttribute("Broken" .. core, true)
			reel(b, Rules.REEL)
		end
	end
	local before = b.health
	b.health = math.max(math.min(least or 0, before), before - damage)
	b.model:SetAttribute("Health", math.max(0, b.health) / b.most)
	if b.health / b.most <= Rules.RAGE then
		b.model:SetAttribute("Rage", true)
	end
	if by.Parent == Players then
		Net.fireClient(by, "HitConfirmed", b.model, zone)
		Net.fireClient(by, "EnemyDamaged", "Crawler", math.max(0, b.health), b.most, before - b.health)
	end
	if blown and Crawler.onCore then
		Crawler.onCore(by, b.boxes["Core" .. core :: number].Position)
	end
	if b.health <= 0 then
		beast = nil
		for _, box in b.boxes do
			box.CanQuery = false
		end
		calm(b)
		b.model:SetAttribute("Dead", true)
		task.delay(WRECKED, b.model.Destroy, b.model)
		if Crawler.onLost then
			Crawler.onLost(by, b.at.Position, b.model)
		end
	end
end

-- A bolt met this part. true: it was the crawler's.
function Crawler.struck(by: Player, part: Instance, damage: number): boolean
	local b = beast
	if not b or part.Parent ~= b.model then
		return false
	end
	local core = tonumber(part.Name:match("^Core(%d)$"))
	if core then
		harm(b, by, damage * Rules.CORE, "head", core)
	elseif part.Name == "Eye" then
		harm(b, by, damage * Rules.WEAK * (if b.charge then Rules.OPEN else 1), "head")
	else
		harm(b, by, damage * Rules.ARMOR, "limb")
	end
	return true
end

-- Something burst here. damage: what it does to a tank. A reactor nearby takes it.
function Crawler.blast(by: Player, at: Vector3, radius: number, damage: number, least: number?)
	local b = beast
	if not b then
		return
	end
	local share = Arsenal.burst(damage * Rules.ROCKET, Rules.away(b.at, at), radius)
	local near, close = nil, radius
	for i, left in b.cores do
		local away = (b.boxes["Core" .. i].Position - at).Magnitude
		if left > 0 and away < close then
			near, close = i, away
		end
	end
	harm(b, by, share, nil, near, least)
end

function Crawler.stun(at: Vector3, radius: number, seconds: number)
	local b = beast
	if b and Rules.away(b.at, at) <= radius then
		reel(b, seconds)
	end
end

-- For a Guardian's missiles and the strikes, as Tanks.course.
function Crawler.course(): (((ahead: number) -> Vector3)?, number, Vector3)
	local b = beast
	if not b then
		return nil, 0, Vector3.zero
	end
	return function(ahead)
		local on = TankRules.along(b.points, math.clamp(b.s + b.speed * ahead, 0, b.far))
		return Vector3.new(on.X, b.at.Y, on.Z)
	end, b.health, b.at.Position
end

-- ===== what it does
local function volley(b: Beast)
	local rage = b.model:GetAttribute("Rage") == true
	for i = 1, Rules.SHOTS + (if rage then 1 else 0) do
		task.delay((i - 1) * Rules.GAP, function()
			local prey = b.prey
			if beast ~= b or b.stun > 0 or not prey or not prey.Parent then
				return
			end
			local wide = if i == 1 then 0 else Rules.SPREAD -- the first is for you, the others for where you run to
			local to = help.middle(prey) + Vector3.new((math.random() - 0.5) * 2 * wide, -1, (math.random() - 0.5) * 2 * wide)
			help.launch(b.model, b.at * (Rules.BOXES.Eye.at - Vector3.new(0, 0, 2)), to)
		end)
	end
end

local function choose(b: Beast)
	local eye, params = b.at.Position, help.sight()
	local seen, list = {}, {}
	for _, prey in help.targets() do
		local to = help.middle(prey)
		local away = (to - eye).Magnitude
		if away <= Rules.RANGE and not Workspace:Raycast(eye, (to - eye) * 0.97, params) then
			table.insert(seen, prey)
			table.insert(list, { away = away, turret = prey:HasTag("Turret") })
		end
	end
	local i = TankRules.pick(list)
	b.prey = if i then seen[i] else nil
	b.aimed.Value = b.prey
end

-- Whoever is close enough to be stepped on.
local function underfoot(b: Beast): Vector3?
	local best, least = nil, Rules.SLAM.near
	for _, prey in help.targets() do
		local at = help.middle(prey)
		local away = ((at - b.at.Position) * Vector3.new(1, 0, 1)).Magnitude
		if away < least then
			best, least = at, away
		end
	end
	return if best then Vector3.new(best.X, help.floor(best), best.Z) else nil
end

local function slam(b: Beast)
	b.slam, b.slamRest = nil, Rules.SLAM.every
	for _, name in { "Slam", "SlamAt", "SlamLeg" } do
		b.model:SetAttribute(name, nil)
	end
	for _, prey in help.targets() do
		local off = help.middle(prey) - b.slamAt
		local damage = if math.abs(off.Y) < 9 then Rules.slam((off * Vector3.new(1, 0, 1)).Magnitude) else 0 -- jumping doesn't help, standing on a wreck does
		if damage > 0 then
			help.hit(prey, damage * (if prey:HasTag("Turret") then TankRules.TO_TURRETS else 1), b.slamAt)
		end
	end
end

function Crawler.step(dt: number)
	local b = beast
	if not b then
		return
	end
	local down = b.stun > 0
	b.high += ((if down then Rules.HIGH - 3.4 else Rules.HIGH) - b.high) * (1 - math.exp(-(if down then 7 else 2.5) * dt))
	if down then
		b.stun -= dt
		b.speed = 0
		if b.stun <= 0 then
			b.model:SetAttribute("Stunned", nil)
		end
		stand(b)
		place(b)
		return
	end
	local rage = b.model:GetAttribute("Rage") == true
	local pace = if rage then 1.35 else 1
	b.look -= dt
	b.rest -= dt * pace
	b.slamRest -= dt * pace
	if b.look <= 0 and not b.charge then
		b.look = 0.4
		choose(b)
	end
	if b.prey and (not b.prey.Parent or b.prey:GetAttribute("Dead")) then
		b.prey, b.aimed.Value = nil, nil
	end
	local now = Workspace:GetServerTimeNow()

	-- a leg over somebody's head
	if b.slam then
		b.slam -= dt
		if b.slam <= 0 then
			slam(b)
		end
	elseif not b.charge and b.slamRest <= 0 then
		local at = underfoot(b)
		if at then
			local to = b.at:PointToObjectSpace(at)
			local leg, best = 1, -math.huge
			for i, hip in Rules.HIPS do
				local toward = hip:Dot(to)
				if toward > best then
					leg, best = i, toward
				end
			end
			b.slam, b.slamAt = Rules.SLAM.wind, at
			b.model:SetAttribute("SlamAt", at)
			b.model:SetAttribute("SlamLeg", leg)
			b.model:SetAttribute("Slam", now + Rules.SLAM.wind) -- last: the clients wait for this one
		end
	end

	-- the eye
	if b.charge then
		b.charge -= dt
		if b.charge <= 0 then
			b.charge, b.rest = nil, Rules.EVERY
			b.model:SetAttribute("Charge", nil)
			volley(b)
		end
	elseif b.prey and b.rest <= 0 and not b.slam then
		b.charge = Rules.CHARGE
		b.model:SetAttribute("Charge", now + Rules.CHARGE)
	end

	-- the way it goes and the way it looks
	if math.abs(b.goal - b.s) < 1 then
		b.goal = if b.goal == b.far then b.far - Rules.BACK else b.far
	end
	local left = b.goal - b.s
	local want = if b.charge or b.slam then 0 else math.sign(left) * math.min(Rules.SPEED * pace, math.sqrt(2 * Rules.PUSH * math.abs(left)) + 0.5)
	b.speed += math.clamp(want - b.speed, -Rules.PUSH * dt, Rules.PUSH * dt)
	b.s = math.clamp(b.s + b.speed * dt, 0, b.far)
	local _, way = TankRules.along(b.points, b.s)
	local to = if b.prey then help.middle(b.prey) - b.at.Position else way
	local off = (math.atan2(-to.X, -to.Z) - b.yaw + math.pi) % (2 * math.pi) - math.pi
	b.yaw += math.clamp(off, -math.rad(Rules.TURN) * dt, math.rad(Rules.TURN) * dt)
	stand(b)
	place(b)
end

return Crawler
