--!strict
-- The ways the enemy's hover tanks take, one through each lane: level and empty all along (MapLayout keeps them so, 13 studs to each
-- side). From behind the ridge to the edge of the landing zone.
local V = Vector3.new

return table.freeze({
	{ lane = "the Beach", points = { V(-146, 0, -250), V(-150, 0, -206), V(-120, 0, -146), V(-112, 0, -78), V(-68, 0, -32) } },
	{ lane = "the Crash", points = { V(52, 0, -254), V(6, 0, -212), V(12, 0, -152), V(-14, 0, -96), V(-6, 0, -64) } },
	{ lane = "the Gully", points = { V(124, 0, -250), V(122, 0, -212), V(126, 0, -146), V(110, 0, -76), V(66, 0, -30) } },
})
