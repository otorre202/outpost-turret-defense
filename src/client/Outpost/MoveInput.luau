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

-- What is under its feet. With High-Fidelity Motion Humanoid.FloorMaterial isn't kept up: it stays at what it was, Air on solid ground or
-- the ship's deck on the planet (seen 2026-12-28: no crouch, no slide, no steps to hear). So we ask the sensor the body stands on.
function MoveInput.floor(humanoid: Humanoid): Enum.Material
	local manager = humanoid.Parent and humanoid.Parent:FindFirstChildOfClass("ControllerManager")
	local sensor = manager and manager.GroundSensor
	local part = sensor and (sensor :: any).SensedPart
	if not sensor then
		return humanoid.FloorMaterial
	elseif not part then
		return Enum.Material.Air
	elseif part:IsA("Terrain") then
		local root, rules = humanoid.RootPart :: BasePart, RaycastParams.new()
		rules.FilterType, rules.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { part }
		local hit = workspace:Raycast(root.Position, Vector3.yAxis * -8, rules)
		return if hit then hit.Material else Enum.Material.Sand
	end
	return part.Material
end

return MoveInput
