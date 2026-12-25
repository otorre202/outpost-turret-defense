--!strict
-- What the HUD is made of: light on the visor, not boxes. A plate is a soft shadow that keeps words readable, a thin tint that is thicker
-- at the rim, fine lines that drift down, and an edge along which a glint travels. A bar is a row of leaning pieces; what you lose
-- flashes and fades. Pictures: HudIcons (vault Assets/Visor v03). Everything else is Roblox's own gradients and shadows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local HudIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HudIcons"))

local Holo = {}
Holo.CYAN, Holo.HEAT = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local PALE, DARK = Color3.fromRGB(235, 250, 255), Color3.fromRGB(4, 13, 24)
local ROOM = 24 -- the light round a pane, in the picture's pixels
local LINES = 4 -- HUD units from one fine line to the next

local key = NumberSequenceKeypoint.new
local SCAN = NumberSequence.new({ key(0, 0), key(0.4, 0), key(0.5, 1), key(1, 1) })
local GLINT = NumberSequence.new({ key(0, 0.45), key(0.42, 0.4), key(0.5, 0), key(0.58, 0.4), key(1, 0.45) })

type Live = { on: GuiObject, scan: UIGradient, glint: UIGradient, off: number }
local plates: { Live } = {}

-- The soft shadow behind light, so it reads against a bright sky. Stretched, not sliced: on a tilted plate the slices show their seams.
function Holo.haze(parent: GuiObject, clear: number): ImageLabel
	local haze = HudIcons.new("haze", parent, DARK, clear)
	haze.AnchorPoint, haze.Position, haze.Size, haze.ZIndex = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.new(1.35, 40, 1.35, 40), -4
	return haze
end

-- Lights a plate up behind what `parent` holds. right: for the right half of the screen, its cut corners are the other way round.
function Holo.plate(parent: GuiObject, right: boolean?, color: Color3?)
	local tint = color or Holo.CYAN
	local function slice(name: string, clear: number, c: Color3, z: number): ImageLabel
		local l = HudIcons.new(name, parent, c, clear)
		l.ScaleType, l.SliceCenter, l.SliceScale = Enum.ScaleType.Slice, Rect.new(72, 72, 88, 88), 0.5
		l.Position, l.Size, l.ZIndex = UDim2.fromOffset(-ROOM / 2, -ROOM / 2), UDim2.new(1, ROOM, 1, ROOM), z
		return l
	end
	Holo.haze(parent, 0.34)
	slice(if right then "paneR" else "pane", 0.72, tint, -3)
	local rim = slice(if right then "rimR" else "rim", 0.05, tint, -1)
	local glint = Instance.new("UIGradient")
	glint.Rotation, glint.Transparency, glint.Parent = 25, GLINT, rim

	local lines = Instance.new("Frame")
	lines.Name, lines.BorderSizePixel, lines.BackgroundColor3, lines.BackgroundTransparency, lines.ZIndex = "Lines", 0, tint, 0.9, -2
	lines.Position, lines.Size, lines.Parent = UDim2.fromOffset(2, 13), UDim2.new(1, -4, 1, -26), parent -- between the cut corners
	local scan = Instance.new("UIGradient")
	scan.Rotation, scan.TileMode, scan.Transparency, scan.Parent = 90, Enum.GradientTileMode.Repeat, SCAN, lines
	table.insert(plates, { on = parent, scan = scan, glint = glint, off = #plates * 0.9 })
end

-- The light round words and numbers.
function Holo.glow(text: TextLabel, color: Color3?, clear: number?): UIShadow
	local s = Instance.new("UIShadow")
	s.Mode, s.Color, s.Transparency = Enum.ApplyShadowMode.Text, color or Holo.CYAN, clear or 0.45
	s.BlurRadius, s.Offset, s.Parent = UDim.new(0, 9), UDim2.new(), text
	return s
end

-- A row of n pieces, w by h, in `parent`. right: it empties from the left. Returns set(share from 0 to 1, color).
function Holo.bar(parent: GuiObject, n: number, w: number, h: number, right: boolean?): (share: number, color: Color3) -> ()
	local pitch = w / n
	local wide, tall = 80 * (pitch - math.min(2, pitch * 0.2)) / 48, 56 * h / 28 -- a piece is 48 by 28 in its 80 by 56 picture
	local on: { ImageLabel }, empty: { ImageLabel }, was = {}, {}, table.create(n, 0)
	for i = 1, n do
		for _, name in { "segoff", "seg" } do
			local l = HudIcons.new(name, parent, Holo.CYAN, if name == "seg" then 1 else 0.45)
			l.AnchorPoint, l.Position, l.Size = Vector2.one / 2, UDim2.new(0, (i - 0.5) * pitch, 0.5, 0), UDim2.fromOffset(wide, tall)
			l.ZIndex = if name == "seg" then 2 else 1
			table.insert(if name == "seg" then on else empty, l)
		end
	end
	return function(share, tint)
		local color = tint:Lerp(PALE, 0.22) -- light, not paint
		for i, piece in on do
			local place = if right then n - i else i - 1
			local lit = math.clamp(share * n - place, 0, 1)
			local lost = lit < was[i] - 0.01
			empty[i].ImageColor3 = color
			if lit > 0 then
				piece.ImageColor3, piece.ImageTransparency = color, 0.55 * (1 - lit)
			elseif lost then -- gone: it flashes and fades
				piece.ImageColor3, piece.ImageTransparency = PALE, 0
				TweenService:Create(piece, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { ImageTransparency = 1, ImageColor3 = color }):Play()
			end
			was[i] = lit
		end
	end
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for _, p in plates do
		local tall = p.on.AbsoluteSize.Y
		if tall > 0 and p.on.Visible then
			p.scan.Scale = LINES / tall
			p.scan.Offset = Vector2.new(0, (now * 9 % LINES) / tall)
			p.glint.Offset = Vector2.new(((now + p.off) % 7) / 1.6 * 2 - 1, 0) -- across in a second and a half, then five of rest
		end
	end
end)

return Holo
