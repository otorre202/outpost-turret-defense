--!strict
-- A small private map to try things on: targets that stand still, troopers that fight, a tank, a dropship and blasts, each at the push of E.
-- Built only while running in Studio: in the real game it does not exist, so nobody can get there. Nothing on it pays, costs or kills
-- (PhaseService.practice). In: the terminal by pod 04 on the ship. Out: its last terminal, or the ride home.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local RunRules = require(Shared:WaitForChild("Rules"):WaitForChild("RunRules"))
local DropService = require(script.Parent:WaitForChild("DropService"))
local DownService = require(script.Parent:WaitForChild("DownService"))
local Dropships = require(script.Parent:WaitForChild("Dropships"))
local Grenades = require(script.Parent:WaitForChild("Grenades"))
local PhaseService = require(script.Parent:WaitForChild("PhaseService"))
local RobotSpawner = require(script.Parent:WaitForChild("RobotSpawner"))
local Tanks = require(script.Parent:WaitForChild("Tanks"))
local Crawler = require(script.Parent:WaitForChild("Crawler"))
local Jets = require(script.Parent:WaitForChild("Jets"))
local Perks = require(script.Parent:WaitForChild("Perks"))

local TestRange = { Priority = 55 }

local V = Vector3.new
local MIDDLE = V(-3000, 2, 0) -- its ground, far from everything
-- x to the right and z back towards where you stand, seen from there. You look the way you did at the terminal on the ship.
local function place(x: number, z: number): Vector3
	return MIDDLE + V(-x, 0, -z)
