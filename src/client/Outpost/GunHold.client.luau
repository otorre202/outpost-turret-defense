--!strict
-- GunHold: other players' PlasmaMG hold, posed on this client every frame:
-- chest turned, head back to the target, hands on the grip and under the barrel
-- (GunRig.poseHold), then the legs (Stride). Your own view is posed by GunClient. Local only: joint
-- Transforms don't replicate, so every client runs this for everyone else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local HeldGun = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeldGun"))
local Arsenal = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local Stride = require(script.Parent:WaitForChild("Stride"))

local TOOL_NAME = "PlasmaMG"
local localPlayer = Players.LocalPlayer

-- one Hold per equipped tool; rebuilt when the tool or character changes
local holds: { [Instance]: GunRig.Hold } = {}
setmetatable(holds :: any, { __mode = "k" })

local worn: { [Instance]: string } = {} -- which gun each tool is dressed as
setmetatable(worn :: any, { __mode = "k" })

local bodies: { [Instance]: Stride.Body } = {}
setmetatable(bodies :: any, { __mode = "k" })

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

RunService.PreSimulation:Connect(function(dt)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player ~= localPlayer and character then
			local h = holdOf(character)
			if h then
				local tool = h.grip:FindFirstAncestorOfClass("Tool")
				local id = (player:GetAttribute("Gun") :: string?) or Arsenal.START.Primary
				if tool and Arsenal.GUNS[id] and worn[tool] ~= id and HeldGun.dress(tool, id) then
					worn[tool] = id
				end
				local gun = Arsenal.GUNS[tool and worn[tool] or Arsenal.START.Primary]
				local breath, elbow = GunRig.breathe(time())
				GunRig.poseHold(h, 1, nil, nil, GunRig.restC0(h.torso) * breath * (gun.chest or CFrame.identity), elbow)
			end
			local body = bodies[character] or Stride.body(character)
			if body and not (player:GetAttribute("Downed") or player:GetAttribute("Dropping")) then
				bodies[character] = body
				Stride.pose(body, dt, player:GetAttribute("Stance") :: string?)
			end
		end
	end
end)
