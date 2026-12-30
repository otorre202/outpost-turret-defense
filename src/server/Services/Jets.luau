--!strict
-- The jet troopers (JetRules): flown here, as RobotSpawner's troopers are walked there. Attribute Jet says what one is doing: "fly",
-- "wind" (its blade is up: here it comes), "dive", "cut" or "rest". Clients show it from that (Outpost/Jet).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("JetRules"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local EnemyFire = require(script.Parent:WaitForChild("EnemyFire"))

local Jets = {}
local FLAT, TICK = Vector3.new(1, 0, 1), 0.05
local up: { [Model]: boolean } = {}

function Jets.count(): number
	local n = 0
	for _ in up do
		n += 1
	end
	return n
end

local ground = RaycastParams.new()
ground.FilterType, ground.IgnoreWater, ground.RespectCanCollide = Enum.RaycastFilterType.Include, true, true
local function floor(at: Vector3): number?
	local hit = Workspace:Raycast(Vector3.new(at.X, at.Y + 30, at.Z), Vector3.new(0, -120, 0), ground)
	return if hit then hit.Position.Y else nil
end

-- at: where it comes from, in the air. stats: a trooper's (RunRules.director).
function Jets.call(at: Vector3, stats: RobotSpawner.Stats, hooks: RobotSpawner.Hooks): Model?
	ground.FilterDescendantsInstances = { Workspace.Terrain, Workspace:FindFirstChild("OutpostArena") :: Instance, Workspace:FindFirstChild("TestRange") }
	local robot = RobotSpawner.spawn(at, { health = stats.health * Rules.HEALTH, damage = 0, speed = 0, shooters = 0 }, false, hooks, at + Vector3.zAxis, true, "fly")
	local humanoid, root = robot and robot:FindFirstChildOfClass("Humanoid"), robot and robot.PrimaryPart
	if not robot or not humanoid or not root then
		return nil
	end
	up[robot] = true
	robot.Destroying:Once(function()
		up[robot] = nil
	end)
	humanoid.PlatformStand = true -- the engines hold it, not its legs
	local pivot, push, face = Instance.new("Attachment"), Instance.new("LinearVelocity"), Instance.new("AlignOrientation")
	pivot.Name, pivot.Parent = "Flight", root
	push.Attachment0, push.MaxForce, push.RelativeTo, push.VectorVelocity, push.Parent = pivot, math.huge, Enum.ActuatorRelativeTo.World, Vector3.zero, root
	face.Mode, face.Attachment0, face.MaxTorque, face.Responsiveness, face.Parent = Enum.OrientationAlignmentMode.OneAttachment, pivot, math.huge, 25, root
	humanoid.Died:Once(function()
		up[robot] = nil
		push:Destroy()
		face:Destroy()
	end)

	local stand = humanoid.HipHeight + root.Size.Y / 2
	local speed = Vector3.zero
	-- One tick. false: it is over.
	local function tick(want: Vector3, quick: number, look: Vector3?): boolean
		speed = speed:Lerp(want, 1 - math.exp(-quick * TICK))
		push.VectorVelocity = speed
		local flat = (look or speed) * FLAT
		if flat.Magnitude > 0.5 then
			face.CFrame = CFrame.lookAlong(Vector3.zero, flat)
		end
		return RobotSpawner.wait(TICK, robot) and humanoid.Health > 0 and robot.Parent ~= nil
	end
	local function set(doing: string)
		robot:SetAttribute("Jet", doing)
	end

	task.spawn(function()
		local side = if math.random() < 0.5 then 1 else -1
		local target = Instance.new("ObjectValue")
		target.Name, target.Parent = "Target", robot
		while humanoid.Health > 0 and robot.Parent do
			-- round its prey until it has had a good look
			set("fly")
			local left = Rules.CIRCLE_MIN + math.random() * (Rules.CIRCLE_MAX - Rules.CIRCLE_MIN)
			local prey: Model? = nil
			local wait = 0
			while true do
				local near = math.huge
				prey = nil
				for _, other in hooks.targets() do
					local d = (EnemyFire.middle(other) - root.Position).Magnitude
					if d < near then
						prey, near = other, d
					end
				end
				target.Value = prey
				local goal = if prey then Rules.orbit(root.Position, EnemyFire.middle(prey), side) else root.Position
				local low = math.max(floor(root.Position) or -math.huge, floor(root.Position + speed * FLAT * 0.6) or -math.huge)
				local high = (if low > -math.huge then low else root.Position.Y - Rules.HOVER) + Rules.HOVER + 1.2 * math.sin(os.clock() * 2)
				local way = (goal - root.Position) * FLAT
				local rise = math.clamp((high - root.Position.Y) * 3, -Rules.LIFT, Rules.LIFT)
				if not tick((if way.Magnitude > 1 then way.Unit * math.min(Rules.FLY, way.Magnitude * 2) else Vector3.zero) + Vector3.new(0, rise, 0), 4, if prey then EnemyFire.middle(prey) - root.Position else nil) then
					return
				end
				left -= TICK
				wait += TICK
				if left <= 0 and prey and near < Rules.RANGE and EnemyFire.clear(root.Position, EnemyFire.middle(prey)) then
					break
				elseif wait > 6 then
					side, wait = -side, 0 -- something is in its way
				end
			end
			local mark = prey :: Model
			set("wind")
			for _ = 1, math.round(Rules.WIND / TICK) do
				if not tick(Vector3.new(0, 3, 0), 9, EnemyFire.middle(mark) - root.Position) then
					return
				end
			end
			-- down to where you are now, not where you will be
			set("dive")
			local spot = Rules.dive(root.Position, EnemyFire.middle(mark))
			spot = Vector3.new(spot.X, (floor(Vector3.new(spot.X, EnemyFire.middle(mark).Y, spot.Z)) or spot.Y - stand) + stand + 0.3, spot.Z)
			local cut, last = false, math.huge
			for _ = 1, math.round(Rules.LONGEST / TICK) do
				local way = spot - root.Position
				if way.Magnitude < 4 or (way.Magnitude > last - 0.2 and last < 12) then
					break
				end
				last = way.Magnitude
				if not tick(way.Unit * Rules.DIVE, 22) then
					return
				end
				if not cut and (EnemyFire.middle(mark) - root.Position).Magnitude < Rules.CUT + 3 then
					cut = true
					set("cut")
				end
				if cut and mark.Parent and (EnemyFire.middle(mark) - root.Position).Magnitude < Rules.CUT then
					for _ = 1, 2 do -- what you see is a moment behind: a dash that late still counts
						if not tick(Vector3.zero, 22) then
							return
						end
					end
					if mark.Parent and (EnemyFire.middle(mark) - root.Position).Magnitude < Rules.CUT + 2 then
						hooks.hit(mark, stats.damage * Rules.HITS, root.Position)
					end
					break
				end
			end
			if not cut then
				set("cut")
			end
			-- on its feet, getting its breath back: now it is your turn
			speed *= 0.25
			local rest = Rules.REST
			while rest > 0 do
				local y = floor(root.Position - Vector3.new(0, 26, 0))
				local fall = if y then math.clamp((y + stand - root.Position.Y) * 10, -30, 20) else 0
				if not tick(Vector3.new(0, fall, 0), 12, if prey and prey.Parent then EnemyFire.middle(prey) - root.Position else nil) then
					return
				end
				rest -= TICK
				if rest < Rules.REST - 0.35 and robot:GetAttribute("Jet") ~= "rest" then
					set("rest")
				end
			end
			side = -side
		end
	end)
	return robot
end

return Jets
