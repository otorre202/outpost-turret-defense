--!strict
-- The hall of honor (owner, 2026-12-30: "a room to display the suits, grand and awesome like a hall of fame"): a passage off the workshop into a
-- round, domed hall of twelve sides. You walk past the suits from the first to the one nobody has yet; the place next to the first is
-- yours. Where they stand, in the ship's own space (BayPlan).
local HallPlan = {}
local turn = CFrame.Angles

HallPlan.CENTER = Vector3.new(84.5, 0, 27) -- of its floor
HallPlan.STAND, HallPlan.TOP = 17.11, 1.54 -- a pedestal: from the middle, and how high
HallPlan.APEX = { at = 17.9, top = 1.9 } -- the last one, on its steps before the golden wings
HallPlan.SUITS = { 7, 9, 3, 11, 1, 0 } -- the side each suit (ArmorRules) has, counted from the far end; the way in is 6
HallPlan.YOU = 5

-- Side k, seen from the middle: X goes out to it.
function HallPlan.side(k: number): CFrame
	return CFrame.new(HallPlan.CENTER) * turn(0, math.rad(30 * k), 0)
end
-- What stands there looks along -Z, into the hall. Its feet.
function HallPlan.stand(k: number): CFrame
	local apex = k == HallPlan.SUITS[#HallPlan.SUITS]
	return HallPlan.side(k) * CFrame.new(if apex then HallPlan.APEX.at else HallPlan.STAND, if apex then HallPlan.APEX.top else HallPlan.TOP, 0) * turn(0, math.pi / 2, 0)
end

return table.freeze(HallPlan)
