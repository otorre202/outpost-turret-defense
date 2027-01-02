--!strict
-- Where things are on the Long Watch (A02, tests/Tools/LongWatchBuild), in the ship's own space: X right, Y up, Z aft, the middle of the
-- deck floor is 0,0,0. The side rooms: armory to port, turret workshop to starboard, and the hall of honor behind that (HallPlan).
local V, turn = Vector3.new, CFrame.Angles

local Bay = {
	aft = CFrame.new(0, 0, 16) * turn(0, math.pi, 0), -- the after end is the forward end turned half round
	map = V(-23, 0, 18), -- the map table
	pads = { -- a turret stands on each, and looks to the middle of the workshop
		MG = V(35, 0.62, -1), Mortar = V(53, 0.62, -1), Shield = V(53, 0.62, 17), Sam = V(35, 0.62, 17),
	} :: { [string]: Vector3 },
	prices = { -- the little screens by the pads: their middle, and where they look
		MG = { V(39.03, 2.8, -1), V(1, 0.364, 0) }, Mortar = { V(48.97, 2.8, -1), V(-1, 0.364, 0) },
		Shield = { V(56.57, 2.8, 19), V(-1, 0.364, 0) }, Sam = { V(31.43, 2.8, 19), V(1, 0.364, 0) },
	} :: { [string]: { Vector3 } },
	guns = { -- on the peg boards of the armory: the bay's middle at the wall, looking into the room; how far its grip is off that, and its size
		{ id = "RL04", bay = CFrame.new(-44, 0, -6), off = 0.25, size = 1.5 }, { id = "P02", bay = CFrame.new(-35.25, 0, -6), off = 0.38, size = 1.9 },
		{ id = "LMG03", bay = CFrame.new(-53.4, 0, 22) * turn(0, math.pi, 0), off = 0.7, size = 1.5 }, { id = "AR01", bay = CFrame.new(-44, 0, 22) * turn(0, math.pi, 0), off = 0.47, size = 1.5 },
		{ id = "TC16", bay = CFrame.new(-35.25, 0, 22) * turn(0, math.pi, 0), off = 0.72, size = 1.5 },
	},
	BRIDGE = 1.9, -- studs a bridge slides in, so the hatch can swing
	CLAMP = math.rad(28), -- and how far the clamp's arms open
}

-- Pod 1 to 4: which end of the bay it hangs in, and on which side as you walk up to it.
function Bay.pod(index: number): (CFrame, number)
	return if index > 2 then Bay.aft else CFrame.identity, if index % 2 == 1 then -1 else 1
end

-- Which room a place is in.
function Bay.room(at: Vector3): string
	if at.X < -29.5 then
		return "armory"
	elseif at.X < 29.5 then
		return "deck"
	elseif at.X > 64 then
		return "hall"
	end
	return if at.Z > 22.3 then "passage" else "workshop"
end

return table.freeze(Bay)
