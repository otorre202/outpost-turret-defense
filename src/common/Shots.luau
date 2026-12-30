--!strict
-- What a shot meets: the shapes you see. The simple boxes that stop your feet at a wreck or a crate (MapBuild) are in a collision group
-- of their own, and shots go through that one (owner, 2026-12-24: a head over the edge of a wreck has to be hittable).
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")

local Shots = {}
Shots.BOXES = "WalkBoxes"
Shots.SCRAP, Shots.SOLDIERS = "Scrap", "Soldiers" -- pieces of a cut enemy, and who they go through (Outpost/Scrap: on each client only)
Shots.HULL, Shots.DECK, Shots.RIDERS = "Hull", "Deck", "Riders" -- a landed dropship, the floor in it, and troopers until they are out of it: too big for its door
local BOLTS = "Bolts"

if RunService:IsServer() or not RunService:IsRunning() then -- the server, or Studio while you build; the clients get the groups from there
	for _, name in { Shots.BOXES, BOLTS, Shots.SCRAP, Shots.SOLDIERS, Shots.HULL, Shots.DECK, Shots.RIDERS } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(BOLTS, Shots.BOXES, false)
	PhysicsService:CollisionGroupSetCollidable(Shots.HULL, Shots.RIDERS, false)
	PhysicsService:CollisionGroupSetCollidable(Shots.RIDERS, Shots.RIDERS, false) -- a full bay is a squeeze
	for _, name in { BOLTS, Shots.SCRAP, Shots.SOLDIERS, Shots.HULL, Shots.DECK, Shots.RIDERS } do -- not on a ship either: it flies off, and they would hang there
		PhysicsService:CollisionGroupSetCollidable(Shots.SCRAP, name, false)
	end
end

-- For the ray of a shot, or of somebody who looks where to shoot. ignore: whoever fires.
function Shots.params(ignore: { Instance }?): RaycastParams
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.CollisionGroup = Enum.RaycastFilterType.Exclude, ignore or {}, BOLTS
	return params
end

return Shots
