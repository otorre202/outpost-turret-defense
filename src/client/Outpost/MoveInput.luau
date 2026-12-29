--!strict
-- Where your soldier is asked to go. High-Fidelity Motion keeps it in the character's ControlState and leaves
-- Humanoid.MoveDirection at zero and Humanoid:Move without effect; the Legacy Humanoid has no ControlState.
local MoveInput = {}

-- World direction, its length how far the stick is pushed.
function MoveInput.get(humanoid: Humanoid): Vector3
	local control = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControlState") :: any
	return if control then control:GetState().Move or Vector3.zero else humanoid.MoveDirection
end

-- Overrides it for this frame: call after the default controls have written theirs.
function MoveInput.set(humanoid: Humanoid, direction: Vector3)
	local control = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControlState") :: any
	if control then
		control:SetField("Move", direction)
	else
		humanoid:Move(direction)
	end
end

return MoveInput
