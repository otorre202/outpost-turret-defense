--!strict
-- GunHold: every soldier you see with a gun, posed on this client every frame: chest turned, head back to the target, hands on the
-- grip and under the barrel (GunRig.poseHold), all of it up or down with where they look; the gun drops for a run and a reload and
-- jumps with a shot, and the left arm throws a grenade; then the legs (Stride). Your own soldier too while you look over its shoulder (the local attribute Shoulder,
-- GunClient). Joint Transforms don't replicate, so every client runs this for everyone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local HeldGun = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeldGun"))
local Looks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Looks"))
local UnlockRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("UnlockRules"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local CameraRules = require(ReplicatedStorage.Shared:WaitForChild("Rules"):WaitForChild("CameraRules"))
local MoveRules = require(ReplicatedStorage.Shared.Rules:WaitForChild("MoveRules"))
local Net = require(ReplicatedStorage.Shared:WaitForChild("Net"))
local Posing = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Posing"))
local Stride = require(script.Parent:WaitForChild("Stride"))
local Blade = require(script.Parent:WaitForChild("Blade"))
local Wrist = require(script.Parent:WaitForChild("Wrist"))

local TOOL_NAME = "PlasmaMG"
local localPlayer = Players.LocalPlayer

-- one Hold per equipped tool; rebuilt when the tool or character changes
local holds: { [Instance]: GunRig.Hold } = {}
setmetatable(holds :: any, { __mode = "k" })

local worn: { [Instance]: string } = {} -- which gun each tool is dressed as
local lit = setmetatable({}, { __mode = "k" }) :: any -- the light each has on (UnlockRules)
setmetatable(worn :: any, { __mode = "k" })

local bodies: { [Instance]: Stride.Body } = {}
setmetatable(bodies :: any, { __mode = "k" })

-- what a soldier's gun is doing: how far up they look, how far it is down for a run or a reload, and the last shot
type Motion = { pitch: number, run: number, load: number, kick: number, thrown: number, arm: number } -- thrown: when. arm: how far the left one is off the gun
local motions: { [Instance]: Motion } = {}
setmetatable(motions :: any, { __mode = "k" })
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TracerShot").OnClientEvent:Connect(function(shooter)
	if motions[shooter] then
		motions[shooter].kick = 1
	end
end)
ReplicatedStorage.Remotes:WaitForChild("GrenadeThrown").OnClientEvent:Connect(function(who)
	if motions[who] then
		motions[who].thrown = os.clock()
	end
end)
-- The left hand from the chest: back behind the shoulder, and over it to the front.
local COCKED, LET_GO = CFrame.new(-1.5, 1.35, 0.55) * CFrame.Angles(math.rad(165), 0, math.rad(-12)), CFrame.new(-0.8, 1.15, -1.5) * CFrame.Angles(math.rad(105), math.rad(-8), 0)
local TILTS: { [string]: Vector3 } = { A = Vector3.new(9, 0, 22), B = Vector3.new(-6, 6, 46), C = Vector3.new(30, 8, 8) } -- degrees the gun is held at for each reload (ReloadTakes): level, on its side, up
local SWING, AFTER = 0.16, 0.42 -- seconds to the front, and until it is back on the gun

local told, tellAt = 0, 0
local function tell(pitch: number) -- the others see it a moment later, and smoothly
	local degrees = CameraRules.pitch(math.deg(pitch))
	if os.clock() > tellAt and math.abs(degrees - told) >= 3 then
		told, tellAt = degrees, os.clock() + 0.15
		Net.fire("AimPitch", degrees)
	end
end

local function holdOf(character: Model): GunRig.Hold?
	local tool = character:FindFirstChild(TOOL_NAME)
	if not (tool and tool:IsA("Tool")) then
		return nil
	end
	local h = holds[tool]
	if h and h.torso.Parent == character and h.grip.Parent then
		return h
	end
	local fresh = GunRig.getHold(character, tool) -- nil until the server's grip joint and the arms have streamed in
	if fresh then
		holds[tool] = fresh
	end
	return fresh
end

