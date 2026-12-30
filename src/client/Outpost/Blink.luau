--!strict
-- Very fast from here to there for your own soldier: the dash (MoveRules) and the step into a sword cut (Outpost/Blade). The way is
-- walked out first, so it stops at a wall, follows the ground and goes through enemies. No physics in it: it is the same on every device.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local Blink = {}
local STEP, WIDE, CLIMB = 1.5, 0.9, 2.4 -- studs: one step of the way, half a soldier's width, and as high as he gets up in one step
local CYAN = Color3.fromRGB(110, 225, 255)
local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local player = Players.LocalPlayer
local going = 0

local params = RaycastParams.new()
params.FilterType, params.RespectCanCollide, params.IgnoreWater = Enum.RaycastFilterType.Exclude, true, true

-- The places on the way, the first one step from here; none when a wall is right there.
function Blink.path(humanoid: Humanoid, root: BasePart, way: Vector3, far: number): { Vector3 }
	local list = { Workspace.CurrentCamera :: Instance, Workspace:FindFirstChild("ActiveRobots") :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	params.FilterDescendantsInstances = list
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local at, points = root.Position, {}
	local walking = Workspace:Raycast(at, V(0, -stand - 1, 0), params) ~= nil
	local gone = 0
	while gone < far do
		local step = way * math.min(STEP, far - gone)
		gone += STEP
		local up = 0
		if Workspace:Spherecast(at, WIDE, step, params) then
			if Workspace:Spherecast(at + V(0, CLIMB, 0), WIDE, step, params) or Workspace:Raycast(at, V(0, CLIMB + WIDE, 0), params) then
				break
			end
			up = CLIMB
		end
		local to = at + step
		local ground = Workspace:Raycast(to + V(0, up, 0), V(0, -up - stand - (if walking then CLIMB else 0), 0), params)
		if ground then
			if ground.Position.Y + stand - at.Y > CLIMB then
				break
			end
			to = V(to.X, ground.Position.Y + stand, to.Z)
		elseif up > 0 or not Workspace:Raycast(to, V(0, -300, 0), params) then
			break -- a wall with nothing on top, or the end of the world
		end
		at = to
		table.insert(points, at)
	end
	return points
end

function Blink.go(root: BasePart, points: { Vector3 }, seconds: number, speed: Vector3)
	if not points[1] then
		return
	end
	going += 1
	local mine, t = going, 0
	table.insert(points, 1, root.Position)
	local step: RBXScriptConnection
	step = RunService.PreSimulation:Connect(function(dt)
		t += dt
		if mine ~= going or not root.Parent or root.Anchored then
			step:Disconnect()
			return
		end
		local u = math.min(1, t / seconds) * (#points - 1)
		local i = math.min(math.floor(u), #points - 2)
		root.CFrame = root.CFrame.Rotation + points[i + 1]:Lerp(points[i + 2], u - i)
		root.AssemblyLinearVelocity = speed
		if t >= seconds then
			step:Disconnect()
		end
	end)
end

-- What a dash leaves behind: a line of light, and yourself, twice.
local function ribbon(from: Vector3, to: Vector3)
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.WorldPosition, b.WorldPosition, a.Parent, b.Parent = from, to, Workspace.Terrain, Workspace.Terrain
	beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Color, beam.LightEmission, beam.LightInfluence = a, b, true, ColorSequence.new(CYAN), 1, 0
	beam.Parent = a
	local born = os.clock()
	local step: RBXScriptConnection
	step = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - born) / 0.28
		if u >= 1 then
			step:Disconnect()
			a:Destroy()
			b:Destroy()
			return
		end
		beam.Width0, beam.Width1 = 1.2 * (1 - u), 2.6 * (1 - u)
		beam.Transparency = NumberSequence.new(1 - 0.15 * (1 - u), 1 - 0.6 * (1 - u))
	end)
end

function Blink.show(character: Model, from: Vector3, to: Vector3, seen: boolean)
	if (to - from).Magnitude < 2 then
		return
	end
	ribbon(from, to)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not seen or not (root and root:IsA("BasePart")) then
		return
	end
	local ghosts: { { part: BasePart, from: number } } = {}
	local folder = Instance.new("Folder")
	folder.Name = "DashGhost"
	for i, share in { 0.05, 0.5 } do
		local move = from:Lerp(to, share) - root.Position
		for _, p in character:GetChildren() do
			if p:IsA("MeshPart") and p.Name:find("^Suit_") and not p.Name:find("Glow") then
				local copy = p:Clone()
				copy:ClearAllChildren()
				copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow, copy.LocalTransparencyModifier = true, false, false, false, false, 0
				copy.Material, copy.Color, copy.TextureID, copy.CFrame, copy.Parent = Enum.Material.Neon, CYAN, "", p.CFrame + move, folder
				table.insert(ghosts, { part = copy, from = 0.8 - 0.15 * i })
			end
		end
	end
	folder.Parent = Workspace
	local born = os.clock()
	local step: RBXScriptConnection
	step = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - born) / 0.3
		for _, g in ghosts do
			g.part.Transparency = g.from + (1 - g.from) * math.min(1, u)
		end
		if u >= 1 then
			step:Disconnect()
			folder:Destroy()
		end
	end)
end

-- The dash itself. Returns whether there was room for one.
function Blink.dash(humanoid: Humanoid, root: BasePart, way: Vector3, far: number, seconds: number, speed: number): boolean
	local from, points = root.Position, Blink.path(humanoid, root, (way * FLAT).Unit, far)
	local to = points[#points]
	if not to then
		return false
	end
	Blink.go(root, points, seconds, way * speed)
	Blink.show(humanoid.Parent :: Model, from, to, player:GetAttribute("Shoulder") ~= nil)
	Net.fire("Dash", from, to)
	return true
end

Net.listen("Dashed", function(who: any, from: any, to: any)
	local character = typeof(who) == "Instance" and who:IsA("Player") and who.Character
	if character then
		Blink.show(character, from, to, true)
		SoundRecipes.play("Dash", to, 1.6)
	end
end)

return Blink
