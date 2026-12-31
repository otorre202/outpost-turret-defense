--!strict
-- A soldier in our suit that isn't a player: the crew aboard, and whoever rides home, for the film. No Humanoid and no Animator, so nothing
-- moves him but Dummy.pose.
local StarterPlayer = game:GetService("StarterPlayer")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local DropActor = require(Shared:WaitForChild("Rules"):WaitForChild("DropActor"))
local SuitKit = require(Shared:WaitForChild("SuitKit"))

local Dummy = {}
export type Joints = { [string]: AnimationConstraint }
export type Dummy = { model: Model, root: BasePart, joints: Joints }

-- tier: which suit (ArmorRules); nil: the crew's.
function Dummy.new(parent: Instance, pack: boolean, tier: number?): Dummy?
	local soldier = StarterPlayer:WaitForChild("StarterCharacter", 10)
	if not soldier then
		return nil
	end
	local model = soldier:Clone() :: Model
	if tier then
		SuitKit.wear(model, tier)
	end
	local joints: Joints = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Humanoid") or d:IsA("LuaSourceContainer") or (not pack and d:IsA("BasePart") and d.Name:find("Backpack")) then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
		elseif d:IsA("AnimationConstraint") then
			joints[d.Name] = d
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored, root.Transparency = true, 1
	model.Parent = parent
	return { model = model, root = root, joints = joints }
end

-- look: degrees the head turns on top of the pose.
function Dummy.pose(joints: Joints, pose: DropActor.Pose, look: number?)
	for name, joint in joints do
		local v = pose[name] or Vector3.zero
		if look and name == "Neck" then
			v += Vector3.new(0, look, 0)
		end
		joint.Transform = CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
	end
end

return Dummy