end
local START = CFrame.lookAlong(place(0, 70), Vector3.zAxis)
local BLASTS = place(0, 20) -- 50 studs in front of you
local TANK = { place(52, -90), place(46, -45), place(52, 5) }
local RUN = { place(-60, -70), place(-20, -50), place(20, -30) } -- the golden one
local TARGETS = { { -12, 25 }, { 0, 0 }, { 12, 25 }, { -14, -25 }, { 14, -25 }, { 0, -60 } } -- x, z: 45 to 130 studs away
local COVER = { { "Barricade", -20, 30 }, { "Crate", 24, 20 }, { "Wall", -30, -5 }, { "RockA", 30, -30 }, { "Barricade", 18, 0 }, { "RockB", -34, -45 }, { "Upright", 6, -40 } }
local SHAPES = { { "Fire", V(0, 0, 0) }, { "Ground", V(0, 0, 0) }, { "Fuel", V(0, 0, 0) }, { "Air", V(0, 22, 0) } } -- BlastRules.KINDS, one after the other each time you press
local shape = SHAPES[#SHAPES]
local function next()
	shape = SHAPES[table.find(SHAPES, shape) :: number % #SHAPES + 1]
end
local LEFT = 7 -- terminals on your left, the rest on your right
local ON_KNEES = 12 -- seconds until you are up again
local AGAIN = 3 -- seconds until a target stands there again

local folder: Folder
local field: BasePart

local function build()
	folder = Instance.new("Folder")
	folder.Name = "TestRange"
	local terrain = Workspace.Terrain
	terrain:FillBlock(CFrame.new(MIDDLE + V(0, -8, 0)), V(200, 16, 240), Enum.Material.Ground)
	for _, bank in { { 0, 116, 200, 16 }, { 0, -116, 200, 16 }, { 96, 0, 16, 240 }, { -96, 0, 16, 240 } } do
		terrain:FillBlock(CFrame.new(MIDDLE + V(bank[1], 8, bank[2])), V(bank[3], 32, bank[4]), Enum.Material.Rock)
	end
	-- cover from the real map
	local arena = Workspace:WaitForChild("OutpostArena")
	local kinds = arena:FindFirstChild("Cover")
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
	for _, one in COVER do
		local piece = kinds and kinds:FindFirstChild(one[1] :: string)
		if piece and piece:IsA("Model") then
			local at = piece:GetPivot()
			local hit = Workspace:Raycast(at.Position + V(0, 30, 0), V(0, -80, 0), params)
			local copy = piece:Clone()
			copy:PivotTo(CFrame.new(place(one[2] :: number, one[3] :: number) + V(0, at.Y - (if hit then hit.Position.Y else at.Y), 0)) * at.Rotation)
			copy.Parent = folder
		end
	end
	field = Instance.new("Part") -- where the dropship comes down: a map's own, moved here
	field.Name, field.Anchored, field.CanCollide, field.CanQuery, field.CanTouch, field.Transparency = "Field", true, false, false, false, 1
	local one = CollectionService:GetTagged("LandingField")[1]
	field.CFrame = (if one and one:IsA("BasePart") then one.CFrame.Rotation else CFrame.identity) + place(-46, -62)
	field.Parent = folder
	for _, z in { 45, -10 } do -- turrets may stand round these
		local zone = Instance.new("Part")
		zone.Name, zone.Anchored, zone.CanCollide, zone.CanQuery, zone.CanTouch, zone.Transparency, zone.Position = "TurretZone", true, false, false, false, 1, place(0, z)
		zone:AddTag("TurretZone")
		zone.Parent = folder
	end
	folder.Parent = arena -- the troopers find their way among what is in there
end

local function terminal(parent: Instance, at: CFrame, action: string, what: string, color: Color3): ProximityPrompt
	local desk = Instance.new("Part")
	desk.Name, desk.Size, desk.CFrame, desk.Anchored, desk.Material, desk.Color = "Terminal", V(2.6, 3, 1), at * CFrame.new(0, 1.5, 0), true, Enum.Material.Metal, Color3.fromRGB(52, 58, 64)
	local glow = Instance.new("Part")
	glow.Name, glow.Size, glow.CFrame, glow.Anchored, glow.CanCollide, glow.CanQuery, glow.Material, glow.Color = "Glow", V(2.2, 0.12, 0.7), at * CFrame.new(0, 3.05, 0), true, false, false, Enum.Material.Neon, color
	glow.Parent = desk
	local sign, words = Instance.new("BillboardGui"), Instance.new("TextLabel")
	sign.Size, sign.StudsOffsetWorldSpace, sign.MaxDistance = UDim2.fromScale(5, 0.9), V(0, 3, 0), 60
	words.Size, words.BackgroundTransparency, words.Text, words.TextColor3, words.TextScaled, words.FontFace = UDim2.fromScale(1, 1), 1, what, Color3.new(1, 1, 1), true, Fonts.display()
	words.Parent = sign
	sign.Parent = desk
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = action, what, 0, 8, false
	prompt.Parent = desk
	desk.Parent = parent
	return prompt
end

local stats = RunRules.director(1, 1, false)
local visit = 0 -- bumped every time the range is cleared: targets of the one before don't come back

-- One that only stands there. Shot down, it is back in a few seconds.
local function target(x: number, z: number, elite: boolean, this: number)
	if visit ~= this then
		return
	end
	local robot = RobotSpawner.spawn(place(x, z), stats, elite, PhaseService.hooks, nil, true)
	if not robot then
		return
	end
	local humanoid = robot:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Once(function()
			task.delay(AGAIN, target, x, z, elite, this)
		end)
	end
end

local function reset()
	visit += 1
	RobotSpawner.clear()
	Tanks.clear()
	Dropships.clear()
	for i, spot in TARGETS do
		target(spot[1], spot[2], i == #TARGETS, visit)
	end
end

function TestRange:Init()
	if RunService:IsStudio() then
		build()
	end
end

function TestRange:Start()
	if not RunService:IsStudio() then
		return
	end
	local cyan, orange, red = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 140, 50), Color3.fromRGB(255, 70, 60)
	local buttons: { { any } } = {
		{ "Send", "5 TROOPERS", red, function()
			for i = 1, 5 do
				RobotSpawner.spawn(place(-30 + i * 10, -80), stats, false, PhaseService.hooks)
			end
		end },
		{ "Send", "HOVER TANK", red, function()
			if Tanks.count() == 0 then
				Tanks.call(1, 1, TANK)
			end
		end },
		{ "Send", "CRAWLER", red, function()
			if not Crawler.up() then
				Crawler.call(TANK, 1)
			end
		end },
		{ "Send", "GOLDEN TROOPER", orange, function()
			RobotSpawner.gold(RUN, stats, PhaseService.hooks, function() end)
		end },
		{ "Send", "JET TROOPER", red, function()
			Jets.call(place(0, -70) + V(0, 30, 0), stats, PhaseService.hooks)
		end },
		{ "Send", "DROPSHIP", red, function()
			if Dropships.aboard() == 0 then
				Dropships.call(4, 1, false, field)
			end
		end },
		{ "Try it", "KNOCK ME DOWN", orange, function(player: Player)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local root = humanoid and humanoid.RootPart
			if not humanoid or not root or DownService.isDown(player) then
				return
			end
			DownService.knock(player, humanoid, root)
			task.delay(ON_KNEES, function()
				if humanoid.Parent and DownService.isDown(player) then
					humanoid.Health = humanoid.MaxHealth
					DownService.clear(player)
				end
			end)
		end },
		{ "Clear", "START OVER", cyan, reset },
		{ "Blow up", "FIRE BLAST", orange, function()
			next()
			Net.fireAll("Blast", BLASTS + shape[2], true, shape[1])
		end },
		{ "Blow up", "PLASMA BLAST", cyan, function()
			next()
			Net.fireAll("Blast", BLASTS + shape[2], false, shape[1])
		end },
		{ "Pick", "POWER-UP", orange, function(player: Player)
			Perks.offer(player, 0)
		end },
		{ "Refill", "GRENADES", cyan, function(player: Player)
			Grenades.arm(player)
		end },
		{ "Leave", "BACK TO THE SHIP", cyan, function(player: Player)
			DropService.returnToShip(player)
		end },
	}
	for i, button in buttons do
		local side, row = if i <= LEFT then -1 else 1, if i <= LEFT then i - 1 else i - LEFT - 1
		local at = place(side * 13, 66 - row * 7)
		terminal(folder, CFrame.lookAlong(at, V(side, 0, 0)), button[1], button[2], button[3]).Triggered:Connect(button[4])
	end

	local ship = Workspace:FindFirstChild("LongWatch")
	local spots = CollectionService:GetTagged("ShipSpot")
	local spot = spots[1]
	if ship and spot and spot:IsA("BasePart") then
		local at = (ship :: Model):GetPivot().Position + V(-25.5, 0.03, 35) -- by the port wall
		terminal(ship, CFrame.lookAlong(at, Vector3.xAxis), "Go to", "TEST MAP (only in Studio)", cyan).Triggered:Connect(function(player)
			pcall(player.RequestStreamAroundAsync, player, START.Position)
			if PhaseService.practice(player, START) then
				reset()
			end
		end)
	end
end

return TestRange
