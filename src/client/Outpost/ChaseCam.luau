--!strict
-- The view over somebody else's shoulder, for whoever watches from the ship: the same place your own third-person view has (CameraRules),
-- turned the way they look (their root, and AimPitch), and a little late, so that it glides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CameraRules = require(Shared:WaitForChild("Rules"):WaitForChild("CameraRules"))

local EYE = 0.68 -- over the middle of the head
local solid = RaycastParams.new()
solid.FilterType, solid.IgnoreWater = Enum.RaycastFilterType.Include, true

-- Returns step(model, dt): the camera, or nil while there is nothing to look at. A new model: straight there.
return function(): (Model, number) -> CFrame?
	local last: Model? = nil
	local eye, look, back = Vector3.zero, CFrame.identity, 0
	return function(model, dt)
		local root, head = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Head")
		if not (root and root:IsA("BasePart") and head and head:IsA("BasePart")) then
			return nil
		end
		local who = Players:GetPlayerFromCharacter(model)
		local pitch = if who then math.rad((who:GetAttribute("AimPitch") :: number?) or 0) else 0
		local flat = (root.CFrame.LookVector * Vector3.new(1, 0, 1))
		local want = CFrame.lookAlong(Vector3.zero, if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis) * CFrame.Angles(pitch, 0, 0)
		local at = root.Position + Vector3.new(0, 1.41 + EYE, 0) -- not the head: that bobs
		local fresh = model ~= last
		last = model
		eye = if fresh then at else eye:Lerp(at, 1 - math.exp(-16 * dt))
		look = if fresh then want else look:Lerp(want, 1 - math.exp(-9 * dt)):Orthonormalize()
		local offset = CameraRules.offset(0, false)
		solid.FilterDescendantsInstances = { Workspace.Terrain, Workspace:FindFirstChild("OutpostArena") :: Instance }
		local from = CFrame.new(eye) * look
		local side = from * Vector3.new(offset.X, offset.Y, 0)
		local wall = Workspace:Spherecast(from.Position, CameraRules.WIDE, side - from.Position, solid)
		side = if wall then from.Position + (side - from.Position) * math.clamp((wall.Distance - 0.2) / (side - from.Position).Magnitude, 0, 1) else side
		local behind = Workspace:Spherecast(side, CameraRules.WIDE, -look.LookVector * (offset.Z + CameraRules.GAP), solid)
		local room = CameraRules.reach(offset.Z, if behind then behind.Distance else nil)
		back = if fresh or room < back then room else back + (room - back) * (1 - math.exp(-6 * dt))
		return CFrame.new(side - look.LookVector * back) * look
	end
end
