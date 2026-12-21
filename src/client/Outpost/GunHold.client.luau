--!strict
-- GunHold: other players' PlasmaMG hold, posed on this client every frame:
-- chest turned, head back to the target, hands on the grip and under the barrel
-- (GunRig.poseHold). Your own view is posed by GunClient. Local only: joint
-- Transforms don't replicate, so every client runs this for everyone else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))

local TOOL_NAME = "PlasmaMG"
local localPlayer = Players.LocalPlayer

-- one Hold per equipped tool; rebuilt when the tool or character changes
local holds: { [Instance]: GunRig.Hold } = {}
setmetatable(holds :: any, { __mode = "k" })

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

RunService.PreSimulation:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player ~= localPlayer and character then
			local h = holdOf(character)
			if h then
				GunRig.poseHold(h, 1)
			end
		end
	end
end)
