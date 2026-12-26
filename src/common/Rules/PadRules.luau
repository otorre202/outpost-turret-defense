--!strict
-- Playing with a controller (owner, 2026-12-24: PS5 and Xbox). What the buttons are called, and the help a thumbstick needs to aim. Pure.
local PadRules = {}

-- What each button does in the fight. The D-pad and the shoulder buttons are in TurretSlots.
PadRules.FIRE, PadRules.AIM, PadRules.RELOAD, PadRules.SWAP = Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY
PadRules.RUN, PadRules.LOW, PadRules.MENU = Enum.KeyCode.ButtonL3, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonSelect
PadRules.PLASMA, PadRules.EMP, PadRules.KNIFE = Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR3 -- held, held and pressed; a tap on EMP's is the class gadget
PadRules.HOLD = 0.6 -- seconds SWAP is held to call the ride home, B to skip a film, and the D-pad for an aircraft instead of a turret
PadRules.TAP = 0.2 -- seconds: held longer, it aims the EMP

local XBOX: { [string]: string } = {
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y", ButtonL1 = "LB", ButtonR1 = "RB", ButtonL2 = "LT", ButtonR2 = "RT",
	ButtonL3 = "left stick", ButtonR3 = "right stick", ButtonSelect = "View", DPadLeft = "D-pad left", DPadRight = "D-pad right", DPadUp = "D-pad up", DPadDown = "D-pad down",
}
local PLAYSTATION: { [string]: string } = {
	ButtonA = "Cross", ButtonB = "Circle", ButtonX = "Square", ButtonY = "Triangle", ButtonL1 = "L1", ButtonR1 = "R1", ButtonL2 = "L2", ButtonR2 = "R2", ButtonSelect = "Touchpad",
}
-- The name on the button itself.
function PadRules.word(button: string, playstation: boolean): string
	return (if playstation then PLAYSTATION[button] else nil) or XBOX[button] or button
end

-- ===== aiming
PadRules.NEAR = 5 -- degrees from the middle of the screen: from here on the view turns slower
PadRules.SLOWEST = 0.5 -- times the usual speed, right on an enemy
PadRules.FOLLOW = 0.35 -- how much of an enemy's own movement the view makes by itself, while you use a stick
PadRules.RANGE = 220 -- studs

-- off: degrees between where you look and the enemy nearest to that; nil: nobody there. zoom: 1, less on the sights.
function PadRules.pace(off: number?, zoom: number): number
	local near = if off then math.clamp(1 - off / PadRules.NEAR, 0, 1) else 0
	return zoom * (1 + (PadRules.SLOWEST - 1) * near)
end

-- Which way a look points: yaw and pitch, in radians.
function PadRules.angles(look: Vector3): (number, number)
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Unit.Y, -1, 1))
end

-- The short way from a to b, in radians.
function PadRules.turn(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

return table.freeze(PadRules)
