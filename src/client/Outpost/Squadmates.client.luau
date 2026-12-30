--!strict
-- What you hear of the other soldiers up close: their boots, their kit, a jump, a slide and a reload. Your own are in Movement and GunClient.
-- Also silences Roblox's stock contacts on every soldier, you too; it keeps swimming, climbing and the rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GunReload = require(ReplicatedStorage:WaitForChild("GunReload"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Footfall = require(Shared:WaitForChild("Rules"):WaitForChild("Footfall"))
local GunRules = require(Shared.Rules:WaitForChild("GunRules"))
local MoveRules = require(Shared.Rules:WaitForChild("MoveRules"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local FLAT = Vector3.new(1, 0, 1)
local NEAR = 70 -- studs you hear a soldier's boots and hands from
local LOUD = 2.5 -- over your own: these fall off with distance
local STOCK = { Running = true, Jumping = true, Landing = true }

type Mate = { last: Vector3?, phase: number, left: boolean, air: boolean, stance: string?, load: thread? }
local mates: { [Player]: Mate } = {}

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function near(root: BasePart?): boolean
	local camera = Workspace.CurrentCamera
	return root ~= nil and camera ~= nil and (root.Position - camera.CFrame.Position).Magnitude < NEAR
end

local function step(player: Player, m: Mate)
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) or not near(root) or humanoid.Health <= 0 or player:GetAttribute("Downed") or player:GetAttribute("Dropping") or player:GetAttribute("Riding") then
		m.last, m.stance = nil, nil
		return
	end
	local stance = player:GetAttribute("Stance") :: string?
	if stance == "slide" and m.stance ~= "slide" then
		SoundRecipes.play("Slide", root, LOUD)
	end
	m.stance = stance
	local state = humanoid:GetState()
	local air = state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
	local took, landed = air and not m.air, m.air and not air
	m.air = air
	if took then
		SoundRecipes.play("Pack", root, LOUD)
	end
	local at, last = root.Position, m.last
	m.last = at
	if not last or air or stance == "slide" then
		return
	end
	local speed = (root.AssemblyLinearVelocity * FLAT).Magnitude
	local pace = stance or (if speed > (MoveRules.WALK + MoveRules.RUN) / 2 then "run" else "stand")
	local hit
	m.phase, hit = Footfall.advance(m.phase, ((at - last) * FLAT).Magnitude, pace)
	if not (hit or landed) then
		return
	end
	-- FloorMaterial is only worked out for your own soldier, so look at the ground
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = { player.Character :: Instance }
	local ground = Workspace:Raycast(at, Vector3.new(0, -8, 0), ray)
	local cue = ground and Footfall.cue(ground.Material, m.left)
	local gain = LOUD * (if landed then 1.3 elseif pace == "run" then 1.17 elseif pace == "crouch" then 0.42 else 0.82)
	m.left = not m.left
	if cue then
		SoundRecipes.play(cue, root, gain)
	end
	if m.left or landed then
		SoundRecipes.play("Webbing", root, 0.63 * gain)
	end
end

-- The same moments as in your own hands, at the speed of their gun. It ends when the server says the gun is loaded.
local function reload(player: Player, m: Mate)
	if m.load then
		task.cancel(m.load)
		m.load = nil
	end
	if player:GetAttribute("Reloading") ~= true then
		return
	end
	local id = player:GetAttribute("Gun") :: string?
	local gun = if id and Arsenal.GUNS[id] then id else Arsenal.START.Primary
	local pace = GunRules.of(player, gun, "Reload") / GunReload.REF_DURATION
	m.load = task.spawn(function()
		local started = time()
		for _, marker in GunReload.MARKERS do
			local waitFor = marker.t * pace - (time() - started)
			if waitFor > 0 then task.wait(waitFor) end
			local root = rootOf(player)
			local cue = GunReload.cue(marker.name, gun)
			if cue and near(root) then
				SoundRecipes.reload(cue, gun, root, LOUD)
			end
		end
	end)
end

local function hush(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local function mute(o: Instance)
		if STOCK[o.Name] and (o:IsA("Sound") or o:IsA("AudioPlayer")) then
			o.Volume = 0
		end
	end
	root.ChildAdded:Connect(mute)
	for _, o in root:GetChildren() do
		mute(o)
	end
end

local function join(player: Player)
	player.CharacterAdded:Connect(hush)
	if player.Character then
		task.spawn(hush, player.Character)
	end
	if player ~= Players.LocalPlayer then
		local m: Mate = { phase = 0.7, left = false, air = false }
		mates[player] = m
		player:GetAttributeChangedSignal("Reloading"):Connect(function()
			reload(player, m)
		end)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	join(player)
end
Players.PlayerRemoving:Connect(function(player)
	local m = mates[player]
	mates[player] = nil
	if m and m.load then
		task.cancel(m.load)
	end
end)

RunService.Heartbeat:Connect(function()
	for player, m in mates do
		step(player, m)
	end
end)
