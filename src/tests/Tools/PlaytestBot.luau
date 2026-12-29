--!nonstrict
-- Plays a whole mission as a player would, with real key and button presses (VirtualInput), and prints one line a second about what
-- the player has going on. tools/playtest_report.py puts those lines next to the recorded picture and sound and lists the dull spells.
-- It only knows what a player could see: enemies in view, not behind cover. It turns the view at a hand's speed, by the camera.
-- How to run it: the vault note "Playtest Bot".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local Bot = {}
local K = Enum.KeyCode
local FLAT = Vector3.new(1, 0, 1)
local SEES, REACTS, TURN = 260, 0.35, math.rad(260) -- studs; seconds before it reacts to somebody new; radians a second

-- stayUntil: mission seconds before it calls the ride home.
function Bot.start(stayUntil: number)
	local player = Players.LocalPlayer
	local state = ReplicatedStorage.GameState
	local input = UserInputService:CreateVirtualInput()
	local robots = Workspace:WaitForChild("ActiveRobots")
	local alive = true
	local links = {}
	local n = { sounds = 0, shots = 0, kills = 0, hurt = 0, blasts = 0 } -- since the last line
	local said, does = {}, "idle"

	local down = {}
	local function hold(key, on)
		if (down[key] or false) ~= on then
			down[key] = on
			input:SendKey(on, key, false)
		end
	end
	local function tap(key, seconds: number?)
		hold(key, true)
		task.wait(seconds or 0.1)
		hold(key, false)
	end
	local fires = false
	local function fire(on)
		if fires ~= on then
			fires = on
			input:SendMouseButton(Workspace.CurrentCamera.ViewportSize / 2, Enum.UserInputType.MouseButton1, on, 0)
		end
	end
	local function let()
		fire(false)
		for key in down do
			hold(key, false)
		end
	end

	-- what happens, for the line
	table.insert(links, game.DescendantAdded:Connect(function(d)
		if d:IsA("AudioPlayer") and d.Name ~= "Held" then
			n.sounds += 1
		end
	end))
	local remotes = ReplicatedStorage.Remotes
	local function count(name, what, mine)
		local r = remotes:FindFirstChild(name)
		if r then
			table.insert(links, r.OnClientEvent:Connect(function(who)
				if not mine or who == player then
					n[what] += 1
				end
			end))
		end
	end
	count("TracerShot", "shots", true)
	count("Hurt", "hurt")
	count("Blast", "blasts")
	table.insert(links, remotes.UINotice.OnClientEvent:Connect(function(text)
		table.insert(said, (tostring(text):gsub("[|\n]", " ")))
	end))
	local function mark(robot) -- when it falls; its body goes seconds later
		local h = robot:WaitForChild("Humanoid", 5)
		if h then
			table.insert(links, h.Died:Connect(function()
				n.kills += 1
			end))
		end
	end
	table.insert(links, robots.ChildAdded:Connect(mark))

	local ray = RaycastParams.new()
	local function chest(robot): Vector3?
		local part = robot:FindFirstChild("UpperTorso") or robot.PrimaryPart
		local h = robot:FindFirstChildOfClass("Humanoid")
		return if part and (not h or h.Health > 0) then part.Position else nil
	end
	local function clear(from, to, robot): boolean
		ray.FilterDescendantsInstances = { player.Character, robot }
		local hit = Workspace:Raycast(from, to - from, ray)
		return hit == nil or hit.Instance:IsDescendantOf(robots)
	end
	-- nearest in view, how many are, and the nearest of all
	local function look()
		local eye = Workspace.CurrentCamera.CFrame.Position
		local best, bestAt, bestD, seen, any = nil, nil, SEES, 0, math.huge
		for _, robot in robots:GetChildren() do
			local at = chest(robot)
			if at then
				local d = (at - eye).Magnitude
				any = math.min(any, d)
				if d < SEES and clear(eye, at, robot) then
					seen += 1
					if d < bestD then
						best, bestAt, bestD = robot, at, d
					end
				end
			end
		end
		return best, bestAt, bestD, seen, any
	end

	local aim: Vector3? = nil -- where it wants to look
	RunService:BindToRenderStep("PlaytestBotLook", Enum.RenderPriority.Camera.Value - 1, function(dt)
		local camera = Workspace.CurrentCamera
		if not aim or player:GetAttribute("Dropping") or player:GetAttribute("Riding") then
			return
		end
		local from = camera.CFrame
		local to = CFrame.lookAt(from.Position, aim)
		local off = math.acos(math.clamp(from.LookVector:Dot(to.LookVector), -1, 1))
		if off > 0.001 then
			camera.CFrame = from:Lerp(to, math.min(1 - math.exp(-9 * dt), TURN * dt / off))
		end
	end)
	local function offBy(at): number
		local c = Workspace.CurrentCamera.CFrame
		return math.deg(math.acos(math.clamp(c.LookVector:Dot((at - c.Position).Unit), -1, 1)))
	end

	local function body()
		local character = player.Character
		local h = character and character:FindFirstChildOfClass("Humanoid")
		return if h and h.Health > 0 then h.RootPart else nil
	end
	-- Walks there with W, round corners. until: stop early.
	local function walk(to: Vector3, near: number, seconds: number, untilThen)
		local ends = os.clock() + seconds
		while alive and os.clock() < ends do
			local root = body()
			if not root or untilThen and untilThen() then
				break
			end
			if ((root.Position - to) * FLAT).Magnitude < near then
				hold(K.W, false)
				return true
			end
			local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentCanJump = true })
			pcall(path.ComputeAsync, path, root.Position, to)
			local points = if path.Status == Enum.PathStatus.Success then path:GetWaypoints() else { { Position = to } }
			for i = math.min(2, #points), #points do
				local since, last = os.clock(), root.Position
				while alive and os.clock() < ends and (root.Position - points[i].Position).Magnitude > 0 and ((root.Position - points[i].Position) * FLAT).Magnitude > math.min(near, 3) do
					if untilThen and untilThen() then
						hold(K.W, false)
						return false
					end
					aim = points[i].Position * FLAT + Vector3.yAxis * Workspace.CurrentCamera.CFrame.Position.Y
					hold(K.W, offBy(aim) < 50)
					if os.clock() - since > 1.2 then
						if (root.Position - last).Magnitude < 2 then
							tap(K.Space)
							break
						end
						since, last = os.clock(), root.Position
					end
					task.wait()
				end
			end
		end
		hold(K.W, false)
		return false
	end

	local function prompt(root, text)
		local best, near = nil, math.huge
		local from = body()
		for _, d in root:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.ActionText == text and d.Enabled and from then
				local at = if d.Parent:IsA("Attachment") then d.Parent.WorldPosition else d.Parent:GetPivot().Position
				if (at - from.Position).Magnitude < near then
					best, near = d, (at - from.Position).Magnitude
				end
			end
		end
		return best, best and (if best.Parent:IsA("Attachment") then best.Parent.WorldPosition else best.Parent:GetPivot().Position)
	end
	local function use(root, text)
		local p, at = prompt(root, text)
		if not p then
			return
		end
		walk(at, p.MaxActivationDistance * 0.7, 20)
		aim = at
		task.wait(0.6)
		tap(K.E, p.HoldDuration + 0.4)
		task.wait(0.8)
	end

	local function fight()
		local target, seenAt, called, side, sideAt, roam = nil, 0, 0, K.A, 0, nil
		while alive and player:GetAttribute("Aboard") == false and body() do
			local run = state:GetAttribute("RunTime") or 0
			local robot, at, d, seen = look()
			if robot ~= target then
				target, seenAt = robot, os.clock()
			end
			local ready = (state:GetAttribute("PickupWait") or 1) == 0
			local ferry = Workspace.FriendlyAir:FindFirstChild("Ferry")
			if player:GetAttribute("Riding") or player:GetAttribute("Dropping") then
				does = "ride"
				let()
			elseif ferry and prompt(ferry, "Climb aboard") then
				does = "boarding"
				fire(false)
				use(ferry, "Climb aboard")
			elseif ferry and ferry:GetAttribute("Spot") and ((body().Position - ferry:GetAttribute("Spot")) * FLAT).Magnitude > 25 then
				does = "to pickup"
				fire(false)
				hold(K.LeftShift, true)
				walk(ferry:GetAttribute("Spot"), 15, 4)
				hold(K.LeftShift, false)
			elseif robot then
				does = "fight"
				hold(K.W, d > 110)
				aim = at + Vector3.yAxis * (d / 600) ^ 2 * 3
				if os.clock() - sideAt > 0.9 then -- never stand still in a fight
					hold(side, false)
					side, sideAt = if side == K.A then K.D else K.A, os.clock()
					hold(side, true)
				end
				fire(os.clock() - seenAt > REACTS and offBy(aim) < math.max(1.2, 250 / d) and os.clock() % 1.3 < 0.95) -- bursts
				if seen >= 3 and os.clock() - called > 12 then
					called = os.clock()
					if player:GetAttribute("AirWait") == 0 then
						tap(K.J)
					elseif player:GetAttribute("GadgetWait") == 0 then
						tap(K.Q)
					end
				end
			else
				fire(false)
				hold(side, false)
				if (player:GetAttribute("CurrentAmmo") or 0) < 0.6 * (player:GetAttribute("MaxAmmo") or 1) and not player:GetAttribute("Reloading") then
					tap(K.R)
				end
				if ready and run >= stayUntil and not ferry and os.clock() - called > 6 then
					does, called = "calls pickup", os.clock()
					tap(K.N)
				end
				-- nobody to shoot: do what a player does, go and look
				does = "looks around"
				local root = body()
				if root and (not roam or ((root.Position - roam) * FLAT).Magnitude < 12) then
					local marks = {}
					for _, robot2 in robots:GetChildren() do -- the radar shows these
						table.insert(marks, robot2:GetPivot().Position)
					end
					for _, ship in (Workspace:FindFirstChild("EnemyAir") or robots):GetChildren() do
						local field = ship:GetAttribute("Field")
						if field then
							table.insert(marks, field.Position)
						end
					end
					roam = marks[1] or Vector3.new(math.random(-60, 60), root.Position.Y, math.random(-60, 60))
				end
				walk(roam, 12, 2.5, function()
					return (look()) ~= nil or Workspace.FriendlyAir:FindFirstChild("Ferry") ~= nil and run >= stayUntil
				end)
				if os.clock() % 9 < 2.5 then
					roam = nil
				end
			end
			task.wait()
		end
		let()
	end

	-- the line
	task.spawn(function()
		print("[PT] start")
		while alive do
			local root = body()
			local h = root and root.Parent:FindFirstChildOfClass("Humanoid")
			local _, _, d, seen, any = look()
			local ships = 0
			for _, m in (Workspace:FindFirstChild("EnemyAir") or robots):GetChildren() do
				ships += if m:GetAttribute("Field") then 1 else 0
			end
			local mode = if player:GetAttribute("Riding") then "ride" elseif player:GetAttribute("Dropping") then "drop" elseif player:GetAttribute("Aboard") then "ship" elseif not root then "dead" else "planet"
			print(table.concat({ "[PT] " .. DateTime.now().UnixTimestampMillis, mode, does, state:GetAttribute("RunTime") or 0, state:GetAttribute("Threat") or 0,
				seen, if seen > 0 then math.floor(d) else -1, if any < 1e5 then math.floor(any) else -1, n.shots, n.kills, n.hurt, n.blasts, n.sounds,
				if h then math.floor(h.Health) else 0, if root then math.floor((root.AssemblyLinearVelocity * FLAT).Magnitude) else 0, player:GetAttribute("CurrentAmmo") or 0, ships, table.concat(said, " / ") }, "|"))
			for k in n do
				n[k] = 0
			end
			table.clear(said)
			task.wait(1)
		end
	end)
	task.spawn(function()
		while alive do
			if body() and player:GetAttribute("Aboard") and not player:GetAttribute("Dropping") and state:GetAttribute("Phase") == "Ship" then
				does = "to the pod"
				tap(K.K) -- Continue, on the last run's results
				use(Workspace.LongWatch, "Board and drop")
				does = "waits"
				task.wait(3)
			elseif player:GetAttribute("Aboard") == false and body() then
				local ok, why = pcall(fight)
				if not ok then
					warn("[PT] bot: " .. tostring(why))
				end
			end
			task.wait(0.3)
		end
	end)
	return function()
		alive = false
		let()
		RunService:UnbindFromRenderStep("PlaytestBotLook")
		for _, link in links do
			link:Disconnect()
		end
		print("[PT] stop")
	end
end

return Bot
