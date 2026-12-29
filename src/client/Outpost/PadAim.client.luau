--!strict
-- With a controller the view turns slower on the sights and near an enemy, and goes along a little with one that moves (PadRules).
-- It corrects what the camera script has just turned: that starts each frame from where the camera last looked.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MoveInput = require(script.Parent:WaitForChild("MoveInput"))
local PadRules = require(Shared:WaitForChild("Rules"):WaitForChild("PadRules"))
local Shots = require(Shared:WaitForChild("Shots"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local player = Players.LocalPlayer
local STILL = 1e-4 -- radians a frame: less is no thumb
GuiService.AutoSelectGuiEnabled = false -- the View button is our menu; menus pick their own first button

local before = Vector3.zero
local target: BasePart? = nil
local seen, checked = Vector3.zero, 0

local function fighting(): boolean
	return H.inputMode() == "Gamepad" and player:GetAttribute("Aboard") == false and not (player:GetAttribute("Dropping") or player:GetAttribute("Menu") or player:GetAttribute("Mortar") or player:GetAttribute("Placing"))
end

-- The enemy nearest to the middle of the screen that you can see.
local function find(eye: CFrame): BasePart?
	local robots = Workspace:FindFirstChild("ActiveRobots")
	local best, least: BasePart?, number = nil, math.rad(PadRules.NEAR)
	for _, robot in if robots then robots:GetChildren() else {} do
		local chest = robot:FindFirstChild("UpperTorso") or robot:FindFirstChild("HumanoidRootPart")
		local humanoid = robot:FindFirstChildOfClass("Humanoid")
		if chest and chest:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			local to = chest.Position - eye.Position
			local off = eye.LookVector:Angle(to)
			if off < least and to.Magnitude < PadRules.RANGE then
				best, least = chest, off
			end
		end
	end
	if best then
		local params = Shots.params({ player.Character :: Instance })
		local hit = Workspace:Raycast(eye.Position, best.Position - eye.Position, params)
		if hit and not hit.Instance:IsDescendantOf(best.Parent :: Instance) and (hit.Position - best.Position).Magnitude > 4 then
			return nil
		end
	end
	return best
end

RunService:BindToRenderStep("PadAimBefore", Enum.RenderPriority.Camera.Value - 1, function()
	before = (Workspace.CurrentCamera :: Camera).CFrame.LookVector
end)

RunService:BindToRenderStep("PadAim", Enum.RenderPriority.Camera.Value + 1, function()
	if not fighting() then
		target = nil
		return
	end
	local camera = Workspace.CurrentCamera :: Camera
	local cf = camera.CFrame * CFrame.new((player:GetAttribute("Shoulder") :: Vector3?) or Vector3.zero) -- where it looks from in a moment (GunClient)
	if os.clock() - checked > 0.1 then
		checked = os.clock()
		local now = find(cf)
		if now ~= target then
			target, seen = now, if now then now.Position - cf.Position else Vector3.zero
		end
	end
	local yaw0, pitch0 = PadRules.angles(before)
	local yaw1, pitch1 = PadRules.angles(cf.LookVector)
	local yaw, pitch = PadRules.turn(yaw0, yaw1), pitch1 - pitch0
	local to = if target and target.Parent then target.Position - cf.Position else nil
	local pace = PadRules.pace(if to then math.deg(cf.LookVector:Angle(to)) else nil, (player:GetAttribute("Zoom") :: number?) or 1)
	local more, up = yaw * (pace - 1), pitch * (pace - 1)
	if to then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local walking = humanoid ~= nil and MoveInput.get(humanoid).Magnitude > 0.1
		if walking or math.abs(yaw) + math.abs(pitch) > STILL then -- your thumbs do the aiming; this only keeps up
			local wasYaw, wasPitch = PadRules.angles(seen)
			local isYaw, isPitch = PadRules.angles(to)
			more += PadRules.turn(wasYaw, isYaw) * PadRules.FOLLOW
			up += (isPitch - wasPitch) * PadRules.FOLLOW
		end
		seen = to
	end
	if more ~= 0 or up ~= 0 then
		camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, more, 0) * cf.Rotation * CFrame.Angles(up, 0, 0)
	end
end)
