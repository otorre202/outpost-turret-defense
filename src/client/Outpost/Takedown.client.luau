--!strict
-- The knife as you see it (KnifeRules; the server decides: server/Takedown). V, the right stick or the button next to an enemy: the view
-- swings out to the side, both bodies play their half, and it goes back to your eyes. Everybody sees the bodies, only you the camera.
-- Also the word on your screen when somebody is close enough.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Shots = require(Shared:WaitForChild("Shots"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("KnifeRules"))
local DropActor = require(Shared.Rules:WaitForChild("DropActor"))
local CameraRules = require(Shared.Rules:WaitForChild("CameraRules"))
local PadRules = require(Shared.Rules:WaitForChild("PadRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local Cine = require(Shared.Rules:WaitForChild("Cine"))
local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Posing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Posing"))
local KeyTag = require(script.Parent:WaitForChild("KeyTag"))
local jolt = require(script.Parent:WaitForChild("Jolt"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer
local kit = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("FieldKit")
local state = ReplicatedStorage:WaitForChild("GameState")
local V, smooth = Vector3.new, Cine.smooth
local KEY = Enum.KeyCode.V
local STANDING = DropActor.reach({})
local SIZE = 0.78 -- of the drawn knife, in a hand
local GRIP = CFrame.new(0, -0.16, -0.12) * CFrame.Angles(math.rad(180 + Rules.BLADE), 0, 0) -- the knife in the fist: the blade a little off the forearm

type Joint = { Transform: CFrame }
type Body = { model: Model, root: BasePart, joints: { [string]: Joint } }
type Scene = {
	who: Player, take: Rules.Take, t: number, actor: Body, victim: Body?, right: GunRig.Arm, left: GunRig.Arm, rifle: GunRig.Hold?, knife: Model, hidden: { [BasePart]: number },
	mine: CFrame, his: CFrame, stab: number, side: number, from: CFrame?, stood: CFrame, light: BasePart?,
}
local scenes: { [Player]: Scene } = {}

local function bodyOf(model: Instance?): Body?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not (model and model:IsA("Model") and root and root:IsA("BasePart")) then
		return nil
	end
	local joints = {}
	for _, limb in model:GetChildren() do
		for _, j in if limb:IsA("BasePart") then limb:GetChildren() else {} do
			if j:IsA("Motor6D") or j:IsA("AnimationConstraint") then
				joints[j.Name] = j :: any
			end
		end
	end
	return { model = model, root = root, joints = joints }
end

local function pose(body: Body, p: DropActor.Pose)
	for name, joint in body.joints do
		local v = p[name]
		if v then
			Posing.set(joint, CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)))
		elseif name == "Root" then
			Posing.set(joint, CFrame.new(0, DropActor.reach(p) - STANDING, 0)) -- bent knees: lower, not in the air
		end
	end
end

local function sparks(part: BasePart, at: Vector3, away: Vector3)
	local spot = Instance.new("Attachment")
	spot.WorldPosition, spot.Parent = at, part
	spot.WorldCFrame = CFrame.lookAlong(at, away) * CFrame.Angles(-math.pi / 2, 0, 0)
	for _, it in { { Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 120, 40), 26, 26 }, { Color3.fromRGB(225, 250, 255), Color3.fromRGB(70, 225, 255), 10, 16 } } do
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = "rbxasset://textures/particles/sparkles_main.dds", 0, NumberRange.new(0.2, 0.6), NumberRange.new(it[4] * 0.4, it[4]), Vector2.new(50, 50)
		e.Size, e.Squash, e.Orientation, e.Acceleration, e.Color, e.LightEmission, e.LightInfluence, e.Parent = NumberSequence.new(0.42, 0), NumberSequence.new(2), Enum.ParticleOrientation.VelocityParallel, V(0, -46, 0), ColorSequence.new(it[1], it[2]), 1, 0, spot
		e:Emit(it[3])
	end
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness, flash.Parent = Color3.fromRGB(255, 170, 80), 12, 6, spot
	task.delay(0.08, flash.Destroy, flash)
	task.delay(0.8, spot.Destroy, spot)
end

-- In first person Roblox turns you to where the camera looks, and here that is at you.
local function turning(actor: Body, on: boolean)
	local humanoid = actor.model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = on
	end
end

local function over(s: Scene)
	scenes[s.who] = nil
	s.knife:Destroy()
	for part, was in s.hidden do
		part.LocalTransparencyModifier = was
	end
	if s.who == player then
		RunService:UnbindFromRenderStep("Takedown")
		turning(s.actor, true)
		if s.light then
			s.light:Destroy()
		end
	end
end

-- Your own view: out to one side, along the two of them, and back.
local function film(s: Scene)
	local camera = Workspace.CurrentCamera :: Camera
	local flip = V(s.side, 1, 1)
	local at, look = s.mine * (s.take.eye(s.t) * flip), s.mine * (s.take.look(s.t) * flip)
	local shot = CFrame.lookAt(at, look)
	local home = s.mine * CFrame.new(0, 2.09, -0.8)
	if player:GetAttribute("LookThird") then
		home *= CFrame.new(CameraRules.offset(0, player:GetAttribute("LookLeft") == true))
	end
	s.from = s.from or camera.CFrame
	shot = (s.from :: CFrame):Lerp(shot, smooth(0, 0.24, s.t)):Lerp(home, smooth(s.take.ends - 0.32, s.take.ends, s.t))
	for _, hit in s.take.stabs do
		if not GuiService.ReducedMotionEnabled then
			shot *= CFrame.new(0.05 * Cine.ring(s.t - hit, 9, 12), 0.09 * Cine.ring(s.t - hit, 7, 11), -0.35 * Cine.ring(s.t - hit, 1.6, 7))
		end
	end
	camera.CFrame, camera.Focus = shot, CFrame.new(look)
	if s.light then
		s.light.CFrame = CFrame.new(at + V(0, 1.6, 0))
	end
	for part in s.hidden do
		part.LocalTransparencyModifier = 1 -- GunClient shows all of you, with the gun
	end
end

Net.listen("Takedown", function(who: any, robot: any, kind: any, mine: any, his: any)
	local take = Rules.TAKES[kind]
	local char = typeof(who) == "Instance" and who:IsA("Player") and who.Character
	local actor = bodyOf(char or nil)
	if not take or not char or not actor then
		return
	end
	local right, left, hand = GunRig.getArm(char, "Right"), GunRig.getArm(char, "Left"), char:FindFirstChild("RightHand")
	if not (right and left and hand and hand:IsA("BasePart")) then
		return
	end
	if scenes[who] then
		over(scenes[who])
	end
	local knife = Instance.new("Model")
	knife.Name = "Knife"
	for _, src in kit:GetChildren() do
		if src:IsA("BasePart") and src.Name:find("^Knife_") then
			local p, seat = src:Clone(), src.PivotOffset:Inverse()
			p.Size *= SIZE
			p.Anchored, p.Massless, p.PivotOffset, p.Parent = false, true, CFrame.identity, knife
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0, weld.Parent = hand, p, GRIP * (seat.Rotation + seat.Position * SIZE), p
		end
	end
	knife.Parent = char
	local hidden: { [BasePart]: number } = {}
	local tool = char:FindFirstChildOfClass("Tool")
	for _, d in if tool then tool:GetDescendants() else {} do
		if d:IsA("BasePart") then
			hidden[d] = d.LocalTransparencyModifier
			d.LocalTransparencyModifier = 1
		end
	end
	local side = 1
	if who == player then -- the side with room for the camera
		local ray = Shots.params({ char, Workspace:FindFirstChild("ActiveRobots") :: Instance })
		local function room(way: number): number
			local from, least = mine * V(0, 0.8, -take.apart / 2), math.huge
			for _, t in { 0.35, take.kill } do
				local to = mine * (take.eye(t) * V(way, 1, 1))
				local hit = Workspace:Spherecast(from, 0.4, to - from, ray)
				least = math.min(least, if hit then hit.Distance else 99)
			end
			return least
		end
		side = if room(1) >= math.min(99, room(-1)) then 1 else -1
	end
	local gun = typeof(robot) == "Instance" and robot:FindFirstChild("Rifle")
	local rifle = if gun and robot:IsA("Model") then GunRig.getHold(robot, gun) else nil
	local s: Scene = { who = who, take = take, t = 0, actor = actor, victim = bodyOf(robot), right = right, left = left, rifle = rifle, knife = knife, hidden = hidden, mine = mine, his = his, stab = 0, side = side, from = nil, stood = actor.root.CFrame, light = nil }
	scenes[who] = s
	SoundRecipes.play("KnifeOut", if who == player then nil else actor.root)
	if who == player then
		turning(actor, false)
		local lamp, glow = Instance.new("Part"), Instance.new("PointLight") -- whichever way the sun is, you see what your hands do
		lamp.Size, lamp.Transparency, lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch, lamp.CastShadow = Vector3.one, 1, true, false, false, false, false
		glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Parent, lamp.Parent = Color3.fromRGB(255, 232, 210), 13, 1.5, false, lamp, Workspace.CurrentCamera
		s.light = lamp
		RunService:BindToRenderStep("Takedown", Enum.RenderPriority.Camera.Value + 3, function()
			film(s)
		end)
	end
end)

Posing.each(function(dt)
	for _, s in table.clone(scenes) do
		if not state:GetAttribute("Paused") then
			s.t += dt
		end
		if s.t >= s.take.ends or not s.actor.root.Parent then
			over(s)
			continue
		end
		if s.who == player then
			s.actor.root.CFrame = s.stood:Lerp(s.mine, smooth(0, Rules.CLOSE, s.t))
		end
		pose(s.actor, s.take.actor(s.t))
		local at = s.actor.root.CFrame
		GunRig.solveArm(s.right, at * Rules.hand(s.take.right, s.t), at:VectorToWorldSpace(V(1, -0.5, 0.6)))
		GunRig.solveArm(s.left, at * Rules.hand(s.take.left, s.t), at:VectorToWorldSpace(V(-1, -0.6, 0.3)))
		local victim = s.victim
		local humanoid = victim and victim.model:FindFirstChildOfClass("Humanoid")
		if victim and humanoid and humanoid.Health > 0 and victim.model.Parent then
			pose(victim, s.take.victim(s.t))
			local r, palm = s.rifle, victim.model:FindFirstChild("RightHand")
			if r and palm and palm:IsA("BasePart") and r.grip.Parent then -- it hangs from the hand that held it
				r.grip.C0 = r.torso.CFrame:ToObjectSpace(palm.CFrame * r.rightAtt.CFrame:Inverse()) * r.grip.C1
			end
		end
		local hit = s.take.stabs[s.stab + 1]
		if hit and s.t >= hit then
			s.stab += 1
			local chest = victim and victim.model:FindFirstChild("UpperTorso")
			if chest and chest:IsA("BasePart") then
				local tip = at * Rules.hand(s.take.right, hit) * V(0, -0.7, -0.3)
				sparks(chest, tip, -s.mine.LookVector + V(0, 0.6, 0))
			end
			SoundRecipes.play("KnifeStab", if s.who == player then nil else s.actor.root)
			if s.who == player then
				jolt(0.12, at.Position, 30)
			end
		end
	end
end)

-- ===== is there somebody for it?
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder, gui.Enabled, gui.Parent = "KnifeHint", false, Enum.ScreenInsets.DeviceSafeInsets, 6, false, player:WaitForChild("PlayerGui")
local tag = KeyTag(gui, Color3.fromRGB(255, 175, 80))
tag.say("Knife", "", KEY, PadRules.KNIFE)
tag.frame.Position, tag.frame.Active = UDim2.fromScale(0.5, 0.66), false
local scale = Instance.new("UIScale")
scale.Parent = tag.frame

local rested = 0
player:GetAttributeChangedSignal("Knifing"):Connect(function()
	if not player:GetAttribute("Knifing") then
		rested = os.clock() + Rules.EVERY
	end
end)
local function target(): boolean
	if player:GetAttribute("Aboard") ~= false or player:GetAttribute("Haul") == nil or os.clock() < rested or state:GetAttribute("Paused") then
		return false
	end
	for _, name in { "Dropping", "Menu", "Mortar", "Placing", "Downed", "Reviving", "Knifing", "Riding", "Throwing" } do
		if player:GetAttribute(name) then
			return false
		end
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local robots = Workspace:FindFirstChild("ActiveRobots")
	if not (root and root:IsA("BasePart") and robots) then
		return false
	end
	local spots, models = {}, {}
	for _, robot in robots:GetChildren() do
		local body, humanoid = robot:FindFirstChild("HumanoidRootPart"), robot:FindFirstChildOfClass("Humanoid")
		if body and body:IsA("BasePart") and humanoid and humanoid.Health > 0 and not robot:GetAttribute("Knifed") then
			table.insert(spots, body.Position)
			table.insert(models, robot)
		end
	end
	local i = Rules.choose(root.Position, root.CFrame.LookVector, spots)
	if not i then
		return false
	end
	return Workspace:Raycast(root.Position, spots[i] - root.Position, Shots.params({ player.Character :: Instance, robots })) == nil
end
local button: TextButton? = nil
if UserInputService.TouchEnabled then
	task.spawn(function()
		local b = player.PlayerGui:WaitForChild("GunnerHUD"):WaitForChild("KnifeButton") :: TextButton
		button = b
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Net.fire("Knife")
			end
		end)
	end)
end
UserInputService.InputBegan:Connect(function(input, processed)
	if (input.KeyCode == KEY and not processed or input.KeyCode == PadRules.KNIFE) and target() then
		Net.fire("Knife")
	end
end)
local look = 0
RunService.Heartbeat:Connect(function(dt)
	look -= dt
	if look <= 0 then
		look = 0.1
		local on = target()
		gui.Enabled = on and H.inputMode() ~= "Touch"
		if button then
			button.Visible = on
		end
		scale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
	end
end)
