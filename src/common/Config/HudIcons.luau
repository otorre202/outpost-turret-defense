--!strict
-- Every picture of the HUD, the shops and the menus: white, tinted where they are used. The guns, turrets, aircraft, grenades and the knife are
-- drawn from their own models, solid with dark gaps, so that they read small (vault Assets/Visor v04/solid.py). VISOR: the frame
-- round the glass in pieces (Helmet) and the sword (Visor v05/visor.py). HOLO: the light round them (glow and the drawing's name) and the pieces Holo builds with (Visor v03/holo.py). GLYPHS: the small
-- signs, by the name H.icon takes (Visor v04/glyphs.py).
local HudIcons = {}
HudIcons.SHEET, HudIcons.VISOR = "rbxassetid://122882069442134", "rbxassetid://108260066034209"
HudIcons.HOLO, HudIcons.GLYPHS = "rbxassetid://94573594398635", "rbxassetid://113046349748368"

local AT: { [string]: { number } } = { -- x, y, width, height
	TC16 = { 0, 0, 512, 168 }, AR01 = { 0, 172, 512, 168 }, LMG03 = { 0, 344, 512, 168 }, P02 = { 0, 516, 512, 168 }, RL04 = { 0, 688, 512, 168 },
	MG = { 512, 0, 256, 232 }, Mortar = { 768, 0, 256, 232 }, Shield = { 512, 236, 256, 232 }, Sam = { 768, 236, 256, 232 }, Air = { 760, 752, 256, 232 },
	Strafe = { 512, 740, 122, 111 }, Bomb = { 637, 740, 122, 111 },
	cone = { 512, 480, 256, 256 }, dot = { 776, 480, 128, 128 }, hatch = { 776, 616, 128, 128 },
	line = { 8, 868, 240, 32 }, slot = { 280, 864, 128, 128 }, plate = { 416, 864, 128, 128 }, arrow = { 552, 864, 64, 64 }, diamond = { 620, 864, 64, 64 },
}
HudIcons.NAMES = AT
local LIGHT: { [string]: { number } } = {
	glowTC16 = { 0, 0, 160, 74 }, glowAR01 = { 164, 0, 160, 74 }, glowLMG03 = { 328, 0, 160, 74 }, glowP02 = { 492, 0, 160, 74 }, glowRL04 = { 656, 0, 160, 74 },
	glowMG = { 0, 78, 80, 74 }, glowMortar = { 84, 78, 80, 74 }, glowShield = { 168, 78, 80, 74 }, glowSam = { 252, 78, 80, 74 }, glowAir = { 336, 78, 80, 74 },
	glowStrafe = { 420, 78, 76, 70 }, glowBomb = { 500, 78, 76, 70 },
	pane = { 0, 260, 160, 160 }, rim = { 164, 260, 160, 160 }, paneR = { 412, 440, 160, 160 }, rimR = { 576, 440, 160, 160 }, haze = { 328, 260, 160, 160 },
	seg = { 492, 260, 80, 56 }, segoff = { 576, 260, 80, 56 }, dial = { 0, 440, 384, 384 },
}
HudIcons.LIGHT = LIGHT
local SIGNS: { [string]: { number } } = {
	Plasma = { 0, 640, 256, 256 }, Emp = { 256, 640, 256, 256 }, Knife = { 512, 640, 256, 256 },
	glowPlasma = { 768, 640, 80, 80 }, glowEmp = { 852, 640, 80, 80 }, glowKnife = { 768, 724, 80, 80 },
}
for i, name in {
	"arrow-rotate-right", "arrow-rotate-left", "check", "x", "hit", "chevron-large-left", "chevron-large-right", "arrow-large-up",
	"plus-large", "minus-large", "pause-large", "play-large", "clock", "crosshairs", "cube", "rocket",
	"eye", "gear", "heart-pulse", "lightning-bolt", "shield-check", "person", "person-wave", "person-crouching",
	"two-arrows-left-right", "radius", "controller", "snow",
} do
	SIGNS[name] = { (i - 1) % 8 * 128, (i - 1) // 8 * 128, 128, 128 }
end
HudIcons.SIGNS = SIGNS
local FRAME: { [string]: { number } } = {
	brow = { 0, 0, 1000, 150 }, strip = { 1010, 0, 4, 96 }, chin = { 0, 156, 720, 120 }, corner = { 0, 284, 520, 520 },
	SWORD = { 524, 284, 500, 164 }, glowSWORD = { 524, 456, 160, 74 },
}
HudIcons.FRAME = FRAME

function HudIcons.show(label: ImageLabel, name: string)
	local r = AT[name] or LIGHT[name] or SIGNS[name] or FRAME[name]
	label.Image, label.ImageRectOffset, label.ImageRectSize = if AT[name] then HudIcons.SHEET elseif LIGHT[name] then HudIcons.HOLO elseif SIGNS[name] then HudIcons.GLYPHS else HudIcons.VISOR, Vector2.new(r[1], r[2]), Vector2.new(r[3], r[4])
	local glow = label:FindFirstChild("Glow")
	if glow and glow:IsA("ImageLabel") then
		HudIcons.show(glow, "glow" .. name)
	end
end

-- Puts its light round a drawing. It follows the drawing's color, and dims with it.
function HudIcons.light(label: ImageLabel, name: string, strength: number)
	local wide, room = label.ImageRectSize, math.floor(label.ImageRectSize.X / 8)
	local glow = Instance.new("ImageLabel")
	glow.Name, glow.BackgroundTransparency, glow.ZIndex, glow.ScaleType = "Glow", 1, -1, Enum.ScaleType.Fit
	glow.AnchorPoint, glow.Position = Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1 + 2 * room / wide.X, 1 + 2 * room / wide.Y)
	HudIcons.show(glow, "glow" .. name)
	local function follow()
		glow.ImageColor3, glow.ImageTransparency = label.ImageColor3, 1 - (1 - label.ImageTransparency) * strength
	end
	label:GetPropertyChangedSignal("ImageColor3"):Connect(follow)
	label:GetPropertyChangedSignal("ImageTransparency"):Connect(follow)
	follow()
	glow.Parent = label
end

function HudIcons.new(name: string, parent: Instance, color: Color3, clear: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name, l.BackgroundTransparency, l.ImageColor3, l.ImageTransparency, l.ScaleType = name, 1, color, clear, Enum.ScaleType.Fit -- a square one in a gun's wide place
	HudIcons.show(l, name)
	l.Parent = parent
	return l
end

return HudIcons
