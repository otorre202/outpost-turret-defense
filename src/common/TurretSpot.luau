--!strict
-- May a turret stand here? The hologram asks on the client, the server asks again before it sends the pod.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local TurretRules = require(script.Parent:WaitForChild("Rules"):WaitForChild("TurretRules"))

local TurretSpot = {}

local solid = OverlapParams.new()
solid.RespectCanCollide = true -- the simple boxes you walk into, not the shapes a bolt meets
local FOOT = 3.4 -- studs from its middle to where its legs stand
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { Workspace.Terrain }

local function down(at: Vector3): RaycastResult?
	return Workspace:Raycast(at + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), ground)
end

local function near(tag: string, at: Vector3, but: Instance?): number
	local best = math.huge
	for _, thing in CollectionService:GetTagged(tag) do
		if thing ~= but and thing:IsA("PVInstance") and thing:IsDescendantOf(Workspace) then
			best = math.min(best, ((thing:GetPivot().Position - at) * Vector3.new(1, 0, 1)).Magnitude)
		end
	end
	return best
end

-- yaw: radians, the way it will face. moving: a turret that is leaving its place for this one. why: what to tell the player when the answer is no.
function TurretSpot.check(at: Vector3, yaw: number, moving: Model?): (boolean, CFrame, string)
	local hit = down(at)
	local cf = CFrame.new(if hit then hit.Position else at) * CFrame.Angles(0, yaw, 0)
	if not hit or hit.Material == Enum.Material.Water then
		return false, cf, "No solid ground here"
	end
	local low, high = hit.Position.Y, hit.Position.Y
	for i = 0, 3 do
		local a = i * math.pi / 2
		local edge = down(hit.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * FOOT)
		if not edge then
			return false, cf, "No solid ground here"
		end
		low, high = math.min(low, edge.Position.Y), math.max(high, edge.Position.Y)
	end
	if hit.Normal.Y < math.cos(math.rad(TurretRules.SLOPE)) or high - low > 2 * FOOT * math.tan(math.rad(TurretRules.SLOPE)) then
		return false, cf, "The ground is too steep"
	elseif math.min(near("DropSpot", hit.Position), near("TurretZone", hit.Position)) > TurretRules.HOME then -- the test map has a zone of its own
		return false, cf, "Too far from your landing zone"
	elseif near("Turret", hit.Position, moving) < TurretRules.APART then
		return false, cf, "Too close to another turret"
	end
	for _, part in Workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.5, 0), Vector3.new(5, 6, 5), solid) do
		if not part:IsA("Terrain") and not (moving and part:IsDescendantOf(moving)) then
			return false, cf, "Something is in the way"
		end
	end
	if Workspace:Raycast(hit.Position + Vector3.new(0, 1, 0), Vector3.new(0, 250, 0)) then
		return false, cf, "The pod needs open sky"
	end
	return true, cf, ""
end

return TurretSpot
