--!strict
-- What a shot meets: the shapes you see. The simple boxes that stop your feet at a wreck or a crate (MapBuild) are in a collision group
-- of their own, and shots go through that one (owner, 2026-12-24: a head over the edge of a wreck has to be hittable).
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")

local Shots = {}
Shots.BOXES = "WalkBoxes"
local BOLTS = "Bolts"

if RunService:IsServer() or not RunService:IsRunning() then -- the server, or Studio while you build; the clients get the groups from there
	for _, name in { Shots.BOXES, BOLTS } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(BOLTS, Shots.BOXES, false)
end

-- For the ray of a shot, or of somebody who looks where to shoot. ignore: whoever fires.
function Shots.params(ignore: { Instance }?): RaycastParams
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.CollisionGroup = Enum.RaycastFilterType.Exclude, ignore or {}, BOLTS
	return params
end

return Shots
