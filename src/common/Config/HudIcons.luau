--!strict
-- The visor's pictures: one sheet of white line drawings, tinted where they are used. The guns, turrets and the Guardian are drawn from their own
-- models (vault Assets/Visor v02 and Guardian_v01). shell: the helmet round the glass.
local HudIcons = {}
HudIcons.SHEET, HudIcons.SHELL = "rbxassetid://115494298498597", "rbxassetid://112259935973301"

local AT: { [string]: { number } } = { -- x, y, width, height
	TC16 = { 0, 0, 512, 168 }, AR01 = { 0, 172, 512, 168 }, LMG03 = { 0, 344, 512, 168 }, P02 = { 0, 516, 512, 168 }, RL04 = { 0, 688, 512, 168 },
	MG = { 512, 0, 256, 232 }, Mortar = { 768, 0, 256, 232 }, Shield = { 512, 236, 256, 232 }, Sam = { 768, 236, 256, 232 }, Air = { 760, 752, 256, 232 },
	cone = { 512, 480, 256, 256 }, dot = { 776, 480, 128, 128 }, hatch = { 776, 616, 128, 128 },
	line = { 8, 868, 240, 32 }, slot = { 280, 864, 128, 128 }, plate = { 416, 864, 128, 128 }, arrow = { 552, 864, 64, 64 }, diamond = { 620, 864, 64, 64 },
}
HudIcons.NAMES = AT

function HudIcons.show(label: ImageLabel, name: string)
	local r = AT[name]
	label.Image, label.ImageRectOffset, label.ImageRectSize = HudIcons.SHEET, Vector2.new(r[1], r[2]), Vector2.new(r[3], r[4])
end

function HudIcons.new(name: string, parent: Instance, color: Color3, clear: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name, l.BackgroundTransparency, l.ImageColor3, l.ImageTransparency = name, 1, color, clear
	HudIcons.show(l, name)
	l.Parent = parent
	return l
end

return HudIcons
