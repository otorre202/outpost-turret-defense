--!strict
-- The frame of the glass you look through: a dark lip with a line of light along it. Rounded corners, a tray in the brow that holds armor
-- and health (OutpostUI puts them in), a low chin. All pieces share one cross-section, so nothing shows where they meet; the straight
-- parts between them are one narrow strip pulled long. Visor.client moves it, together with the instruments. Pictures: vault Assets/Visor v05/visor.py.
local HudIcons = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HudIcons"))
local Look = require(game:GetService("ReplicatedStorage").Shared.Config:WaitForChild("Look"))
local Marker = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Rules"):WaitForChild("Marker"))

local Helmet = {}
Helmet.BROW = Vector2.new(500, 75) -- HUD units: the tray's picture, which stands in the middle at the very top
Helmet.INSET = Vector2.new(40, 44) -- units from the edge of the screen to a card: clear of the lit line, and of the marks in its corners
local INK, ICE = Look.INK, Color3.fromRGB(255, 222, 190)
local CORNER, CHIN, STRIP = Vector2.new(260, 260), Vector2.new(360, 60), 48
local OUT = 24 -- pixels of the lip that lie outside the screen, for when it moves

-- Pixels to a unit of the frame and of what stands in its brow. On a phone the brow makes room for the buttons beside it.
function Helmet.scale(screen: Vector2): number
	return math.min(Marker.scale(screen), math.max(0.56, (screen.X - 330) / 560))
end

local function piece(parent: Instance, name: string, right: boolean, bottom: boolean): ImageLabel
	local l = HudIcons.new(name, parent, ICE, 0)
	l.ScaleType = Enum.ScaleType.Stretch
	local at, size = l.ImageRectOffset, l.ImageRectSize
	l.ImageRectOffset = Vector2.new(if right then at.X + size.X else at.X, if bottom then at.Y + size.Y else at.Y) -- turned over
	l.ImageRectSize = Vector2.new(if right then -size.X else size.X, if bottom then -size.Y else size.Y)
	return l
end

function Helmet.mount(gui: ScreenGui): Frame
	local frame = Instance.new("Frame")
	frame.Name, frame.Size, frame.BackgroundTransparency, frame.Visible, frame.Parent = "Frame", UDim2.fromScale(1, 1), 1, false, gui
	for _, bottom in { false, true } do -- the glass is darker towards the lip
		local shade, fall = Instance.new("Frame"), Instance.new("UIGradient")
		shade.Name, shade.Size, shade.BackgroundColor3, shade.BorderSizePixel, shade.ZIndex = "Shade", UDim2.fromScale(1, 0.15), INK, 0, 0
		shade.AnchorPoint, shade.Position = Vector2.new(0, if bottom then 1 else 0), UDim2.fromScale(0, if bottom then 1 else 0)
		fall.Rotation = if bottom then -90 else 90
		fall.Transparency, fall.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.4, 0.72), NumberSequenceKeypoint.new(1, 1) }), shade
		shade.Parent = frame
	end
	for _, it in { { 0, -OUT, 1, 0 }, { 0, 0, 1, 0, 1 }, { -OUT, 0, 0, 1 }, { 0, 0, 0, 1, 0, 1 } } :: { { number } } do -- x, y, wide, tall, from the bottom, from the right
		local rest = Instance.new("Frame")
		rest.BackgroundColor3, rest.BackgroundTransparency, rest.BorderSizePixel = INK, 0.07, 0
		rest.Position = UDim2.new(it[6] or 0, it[1], it[5] or 0, it[2])
		rest.Size, rest.Parent = UDim2.new(it[3], if it[3] == 0 then OUT else 0, it[4], if it[4] == 0 then OUT else 0), frame
	end

	local set = {}
	for _, bottom in { false, true } do
		local middle = piece(frame, if bottom then "chin" else "brow", false, bottom)
		middle.AnchorPoint, middle.Position = Vector2.new(0.5, if bottom then 1 else 0), UDim2.fromScale(0.5, if bottom then 1 else 0)
		local size = if bottom then CHIN else Helmet.BROW
		for _, right in { false, true } do
			local corner, strip = piece(frame, "corner", right, bottom), piece(frame, "strip", false, bottom)
			corner.AnchorPoint = Vector2.new(if right then 1 else 0, if bottom then 1 else 0)
			corner.Position = UDim2.fromScale(corner.AnchorPoint.X, corner.AnchorPoint.Y)
			strip.AnchorPoint = corner.AnchorPoint
			table.insert(set, { middle = middle, size = size, corner = corner, strip = strip, right = right, bottom = bottom })
		end
	end
	local function fit()
		local screen = gui.AbsoluteSize
		if screen.X < 1 then
			return
		end
		local k = Helmet.scale(screen)
		local clear = if screen.Y < 500 then 0.45 else 0.15 -- on a phone it is a hint of a frame: the buttons need the room
		for _, p in set do
			local half, wide = math.round(p.size.X * k / 2), math.round(CORNER.X * k)
			p.middle.Size = UDim2.fromOffset(half * 2, math.round(p.size.Y * k))
			p.corner.Size = UDim2.fromOffset(wide, math.round(CORNER.Y * k))
			-- from the corner to the middle; none on a narrow screen, where the two meet
			p.strip.Position = UDim2.new(if p.right then 1 else 0, if p.right then -wide else wide, if p.bottom then 1 else 0, 0)
			p.strip.Size = UDim2.new(0.5, -half - wide + 1, 0, math.round(STRIP * k))
			p.strip.Visible = screen.X / 2 > half + wide
			p.middle.ImageTransparency, p.corner.ImageTransparency, p.strip.ImageTransparency = if p.bottom then clear else clear * 0.5, clear, clear
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return frame
end

return Helmet