Posing.each(function(dt)
	local camera = workspace.CurrentCamera
	local mine = if camera then math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1)) else 0
	tell(if localPlayer:GetAttribute("Aboard") == false and not localPlayer:GetAttribute("Dropping") and not localPlayer:GetAttribute("Mortar") then mine else 0)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and not player:GetAttribute("Knifing") and (player ~= localPlayer or player:GetAttribute("Shoulder")) then -- Outpost/Takedown poses the knife
			local m = motions[player] or { pitch = 0, run = 0, load = 0, kick = 0, thrown = -math.huge, arm = 0 }
			motions[player] = m
			local root = character:FindFirstChild("HumanoidRootPart")
			local fast = root and root:IsA("BasePart") and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > (MoveRules.WALK + MoveRules.RUN) / 2
			local up = if player == localPlayer then mine else math.rad((player:GetAttribute("AimPitch") :: number?) or 0)
			m.pitch += (up - m.pitch) * (1 - math.exp(-(if player == localPlayer then 40 else 12) * dt))
			m.run += ((if fast or player == localPlayer and player:GetAttribute("Menu") then 1 else 0) - m.run) * (1 - math.exp(-9 * dt))
			m.load += ((if player:GetAttribute("Reloading") then 1 else 0) - m.load) * (1 - math.exp(-10 * dt))
			m.kick *= math.exp(-14 * dt)
			local h = holdOf(character)
			if h then
				local tool = h.grip:FindFirstAncestorOfClass("Tool")
				local id = (player:GetAttribute("Gun") :: string?) or Arsenal.START.Primary
				if tool and Arsenal.GUNS[id] and worn[tool] ~= id and HeldGun.dress(tool, id) then
					worn[tool], lit[tool] = id, nil
				end
				local light = player:GetAttribute("WornGun") or ""
				if tool and worn[tool] and lit[tool] ~= light then
					lit[tool] = light
					Looks.gun(tool, UnlockRules.worn(player, "Gun"))
				end
				local gun = Arsenal.GUNS[tool and worn[tool] or Arsenal.START.Primary]
				local breath, elbow = GunRig.breathe(time())
				local tilt = TILTS[player:GetAttribute("ReloadTake") or "A"] or TILTS.A
				local busy = CFrame.Angles(math.rad(-24) * m.run + math.rad(tilt.X) * m.load, math.rad(16) * m.run + math.rad(tilt.Y) * m.load, math.rad(tilt.Z) * m.load) * CFrame.new(0, -0.06 * m.load, 0.14 * m.kick * gun.kick)
				local waist, neck, pose = GunRig.pitched(h.torso, m.pitch, breath * (gun.chest or CFrame.identity) * busy)
				local turn, lean, cutting = Blade.body(player)
				waist *= CFrame.Angles(-lean, -turn, 0)
				neck = CFrame.Angles(lean * 0.7, turn, 0) * neck -- the eyes stay on the enemy
				GunRig.poseHold(h, 1 - cutting, waist, neck, pose, elbow)
				local since = os.clock() - m.thrown
				local off = since < AFTER or player == localPlayer and player:GetAttribute("Throwing") ~= nil
				m.arm += ((if off then 1 else 0) - m.arm) * (1 - math.exp(-16 * dt))
				local hilt = Blade.pose(player, character) -- with the sword in hand
				if m.arm > 0.02 or hilt then
					local over = if since < AFTER then math.clamp(since / SWING, 0, 1) else 0
					local grip = hilt or h.torso.CFrame * h.grip.C0 * h.grip.C1:Inverse() * h.leftAtt.CFrame
					local hand = h.torso.CFrame * COCKED:Lerp(LET_GO, over * over * (3 - 2 * over))
					GunRig.solveArm(h.left, grip:Lerp(hand, m.arm), h.torso.CFrame:VectorToWorldSpace(if hilt then Vector3.new(-0.6, -1, 0.15) else Vector3.new(-1, -0.4, 0.3)))
				end
			end
			Wrist.pose(player, character)
			local body = bodies[character] or Stride.body(character)
			if body and not (player:GetAttribute("Downed") or player:GetAttribute("Dropping")) then
				bodies[character] = body
				local aside = if h then 0 else nil
				if h and player == localPlayer and camera then -- High-Fidelity feet turn late when you stand and look round: the gun doesn't wait
					local look = body.root.CFrame:VectorToObjectSpace(camera.CFrame.LookVector)
					aside = math.atan2(-look.X, -look.Z)
				end
				Stride.pose(body, dt, player:GetAttribute("Stance") :: string?, aside)
				if h then
					Blade.legs(player, body.joints, (body.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude)
				end
			end
		end
	end
end)
