--!strict
-- The gun on your visor: a line drawing of the one in your hands that drains with the drum, the count, a row of rounds, and the three
-- you carry with their keys, which in a fight only come up while you swap. GunClient tells it what to show; phones get it smaller, without the keys (TouchLayout places it).
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Marker = require(Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local GrenadeRules = require(Shared.Rules:WaitForChild("GrenadeRules"))

local PadRules = require(Shared.Rules:WaitForChild("PadRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Holo = require(script.Parent:WaitForChild("Holo"))
local Helmet = require(script.Parent:WaitForChild("Helmet"))

local AmmoPanel = {}
local DISPLAY = Fonts.display()
local BODY = Fonts.body()
local FRIENDLY, HEAT = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local DARK, PALE, MUTED = Color3.fromRGB(8, 17, 29), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 195, 210)
local WIDE, TALL, SHORT = 276, 164, 110 -- SHORT: without what you carry
local SWAP = 3 -- seconds that shows after a swap
local TICKS = 30
local GUN = { at = UDim2.fromOffset(14, 2), size = UDim2.fromOffset(168, 55), words = 57 }
local BLADE = { at = UDim2.fromOffset(18, 3), size = UDim2.fromOffset(240, 79), words = 80 } -- the drawing's place and size, and where the words start: a blade has nothing to count, so it fills the plate

local function text(parent: Instance, name: string, font: Font, size: number, color: Color3, at: UDim2, anchor: Vector2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency = name, font, size, color, 1
	t.TextStrokeColor3, t.TextStrokeTransparency = DARK, 0.6 -- readable against snow and sun
	t.AutomaticSize, t.AnchorPoint, t.Position, t.Size, t.Parent = Enum.AutomaticSize.XY, anchor, at, UDim2.new(), parent
	return t
end

-- What is left shows bright, from the stock to the muzzle: a gradient, so it also works on a tilted plate.
local function drain(share: number): NumberSequence
	local at = math.clamp(1 - share, 0.002, 0.998)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(math.max(0.001, at - 0.001), 1), NumberSequenceKeypoint.new(at, 0), NumberSequenceKeypoint.new(1, 0) })
end

export type Panel = {
	frame: Frame,
	gun: (id: string) -> (),
	carry: (slots: { [string]: string }, held: string) -> (),
	count: (rounds: number, most: number, low: boolean, note: string?) -> (), -- note: what to say when it is low
	loading: (share: number) -> (),
}

function AmmoPanel.new(parent: Instance): Panel
	local frame = Instance.new("Frame")
	frame.Name, frame.Size, frame.BackgroundTransparency = "Weapon", UDim2.fromOffset(WIDE, TALL), 1
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	Holo.plate(frame, true)

	local drawing = Instance.new("Frame")
	drawing.Name, drawing.BackgroundTransparency, drawing.Position, drawing.Size, drawing.Parent = "Gun", 1, GUN.at, GUN.size, frame
	local dim, bright = HudIcons.new("TC16", drawing, FRIENDLY, 0.68), HudIcons.new("TC16", drawing, FRIENDLY, 0)
	HudIcons.light(dim, "TC16", 1.3)
	dim.Size, bright.Size = UDim2.fromScale(1, 1), UDim2.fromScale(1, 1)
	local left = Instance.new("UIGradient")
	left.Parent = bright

	local label = text(frame, "Label", DISPLAY, 13, PALE, UDim2.fromOffset(20, 57), Vector2.zero)
	local name = text(frame, "Name", BODY, 13, MUTED, UDim2.fromOffset(20, 75), Vector2.zero)
	local number = text(frame, "Ammo", DISPLAY, 40, PALE, UDim2.fromOffset(WIDE - 18, 22), Vector2.new(1, 0))
	local halo = Holo.glow(number)
	Holo.glow(label, nil, 0.6)
	local most = text(frame, "Max", BODY, 16, MUTED, UDim2.fromOffset(WIDE - 19, 70), Vector2.new(1, 0))

	local row = Instance.new("Frame")
	row.Name, row.BackgroundTransparency, row.Position, row.Size, row.Parent = "Rounds", 1, UDim2.fromOffset(20, 94), UDim2.fromOffset(WIDE - 38, 10), frame
	local fill = Holo.bar(row, TICKS, WIDE - 38, 10, true) -- the row empties from the left, as the drawing does

	-- what you carry
	type Mini = { box: Frame, picture: ImageLabel, key: TextLabel, edge: UIStroke }
	local minis: { [string]: Mini } = {}
	local belt = Instance.new("Frame")
	belt.Name, belt.BackgroundTransparency, belt.Position, belt.Size, belt.Parent = "Belt", 1, UDim2.fromOffset(18, 114), UDim2.fromOffset(WIDE - 36, 42), frame
	for i, slot in Arsenal.SLOTS do
		local box = Instance.new("Frame")
		box.Name, box.BackgroundColor3, box.BorderSizePixel, box.Size, box.Position, box.Parent = slot, DARK, 0, UDim2.new(0, 76, 1, 0), UDim2.fromOffset((i - 1) * 82, 0), belt
		local round, edge = Instance.new("UICorner"), Instance.new("UIStroke")
		round.CornerRadius, round.Parent = UDim.new(0, 5), box
		edge.Color, edge.Thickness, edge.Parent = FRIENDLY, 1.5, box
		local key = text(box, "Key", BODY, 12, MUTED, UDim2.fromOffset(5, 1), Vector2.zero)
		key.Text = tostring(i)
		local picture = HudIcons.new("TC16", box, FRIENDLY, 0.5)
		HudIcons.light(picture, "TC16", 0.8)
		picture.AnchorPoint, picture.Position, picture.Size = Vector2.one / 2, UDim2.new(0.5, 0, 0.5, 3), UDim2.fromOffset(66, 23)
		minis[slot] = { box = box, picture = picture, key = key, edge = edge }
	end

	-- the grenades under it: a pip for each one, and the next filling up. Phones have them on the buttons
	local throws = Instance.new("Frame")
	throws.Name, throws.BackgroundTransparency, throws.Position, throws.Size, throws.Parent = "Throws", 1, UDim2.new(0, 0, 1, 8), UDim2.fromOffset(WIDE, 42), frame
	Holo.plate(throws, true)
	local pips: { () -> () } = {}
	for i, kind in { "Plasma", "Emp" } do
		local info, tint = GrenadeRules.KINDS[kind], if kind == "Emp" then Color3.fromRGB(165, 135, 255) else FRIENDLY
		local box = Instance.new("Frame")
		box.Name, box.BackgroundTransparency, box.Size, box.Position, box.Parent = kind, 1, UDim2.new(0.5, -20, 1, 0), UDim2.new((i - 1) / 2, 14 - (i - 1) * 6, 0, 0), throws
		local picture = HudIcons.new(kind, box, tint, 0)
		HudIcons.light(picture, kind, 0.8)
		picture.AnchorPoint, picture.Position, picture.Size = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.fromOffset(28, 32)
		local key = text(box, "Key", BODY, 13, PALE, UDim2.new(1, -4, 0.5, 0), Vector2.new(1, 0.5))
		key.Text = GrenadeRules.KEYS[kind].Name
		local glyph = H.padGlyph(if kind == "Emp" then PadRules.EMP else PadRules.PLASMA, 24, box)
		glyph.AnchorPoint, glyph.Position = Vector2.new(1, 0.5), UDim2.new(1, 0, 0.5, 0)
		local lights: { Frame } = {}
		for n = 1, info.carry do
			local back = Instance.new("Frame")
			back.BorderSizePixel, back.BackgroundColor3, back.BackgroundTransparency, back.Size, back.Position, back.Parent = 0, tint, 0.75, UDim2.fromOffset(20, 7), UDim2.new(0, 34 + (n - 1) * 24, 0.5, -3), box
			local full = back:Clone()
			full.BackgroundTransparency, full.Position, full.Parent = 0, UDim2.new(), back
			lights[n] = full
		end
		table.insert(pips, function()
			local name = GrenadeRules.attribute(kind)
			local left, wait = Players.LocalPlayer:GetAttribute(name) :: number?, Players.LocalPlayer:GetAttribute(name .. "Next") :: number?
			box.Visible = left ~= nil
			local ready = (left or 0) > 0
			picture.ImageColor3, picture.ImageTransparency = if ready then tint else MUTED, if ready then 0 else 0.5
			for n, light in lights do
				local share = if n <= (left or 0) then 1 elseif n == (left or 0) + 1 and wait then 1 - wait / info.every else 0
				light.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
				light.BackgroundTransparency = if n <= (left or 0) then 0 else 0.45
			end
			key.Visible, glyph.Visible = H.inputMode() == "KeyboardMouse", H.inputMode() == "Gamepad"
		end)
	end
	local function count()
		throws.Visible = not UserInputService.TouchEnabled and Players.LocalPlayer:GetAttribute(GrenadeRules.attribute("Plasma")) ~= nil -- none aboard
		for _, pip in pips do
			pip()
		end
	end
	for kind in GrenadeRules.KINDS do
		for _, tail in { "", "Next" } do
			Players.LocalPlayer:GetAttributeChangedSignal(GrenadeRules.attribute(kind) .. tail):Connect(count)
		end
	end
	H.onInputChanged(count)
	count()

	local swap = H.padGlyph(PadRules.SWAP, 24, belt) -- the next gun
	swap.AnchorPoint, swap.Position = Vector2.new(0, 0.5), UDim2.new(0, -30, 0.5, 0)
	local player, open, swapped = Players.LocalPlayer, true, 0
	local function unfold()
		local want = player:GetAttribute("Aboard") ~= false or os.clock() - swapped < SWAP
		if want ~= open then
			open, belt.Visible, name.Visible = want, want, want and H.inputMode() ~= "Touch"
			TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(WIDE, if want then TALL else SHORT) }):Play()
		end
	end
	player:GetAttributeChangedSignal("Aboard"):Connect(unfold)

	local function fit()
		local touch = UserInputService.TouchEnabled
		scale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize) * (if touch then 0.62 else 1)
		if not touch then -- upper right, across from the turrets
			local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
			frame.AnchorPoint, frame.Position = Vector2.new(1, 0), UDim2.new(1, -Helmet.INSET.X * Helmet.scale(screen), 0, math.max(66, screen.Y * 0.08))
		end
		name.Visible = open and not touch
		for _, it in minis do
			it.key.Visible = H.inputMode() == "KeyboardMouse"
		end
		swap.Visible = H.inputMode() == "Gamepad"
	end
	(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	H.onInputChanged(fit)
	fit()

	return {
		frame = frame,
		gun = function(id)
			HudIcons.show(dim, id)
			HudIcons.show(bright, id)
			label.Text, name.Text = Arsenal.GUNS[id].label, string.upper(Arsenal.GUNS[id].name)
			local counts = not Arsenal.GUNS[id].melee
			number.Visible, most.Visible, row.Visible = counts, counts, counts
			local at = if counts then GUN else BLADE
			drawing.Position, drawing.Size, label.Position = at.at, at.size, UDim2.fromOffset(20, at.words)
			name.AnchorPoint = Vector2.new(if counts then 0 else 1, 0)
			name.Position = if counts then UDim2.fromOffset(20, 75) else UDim2.fromOffset(WIDE - 20, at.words)
			if not counts then
				dim.ImageColor3, bright.ImageColor3, left.Transparency = FRIENDLY, FRIENDLY, NumberSequence.new(0)
			end
		end,
		carry = function(slots, held)
			swapped = os.clock()
			unfold()
			task.delay(SWAP + 0.05, unfold)
			for slot, it in minis do
				local id = slots[slot]
				it.box.Visible = id ~= nil
				if not id then
					continue
				end
				local mine = id == held
				HudIcons.show(it.picture, id)
				it.picture.ImageTransparency, it.picture.ImageColor3 = if mine then 0 else 0.35, if mine then FRIENDLY else MUTED
				it.key.TextColor3, it.edge.Transparency = if mine then PALE else MUTED, if mine then 0 else 0.75
				it.box.BackgroundColor3, it.box.BackgroundTransparency = if mine then FRIENDLY else DARK, if mine then 0.78 else 0.6
			end
		end,
		count = function(rounds, all, low, note)
			local share, color = math.clamp(rounds / math.max(1, all), 0, 1), if low then HEAT else FRIENDLY
			number.Text, number.TextColor3, halo.Color = tostring(rounds), if low then HEAT else PALE, color
			most.Text = if low then note or (if H.inputMode() == "KeyboardMouse" then "RELOAD  R" elseif H.inputMode() == "Gamepad" then `RELOAD  {string.upper(H.padWord(PadRules.RELOAD))}` else "RELOAD") else "/ " .. all
			most.TextColor3 = if low then HEAT else MUTED
			dim.ImageColor3, bright.ImageColor3, left.Transparency = color, color, drain(share)
			fill(share, color)
		end,
		loading = function(share)
			most.Text, most.TextColor3 = "RELOADING", HEAT
			dim.ImageColor3, bright.ImageColor3, left.Transparency = HEAT, HEAT, drain(share)
			fill(share, HEAT)
		end,
	}
end

return AmmoPanel
