--!strict
-- What the ship's two showrooms are made of (TurretHall, ArmoryHall): lit stages, lamps, wall screens and light strips in the deck.
-- origin: the room's own space, laid out as the turret bay is (door at X 29, going in along +X). BayPlan.turned makes the other one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HudIcons"))
local ShipLight = require(script.Parent:WaitForChild("ShipLight"))

local ShowRoom = {}
local V, RGB = Vector3.new, Color3.fromRGB
ShowRoom.CYAN, ShowRoom.PALE, ShowRoom.GOLD, ShowRoom.GREEN = RGB(70, 225, 255), RGB(239, 245, 249), RGB(255, 190, 72), RGB(120, 230, 165)
ShowRoom.STEEL, ShowRoom.DARK, ShowRoom.GLASS = RGB(86, 95, 104), RGB(30, 36, 43), RGB(6, 18, 30)
ShowRoom.DISPLAY = Fonts.display()
ShowRoom.BODY = Fonts.body(Enum.FontWeight.Bold)
local CYAN, PALE, GOLD, STEEL, DARK = ShowRoom.CYAN, ShowRoom.PALE, ShowRoom.GOLD, ShowRoom.STEEL, ShowRoom.DARK
local PX = 50 -- a stud of screen
local TALL = 3.7

export type Screen = {
	at: Vector3, to: Vector3, wide: number, picture: string, title: string, line: string,
	tell: (coin: GuiObject, words: TextLabel) -> (), -- fills in what it costs or whose it is; called again with every change of `watch`
	watch: { string },
}

