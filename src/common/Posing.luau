--!strict
-- Joint poses on top of the animations. With Workspace.UseFixedSimulation (High-Fidelity Motion needs it) the Animator runs after
-- PreSimulation and writes over any Transform set there, and what runs after the Animator (BindToSimulation) may write Transforms
-- but little else. So a pose is worked out in PreSimulation, and its joints are written again after the Animator.
local RunService = game:GetService("RunService")

local Posing = {}
local running = false

type Joint = any -- Motor6D or AnimationConstraint
local posed: { [Joint]: CFrame } = {} -- this frame's poses
local mark: { [Joint]: CFrame } = {} -- the Transform as we left it: another value means the Animator has written it
local clip: { [Joint]: CFrame } = {} -- what the Animator wrote, for poses that build on it
local poses: { (dt: number) -> () } = {}

function Posing.set(joint: Joint, transform: CFrame)
	joint.Transform = transform
	posed[joint], mark[joint] = transform, joint.Transform
end

-- After the Animator. (Public for the test, like before.)
function Posing.after()
	for joint, transform in posed do
		local now = joint.Transform
		if now ~= mark[joint] then
			clip[joint] = now
			joint.Transform = transform
			mark[joint] = joint.Transform
		end
	end
end

function Posing.before(dt: number)
	for joint, transform in clip do
		joint.Transform = transform
	end
	table.clear(posed)
	table.clear(mark)
	for _, pose in poses do
		task.spawn(pose, dt) -- one that fails doesn't stop the others
	end
	for joint in clip do
		if not posed[joint] then
			clip[joint] = nil
		end
	end
end

-- Runs pose every frame. In it, read Transforms as usual and write them with Posing.set.
function Posing.each(pose: (dt: number) -> ()): () -> ()
	if not running then
		running = true
		RunService.PreSimulation:Connect(Posing.before)
		pcall(function() -- can't bind without UseFixedSimulation, and isn't needed then
			RunService:BindToSimulation(Posing.after, Enum.StepFrequency.Hz60, 3200) -- High-Fidelity's own last step is at 3100
		end)
	end
	table.insert(poses, pose)
	return function()
		local i = table.find(poses, pose)
		if i then
			table.remove(poses, i)
		end
	end
end

return Posing
