--!strict
-- The colors of everything drawn on the screen, taken from the Long Watch itself (owner, 2027-01-01): graphite glass, ivory words and
-- pictures, amber for what you press or should watch, a thin cyan for what is ours and ready, red only for damage and the enemy.
-- What glows in the world (plasma, shields, heat) keeps its own colors.
local RGB = Color3.fromRGB
return table.freeze({
	INK = RGB(13, 16, 21), DEEP = RGB(9, 11, 15), PANEL = RGB(25, 29, 35), RAISED = RGB(41, 47, 56), KEY = RGB(57, 64, 75), OFF = RGB(82, 88, 98),
	LINE = RGB(198, 196, 186), EDGE = RGB(128, 134, 143), -- a rim on glass, and on a menu's plate
	IVORY = RGB(245, 242, 232), MUTED = RGB(178, 181, 184),
	AMBER = RGB(255, 184, 92), AMBER_DEEP = RGB(214, 142, 52), CYAN = RGB(112, 214, 244), RED = RGB(255, 82, 62), GREEN = RGB(150, 226, 172),
})