function ShowRoom.new(room: Model, origin: CFrame)
	local low = ShipLight.lowQuality()
	local kit = { low = low }
	function kit.part(name: string, size: Vector3, at: CFrame, color: Color3, glow: boolean?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, origin * at, color
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = if glow then Enum.Material.Neon else Enum.Material.Metal
		p.Parent = room
		return p
	end
	function kit.disc(name: string, at: Vector3, wide: number, tall: number, color: Color3, glow: boolean?): Part
		local p = kit.part(name, V(tall, wide, wide), CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), color, glow)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	function kit.text(parent: Instance, words: string, font: Font, size: number, color: Color3, at: UDim2, room_: UDim2): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Text, t.FontFace, t.TextSize, t.TextColor3 = 1, words, font, size, color
		t.Position, t.Size, t.TextXAlignment, t.TextYAlignment, t.TextWrapped, t.Parent = at, room_, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, true, parent
		return t
	end
	function kit.face(on: BasePart, bright: number): SurfaceGui
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness, gui.SizingMode, gui.PixelsPerStud, gui.Parent = Enum.NormalId.Front, 0, bright, Enum.SurfaceGuiSizingMode.PixelsPerStud, PX, on
		return gui
	end
	function kit.light(kind: string, at: CFrame, color: Color3, range: number, bright: number, angle: number?): Light
		local p = kit.part("Light", V(0.2, 0.2, 0.2), at, DARK)
		p.Transparency = 1
		local l = Instance.new(kind) :: any
		l.Color, l.Range, l.Brightness = color, range, bright
		if angle then
			l.Angle, l.Face = angle, Enum.NormalId.Front
		end
		l.Parent = p
		return l
	end

	-- An empty screen on the wall: frame, arms, glass and the scan lines that say it is one.
	function kit.panel(at: Vector3, to: Vector3, wide: number, tall: number): Frame
		local cf = CFrame.lookAlong(at, to)
		kit.part("Screen frame", V(wide + 0.5, tall + 0.5, 0.3), cf * CFrame.new(0, 0, 0.2), DARK)
		for _, s in { -1, 1 } do
			kit.part("Screen light", V(wide + 0.5, 0.09, 0.12), cf * CFrame.new(0, s * (tall + 0.62) / 2, 0.06), CYAN, true)
			kit.part("Screen arm", V(0.3, 1.1, 0.9), cf * CFrame.new(s * wide * 0.32, 0, 0.7), STEEL)
		end
		local gui = kit.face(kit.part("Screen glass", V(wide, tall, 0.06), cf, ShowRoom.GLASS), 1.25)
		local back = Instance.new("Frame")
		back.Size, back.BorderSizePixel, back.BackgroundColor3, back.Parent = UDim2.fromScale(1, 1), 0, PALE, gui
		local shade = Instance.new("UIGradient")
		shade.Rotation, shade.Color, shade.Parent = 90, ColorSequence.new(RGB(16, 56, 82), RGB(5, 16, 28)), back
		local lines = Instance.new("Frame")
		lines.Size, lines.BorderSizePixel, lines.BackgroundColor3, lines.BackgroundTransparency, lines.Parent = UDim2.fromScale(1, 1), 0, CYAN, 0.94, back
		local scan = Instance.new("UIGradient")
		scan.Rotation, scan.TileMode, scan.Scale, scan.Parent = 90, Enum.GradientTileMode.Repeat, 0.03, lines
		scan.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.51, 1), NumberSequenceKeypoint.new(1, 1) })
		return back
	end

	-- A screen that shows one thing: its drawing, name, a line on it, and what it costs. A gun's drawing is long, so it lies along the top.
	function kit.screen(info: Screen)
		local back, player = kit.panel(info.at, info.to, info.wide, TALL), game:GetService("Players").LocalPlayer
		local size = HudIcons.NAMES[info.picture]
		local long, wide = size[3] / size[4] > 2, info.wide * PX
		local picture = HudIcons.new(info.picture, back, CYAN, 0)
		picture.Position, picture.Size = UDim2.fromOffset(12, if long then 14 else 18), if long then UDim2.fromOffset(232, 76) else UDim2.fromOffset(164, 149)
		HudIcons.light(picture, info.picture, 0.35)
		local x, y = if long then 14 else 180, if long then 90 else 12
		kit.text(back, info.title, ShowRoom.DISPLAY, if #info.title > 11 then 27 else 36, PALE, UDim2.fromOffset(x, y + (if #info.title > 11 and long then 6 else 0)), UDim2.new(0, wide - x - 6, 0, 40))
		kit.text(back, info.line, ShowRoom.BODY, if long then 21 else 23, RGB(196, 216, 228), UDim2.fromOffset(x, if long then 132 else 104), UDim2.fromOffset(wide - x - 8, 76)).LineHeight = 0.92
		local coin = Instance.new("Frame")
		coin.Position, coin.Size, coin.BorderSizePixel, coin.BackgroundColor3, coin.Parent = UDim2.fromOffset(180, 57), UDim2.fromOffset(36, 36), 0, GOLD, back
		local middle = coin:Clone()
		middle.AnchorPoint, middle.Position, middle.Size, middle.BackgroundColor3, middle.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.56, 0.56), RGB(214, 138, 34), coin
		for _, f in { coin, middle } do
			local c = Instance.new("UICorner")
			c.CornerRadius, c.Parent = UDim.new(1, 0), f
		end
		local words = kit.text(back, "", ShowRoom.DISPLAY, if long then 25 else 40, GOLD, if long then UDim2.fromOffset(wide - 112, 34) else UDim2.fromOffset(224, 52), UDim2.fromOffset(if long then 106 else 190, 46))
		local function show()
			info.tell(coin, words)
		end
		for _, name in info.watch do
			player:GetAttributeChangedSignal(name):Connect(show)
		end
		show()
	end

	-- A lamp in the ceiling with its light in the air, onto something `wide` below it.
	function kit.lamp(at: Vector3, wide: number)
		kit.disc("Lamp", at + V(0, 10.75, 0), 1.7, 0.7, DARK)
		local lens = kit.disc("Lens", at + V(0, 10.38, 0), 1.2, 0.08, RGB(255, 244, 224), true)
		kit.light("SpotLight", CFrame.new(at + V(0, 10.2, 0)) * CFrame.Angles(-math.pi / 2, 0, 0), RGB(255, 240, 218), 15, 7, 62).Shadows = not low
		local up, down, cone = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		up.Parent, down.Parent = lens, lens
		up.WorldPosition, down.WorldPosition = origin * (at + V(0, 10.3, 0)), origin * (at + V(0, 1, 0))
		cone.Attachment0, cone.Attachment1, cone.FaceCamera, cone.LightEmission, cone.LightInfluence = up, down, true, 1, 0
		cone.Width0, cone.Width1, cone.Color = 1.2, wide * 0.95, ColorSequence.new(RGB(255, 238, 212))
		cone.Transparency, cone.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.6, 0.965), NumberSequenceKeypoint.new(1, 1) }), lens
	end

	-- The way in: two strips in the deck. to: how far they run.
	function kit.strips(to: number)
		local from = 30.3
		for _, s in { -1, 1 } do
			kit.part("Deck strip", V(to - from, 0.05, 0.09), CFrame.new((from + to) / 2, 0.03, 8 + s * 2.9), CYAN, true).Transparency = 0.35
			kit.part("Deck strip rim", V(to - from, 0.04, 0.34), CFrame.new((from + to) / 2, 0.02, 8 + s * 2.9), DARK)
		end
	end
	-- a soft light over it all, so no corner drowns
	function kit.fill()
		for _, at in { V(34, 8.6, 8), V(47, 8.6, 8) } do
			kit.light("PointLight", CFrame.new(at), RGB(206, 226, 255), 19, 1.15)
		end
	end
	return kit
end

return ShowRoom
