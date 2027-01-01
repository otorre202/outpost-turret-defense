--!strict
-- What the HUD is made of: the visor's own glass and light. A plate is a dark pane with a lit line round it, along which a glint
-- travels. A bar is a row of leaning pieces; what you lose flashes and fades. Pictures: HudIcons (vault Assets/Visor v03).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local HudIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HudIcons"))

local Holo = {}
Holo.CYAN, Holo.HEAT, Holo.LINE = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60), Color3.fromRGB(104, 200, 255) -- LINE: the visor's rim
local PALE, DARK = Color3.fromRGB(235, 250, 255), Color3.fromRGB(5, 13, 23)

local key = NumberSequenceKeypoint.new
local GLINT = NumberSequence.new({ key(0, 0.55), key(0.4, 0.5), key(0.5, 0), key(0.6, 0.5), key(1, 0.55) })

type Live = { on: GuiObject, glint: UIGradient, off: number }
local plates: { Live } = {}

-- The soft shadow behind light, so it reads against a bright sky. Stretched, not sliced: on a tilted plate the slices show their seams.
function Holo.haze(parent: GuiObject, clear: number): ImageLabel
	local haze = HudIcons.new("haze", parent, DARK, clear)
	haze.AnchorPoint, haze.Position, haze.Size, haze.ZIndex = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.new(1.35, 40, 1.35, 40), -4
	return haze
end

-- The glass behind what `parent` holds: the visor's own dark lip and lit line (Helmet), as a card, so all of the HUD is one thing.
-- right: for the right half of the screen, its light comes from the other corner.
function Holo.plate(parent: GuiObject, right: boolean?, color: Color3?)
	local tint = color or Holo.LINE
	local glass, round = Instance.new("Frame"), Instance.new("UICorner")
	glass.Name, glass.BorderSizePixel, glass.BackgroundColor3, glass.BackgroundTransparency, glass.Size, glass.ZIndex = "Glass", 0, Color3.new(1, 1, 1), 0.2, UDim2.fromScale(1, 1), -3
	round.CornerRadius, round.Parent = UDim.new(0, 10), glass
	local depth = Instance.new("UIGradient") -- a little of its light in the glass, from the line above
	depth.Rotation, depth.Color, depth.Parent = 90, ColorSequence.new(DARK:Lerp(tint, 0.2), DARK), glass
	local line, glow, glint = Instance.new("UIStroke"), Instance.new("UIShadow"), Instance.new("UIGradient")
	line.Thickness, line.Color, line.Parent = 1.6, tint, glass
	glint.Rotation, glint.Transparency, glint.Parent = if right then 155 else 25, GLINT, line
	glow.Color, glow.Transparency, glow.BlurRadius, glow.Offset, glow.Parent = tint, 0.72, UDim.new(0, 9), UDim2.new(), glass
	glass.Parent = parent
	table.insert(plates, { on = parent, glint = glint, off = #plates * 0.9 })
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
		if p.on.Visible then
			p.glint.Offset = Vector2.new(((now + p.off) % 7) / 1.6 * 2 - 1, 0) -- across in a second and a half, then five of rest
		end
	end
end)

return Holo
