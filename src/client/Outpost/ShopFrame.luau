--!strict
-- The picture shop the ship's stations share (owner, 2026-12-24: easy to see and look through, pictures first, kids may play). On top
-- everything there is, as pictures; below the one you picked, big and moving, with one line on it and room for the station's own buttons.
-- WorkshopMenu and ArmoryMenu fill it. A phone gets the same with its own sizes: at(object, on a big screen, on a phone).
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local ShopRules = require(Shared:WaitForChild("Rules"):WaitForChild("ShopRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local UiSound = require(script.Parent:WaitForChild("UiSound"))
local Showcase = require(script.Parent:WaitForChild("Showcase"))

local ShopFrame = {}
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local RGB = Color3.fromRGB
ShopFrame.PANEL, ShopFrame.RAISED, ShopFrame.DEEP, ShopFrame.EDGE = Look.PANEL, Look.RAISED, Look.DEEP, Look.CYAN
ShopFrame.PALE, ShopFrame.MUTED, ShopFrame.GOLD, ShopFrame.INK, ShopFrame.GREEN, ShopFrame.OFF = Look.IVORY, Look.MUTED, Look.AMBER, RGB(30, 21, 12), Look.GREEN, Look.OFF
ShopFrame.DISPLAY = Fonts.display()
ShopFrame.BODY = Fonts.body(Enum.FontWeight.Bold)
local PANEL, RAISED, DEEP, EDGE = ShopFrame.PANEL, ShopFrame.RAISED, ShopFrame.DEEP, ShopFrame.EDGE
local PALE, MUTED, GOLD, INK, GREEN, OFF, DISPLAY, BODY = ShopFrame.PALE, ShopFrame.MUTED, ShopFrame.GOLD, ShopFrame.INK, ShopFrame.GREEN, ShopFrame.OFF, ShopFrame.DISPLAY, ShopFrame.BODY
local BIG, SMALL = Vector2.new(1180, 720), Vector2.new(700, 344) -- the panel, in its own units; UIScale fits it to the screen

export type Item = { id: string, title: string, line: string }
export type Spot = { number } -- x, y, width, height, text size
export type Money = (n: number, color: Color3) -> ()
export type Tile = { button: TextButton, stroke: UIStroke, price: Frame, amount: Money, gem: Frame, gems: Money, own: TextLabel, view: ViewportFrame }
export type Options = {
	name: string, order: number, title: string, items: { Item },
	apart: number, -- after this many tiles there is a gap
	stations: { string }, -- the ship's stations that open it
	first: (() -> string)?, -- the item it opens at; the last one you looked at when not given
	picture: number?, -- the share of the stage the moving picture takes, from the top; all of it when not given
	watch: { string }, -- the player attributes it depends on
	aboard: () -> boolean, sheet: StyleSheet,
}

function ShopFrame.new(o: Options)
	local scrimGui = H.screen(o.name .. "Scrim", o.order - 1, Enum.ScreenInsets.None, o.sheet)
	local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", { Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false })
	local gui = H.screen(o.name .. "Menu", o.order, Enum.ScreenInsets.DeviceSafeInsets, o.sheet)
	local shop = {
		chosen = o.items[1], tiles = {} :: { [string]: Tile },
		told = nil :: string?, -- the server said no
		bought = 0, -- when: what comes up next lies under the finger that just pressed BUY
		refresh = function() end, -- the station fills this in
	}

	-- ===== pieces =====
	local spots: { { o: GuiObject, big: Spot, small: Spot } } = {}
	function shop.at(thing: GuiObject, big: Spot, small: Spot)
		table.insert(spots, { o = thing, big = big, small = small })
	end
	local at = shop.at
	function shop.box(parent: Instance, name: string, color: Color3?, corner: number?, line: Color3?): Frame
		local f = Instance.new("Frame")
		f.Name, f.BorderSizePixel, f.BackgroundTransparency, f.Parent = name, 0, if color then 0 else 1, parent
		f.BackgroundColor3 = color or PANEL
		if corner then
			local c = Instance.new("UICorner")
			c.CornerRadius, c.Parent = UDim.new(0, corner), f
		end
		if line then
			local s = Instance.new("UIStroke")
			s.Color, s.Thickness, s.Transparency, s.Parent = line, 2, 0.45, f
		end
		return f
	end
	local box = shop.box
	function shop.text(parent: Instance, name: string, font: Font, color: Color3, words: string, left: boolean?): TextLabel
		local t = Instance.new("TextLabel")
		t.Name, t.FontFace, t.TextColor3, t.Text, t.BackgroundTransparency = name, font, color, words, 1
		t.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		t.TextWrapped, t.Parent = true, parent
		return t
	end
	local text = shop.text
	function shop.icon(parent: Instance, name: string, color: Color3): ImageLabel
		local i = H.icon(name, 24, parent)
		i.ImageColor3 = color
		return i
	end
	function shop.row(parent: Instance, gap: number)
		local l = Instance.new("UIListLayout")
		l.FillDirection, l.Padding, l.HorizontalAlignment, l.VerticalAlignment, l.SortOrder, l.Parent = Enum.FillDirection.Horizontal, UDim.new(0, gap), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center, Enum.SortOrder.LayoutOrder, parent
	end
	-- A coin for points and a crystal for Xenite, with their number.
	function shop.money(parent: Instance, crystal: boolean, order: number, big: number, small: number): (Frame, Money)
		local f = box(parent, if crystal then "Xenite" else "Points")
		f.LayoutOrder, f.AutomaticSize = order, Enum.AutomaticSize.X
		at(f, { 0, 0, 0, big * 1.3 }, { 0, 0, 0, small * 1.3 })
		shop.row(f, 6)
		local sign: GuiObject = if crystal then HudIcons.new("diamond", f, EDGE, 0) else box(f, "Coin", GOLD, 99, INK)
		local k = if crystal then 1.15 else 0.86
		at(sign, { 0, 0, big * k, big * k }, { 0, 0, small * k, small * k })
		if not crystal then
			local ring = box(sign, "Ring", Look.AMBER_DEEP, 99)
			ring.AnchorPoint, ring.Position, ring.Size = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.56, 0.56)
		end
		local n = text(f, "Number", DISPLAY, GOLD, "0")
		n.LayoutOrder, n.AutomaticSize, n.TextWrapped = 2, Enum.AutomaticSize.X, false
		at(n, { 0, 0, 0, big * 1.3, big }, { 0, 0, 0, small * 1.3, small })
		return f, function(value, color)
			n.Text, n.TextColor3 = ShopRules.number(value), color
		end
	end
	function shop.press(parent: Instance, name: string, color: Color3, fn: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor, b.BorderSizePixel, b.BackgroundColor3 = name, "", true, 0, color
		local c = Instance.new("UICorner")
		c.CornerRadius, c.Parent, b.Parent = UDim.new(0, 10), b, parent
		b.Activated:Connect(fn)
		return b
	end
	function shop.ready(b: TextButton, on: boolean)
		b.BackgroundColor3 = if on then GOLD else OFF
		b:SetAttribute("Ready", on)
	end
	function shop.shake(thing: GuiObject)
		thing.Rotation = 1.6
		TweenService:Create(thing, TweenInfo.new(0.35, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	end
	function shop.num(name: string): number
		local v = player:GetAttribute(name)
		return if typeof(v) == "number" then v else 0
	end
	-- A green plate that says it is yours. Returns it, and what sets its two lines.
	function shop.yours(parent: Instance, big: Spot, small: Spot): (Frame, (word: string, how: string) -> ())
		local plate = box(parent, "Mine", RAISED, 12, GREEN)
		at(plate, big, small)
		local word, how = text(plate, "Word", DISPLAY, GREEN, ""), text(plate, "How", BODY, PALE, "")
		at(word, { 0, big[4] * 0.15, big[3], 60, 44 }, { 0, small[4] * 0.12, small[3], 36, 26 })
		at(how, { 20, big[4] * 0.56, big[3] - 40, 40, 24 }, { 8, small[4] * 0.54, small[3] - 16, 26, 15 })
		return plate, function(a, b)
			word.Text, how.Text = a, b
		end
	end
	-- One upgrade: its sign, what it does, how far it is (pips) and the button that buys the next one.
	-- set(level, most, what it is now and next, price in points and Xenite)
	function shop.upgrade(parent: Instance, info: { stat: string, word: string, icon: string }, big: Spot, small: Spot, pips: number, buy: () -> ()): (level: number, most: number, now: string, next: string, points: number, xenite: number) -> ()
		local f = box(parent, info.stat, RAISED, 10)
		at(f, big, small)
		local h, k = big[4], small[4]
		at(shop.icon(f, info.icon, EDGE), { 14, h / 2 - 22, 44, 44, 40 }, { 7, k / 2 - 12, 23, 23, 21 })
		at(text(f, "Word", DISPLAY, PALE, info.word, true), { 74, h * 0.09, 250, 30, 21 }, { 37, 0, 140, k * 0.55, 13 })
		local gain = text(f, "Gain", BODY, GREEN, "", true)
		gain.RichText = true
		at(gain, { 74, h * 0.4, 262, 24, 19 }, { 178, 0, 98, k, 13 })
		local dots = {}
		for n = 1, pips do
			local p, w = box(f, "Pip" .. n, OFF, 4), 220 / pips
			at(p, { 74 + (n - 1) * w, h * 0.76, w - (if pips > 8 then 3 else 6), 11 }, { 37 + (n - 1) * 130 / pips, k * 0.6, 130 / pips - (if pips > 8 then 2 else 4), 7 })
			dots[n] = p
		end
		local b: TextButton
		b = shop.press(f, "Upgrade", GOLD, function()
			if os.clock() - shop.bought < 0.8 then
				return
			elseif b:GetAttribute("Ready") then
				buy()
			else
				shop.shake(b)
			end
		end)
		at(b, { 344, h * 0.11, 230, h * 0.78 }, { 278, 3, 136, k - 6 })
		shop.row(b, 12)
		local price, points = shop.money(b, false, 1, 27, 17)
		local gem, gems = shop.money(b, true, 2, 25, 16)
		local max = text(b, "Max", DISPLAY, GREEN, "MAX")
		max.AutomaticSize = Enum.AutomaticSize.X
		at(max, { 0, 0, 0, 40, 28 }, { 0, 0, 0, 24, 18 })
		return function(level, most, now, next, p, x)
			local full = level >= most
			gain.Text = if full then now else `<font color="#EFF5F9">{now}</font>  >  {next}`
			for n, dot in dots do
				dot.BackgroundColor3 = if n <= level then EDGE else OFF
			end
			local a, c = ShopRules.short(shop.num("Points"), shop.num("Xenite"), { points = p, xenite = x })
			local rich = a + c == 0 and not full
			shop.ready(b, rich)
			max.Visible, price.Visible, gem.Visible = full, not full, not full and x > 0
			points(p, if rich then INK else MUTED)
			gems(x, if rich then INK else MUTED)
		end
	end

	-- ===== the frame round it =====
	local panel = box(gui, "Panel", PANEL, 14, Look.EDGE)
	panel.AnchorPoint, panel.Position, panel.BackgroundTransparency, panel.Visible = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), 0.04, false
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local dialog: any = nil
	at(text(panel, "Title", DISPLAY, PALE, o.title, true), { 28, 16, 520, 52, 36 }, { 14, 4, 330, 34, 22 })
	local purse = box(panel, "Purse", DEEP, 10)
	shop.row(purse, 22)
	at(purse, { 706, 16, 300, 52 }, { 404, 4, 196, 34 })
	local _, setPoints = shop.money(purse, false, 1, 28, 19)
	local _, setXenite = shop.money(purse, true, 2, 28, 19)
	local close = H.button(panel, "Close", { icon = "x", tag = "QuietButton", height = 52, key = Enum.KeyCode.M, gamepad = Enum.KeyCode.ButtonB, onPress = function()
		dialog.close()
	end })
	close.AutomaticSize = Enum.AutomaticSize.None
	at(close, { 1022, 16, 130, 52 }, { 610, 4, 76, 34 })
	close:FindFirstChildOfClass("UISizeConstraint"):Destroy()

	-- ===== the pictures on top =====
	local pick: (item: Item) -> ()
	local count = #o.items
	local wide, narrow = (1132 - 26 - 8 * (count - 1)) / count, (676 - 10 - 6 * (count - 1)) / count
	for i, item in o.items do
		local later = if i > o.apart then 1 else 0
		local b = shop.press(panel, item.id, RAISED, function()
			pick(item)
		end)
		at(b, { 24 + (i - 1) * (wide + 8) + later * 26, 82, wide, 156 }, { 12 + (i - 1) * (narrow + 6) + later * 10, 44, narrow, 82 })
		b.SelectionGained:Connect(function()
			pick(item)
		end)
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode, stroke.Color, stroke.Parent = Enum.ApplyStrokeMode.Border, EDGE, b
		local view = Instance.new("ViewportFrame")
		view.Name, view.BackgroundTransparency, view.Parent = "Picture", 1, b
		at(view, { 6, 4, wide - 12, 88 }, { 4, 2, narrow - 8, 54 })
		local name = text(b, "Name", BODY, PALE, item.title)
		name.TextWrapped = false
		at(name, { 0, 92, wide, 24, 17 }, { 0, 0, 0, 0, 1 }) -- a phone has the name below, on the big one
		local price = box(b, "Price")
		shop.row(price, 10)
		at(price, { 0, 118, wide, 32 }, { 0, 58, narrow, 22 })
		local _, amount = shop.money(price, false, 1, 21, 14)
		local gem, gems = shop.money(price, true, 2, 19, 13)
		local own = text(b, "Yours", DISPLAY, GREEN, "YOURS")
		at(own, { 0, 118, wide, 32, 19 }, { 0, 58, narrow, 22, 13 })
		shop.tiles[item.id] = { button = b, stroke = stroke, price = price, amount = amount, gem = gem, gems = gems, own = own, view = view }
	end

	-- ===== the one you picked =====
	local stage = box(panel, "Stage", Look.RAISED, 12, Look.EDGE)
	at(stage, { 24, 256, 520, 440 }, { 12, 134, 246, 200 })
	local shine = Instance.new("UIGradient")
	shine.Rotation, shine.Color, shine.Parent = 90, ColorSequence.new(Look.MUTED, PALE), stage
	shop.stage = stage
	local side = box(panel, "About")
	at(side, { 572, 256, 584, 440 }, { 270, 134, 418, 200 })
	shop.side = side
	local name = text(side, "Name", DISPLAY, EDGE, "", true)
	at(name, { 0, 0, 584, 48, 42 }, { 0, 0, 418, 28, 24 })
	shop.name = name
	local line = text(side, "Line", BODY, PALE, "", true)
	line.TextYAlignment = Enum.TextYAlignment.Top
	at(line, { 0, 52, 584, 36, 25 }, { 0, 28, 418, 20, 15 })
	shop.line = line
	local facts = {}
	for i, sign in { "crosshairs", "clock" } do
		local f = box(side, "Fact" .. i, RAISED, 8)
		at(f, { (i - 1) * 296, 98, 288, 46 }, { (i - 1) * 212, 52, 206, 24 })
		local pic = shop.icon(f, sign, GOLD)
		at(pic, { 10, 9, 28, 28, 26 }, { 6, 4, 16, 16, 15 })
		local w = text(f, "Words", BODY, PALE, "", true)
		w.TextWrapped = false
		at(w, { 46, 0, 238, 46, 20 }, { 27, 0, 178, 24, 13 })
		facts[i] = { plate = f, words = w, sign = pic }
	end
	-- The two short facts on it.
	function shop.facts(first: string, second: string)
		facts[1].words.Text, facts[2].words.Text = first, second
	end
	function shop.noFacts() -- this station has rows of its own
		facts[1].plate.Visible, facts[2].plate.Visible = false, false
	end
	-- The two are what it is good at and what it is bad at.
	function shop.judge()
		for i, look in { { "check", GREEN }, { "x", GOLD } } :: { any } do
			HudIcons.show(facts[i].sign, look[1])
			facts[i].sign.ImageColor3 = look[2]
		end
	end

	-- Not yours yet: how far you are, and the button. set(price); nil hides it.
	function shop.sell(buy: () -> ()): (cost: { points: number, xenite: number }?) -> ()
		local sell = box(side, "Buy")
		at(sell, { 0, 160, 584, 280 }, { 0, 84, 418, 116 })
		local note = text(sell, "Note", BODY, PALE, "")
		at(note, { 0, 24, 584, 40, 25 }, { 0, 0, 418, 22, 15 })
		local track = box(sell, "Saved", DEEP, 99, OFF)
		at(track, { 0, 74, 584, 26 }, { 0, 25, 418, 14 })
		local fill = box(track, "Fill", GOLD, 99)
		local b: TextButton
		b = shop.press(sell, "BuyButton", GOLD, function()
			if b:GetAttribute("Ready") then
				buy()
			else
				shop.shake(track)
			end
		end)
		at(b, { 0, 130, 584, 112 }, { 0, 50, 418, 58 })
		shop.row(b, 22)
		local word = text(b, "Word", DISPLAY, INK, "BUY")
		word.LayoutOrder, word.AutomaticSize, word.TextWrapped = 1, Enum.AutomaticSize.X, false
		at(word, { 0, 0, 0, 60, 46 }, { 0, 0, 0, 34, 26 })
		local _, setCost = shop.money(b, false, 2, 40, 24)
		local gem, setGem = shop.money(b, true, 3, 38, 22)
		return function(cost)
			sell.Visible = cost ~= nil
			if not cost then
				return
			end
			local a, c = ShopRules.short(shop.num("Points"), shop.num("Xenite"), cost)
			local rich = a + c == 0
			note.Text = shop.told or if rich then "You have enough!" elseif a > 0 and c > 0 then `{ShopRules.number(a)} more points and {c} more Xenite to go` elseif a > 0 then `{ShopRules.number(a)} more points to go` else `{c} more Xenite to go. Elite enemies drop it`
			note.TextColor3 = if rich and not shop.told then GREEN else PALE
			fill.Size = UDim2.fromScale(math.clamp(shop.num("Points") / cost.points, 0.045, 1), 1)
			fill.BackgroundColor3 = if rich then GREEN else GOLD
			shop.ready(b, rich)
			word.TextColor3 = if rich then INK else MUTED
			setCost(cost.points, if rich then INK else MUTED)
			gem.Visible = cost.xenite > 0
			setGem(cost.xenite, if rich then INK else MUTED)
		end
	end
	-- Bars at the foot of the stage. set(what it is now, what it can become with every upgrade), each 0 to 1; set(nil): none for this one.
	function shop.bars(words: { string }): (now: { number }?, most: { number }?) -> ()
		local bars = {}
		for i, word in words do
			local y, z = 272 + (i - 1) * 32, 124 + (i - 1) * 14.6
			local label = text(stage, "Bar" .. i, BODY, PALE, word, true)
			at(label, { 22, y, 150, 26, 20 }, { 8, z, 76, 13, 12 })
			local track = box(stage, "Track" .. i, DEEP, 99)
			at(track, { 168, y + 6, 330, 14 }, { 84, z + 3, 154, 7 })
			bars[i] = { more = box(track, "More", GREEN, 99), now = box(track, "Now", EDGE, 99), label = label, track = track }
			bars[i].more.BackgroundTransparency = 0.55
		end
		return function(now, most)
			for i, bar in bars do
				bar.label.Visible, bar.track.Visible = now ~= nil, now ~= nil
				if not now or not most then
					continue
				end
				bar.now.Size, bar.more.Size = UDim2.fromScale(now[i], 1), UDim2.fromScale(math.max(now[i], most[i]), 1)
			end
		end
	end

	local function refresh()
		setPoints(shop.num("Points"), GOLD)
		setXenite(shop.num("Xenite"), EDGE)
		for _, item in o.items do
			local tile, on = shop.tiles[item.id], item == shop.chosen
			tile.stroke.Thickness, tile.stroke.Transparency = if on then 4 else 1, if on then 0 else 0.6
			tile.button.BackgroundColor3 = if on then Look.KEY else RAISED
		end
		name.Text, line.Text = shop.chosen.title, shop.chosen.line
		shop.refresh()
	end

	-- ===== the moving picture =====
	local big: ViewportFrame?, step: ((number) -> ())? = nil, nil
	local since = 0
	local function show()
		if big then
			big:Destroy()
		end
		local view = Instance.new("ViewportFrame")
		view.Name, view.Size, view.BackgroundTransparency, view.Parent = "Picture", UDim2.fromScale(1, o.picture or 1), 1, stage
		big, since = view, os.clock()
		step = Showcase.new(view, shop.chosen.id);
		(step :: (number) -> ())(0)
	end
	function pick(item)
		if item ~= shop.chosen then
			shop.chosen, shop.told = item, nil
			show()
			refresh()
		end
	end
	RunService.PreRender:Connect(function()
		if panel.Visible and step then
			step(os.clock() - since)
		end
	end)

	local small: boolean? = nil
	local function fit()
		local screen = gui.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return
		end
		local little = screen.Y < 560 or screen.X < 860
		local size = if little then SMALL else BIG
		scale.Scale = math.min((screen.X - 12) / size.X, (screen.Y - 12) / size.Y, 1.4)
		if little ~= small then
			small = little
			panel.Size = UDim2.fromOffset(size.X, size.Y)
			for _, s in spots do
				local r = if little then s.small else s.big
				s.o.Position, s.o.Size = UDim2.fromOffset(r[1], r[2]), UDim2.fromOffset(r[3], r[4])
				if r[5] and s.o:IsA("TextLabel") then
					s.o.TextSize = math.round(r[5] * (if s.o.FontFace == ShopFrame.DISPLAY then 0.84 else 1.08)) -- the big face is a wide one
				end
			end
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	-- ===== open, close, changes =====
	local pictures = false
	dialog = H.dialog(panel, {
		scrim = scrim, first = shop.tiles[o.items[1].id].button, freeze = true,
		onOpen = function() -- the first-person camera locks the mouse
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UiSound.play("Open")
			fit()
			refresh()
			show()
			if not pictures then
				pictures = true
				for _, item in o.items do
					Showcase.new(shop.tiles[item.id].view, item.id, true)(1.2)
					task.wait()
				end
			end
		end,
		onClose = function()
			UiSound.play("Close")
			if big then
				big:Destroy()
			end
			big, step, shop.told = nil, nil, nil
		end,
	})
	function shop.toggle()
		if dialog.isOpen() or not o.aboard() then
			dialog.close()
			return
		end
		shop.chosen = if o.first then ShopRules.item(o.first()) else shop.chosen
		dialog.open()
	end
	-- It is yours now: its tile jumps for joy.
	function shop.joy(id: string)
		if dialog.isOpen() then
			shop.told, shop.bought = nil, os.clock()
			UiSound.play("Buy")
			local pop = Instance.new("UIScale")
			pop.Scale, pop.Parent = 1.18, shop.tiles[id].button
			TweenService:Create(pop, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
			task.delay(0.7, pop.Destroy, pop)
		end
	end
	local function changed()
		if dialog.isOpen() then
			refresh()
		end
	end
	for _, attribute in { "Points", "Xenite", table.unpack(o.watch) } do
		player:GetAttributeChangedSignal(attribute):Connect(changed)
	end
	for _, attribute in { "Aboard", "Dropping" } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if not o.aboard() then
				dialog.close()
			end
		end)
	end
	(remotes:WaitForChild("UINotice") :: RemoteEvent).OnClientEvent:Connect(function(message) -- the radio line is behind the scrim
		if dialog.isOpen() then
			shop.told = tostring(message)
			UiSound.play("Deny")
			refresh()
			task.delay(2.5, function()
				shop.told = nil
				changed()
			end)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local station = prompt.Parent
		if station and station:HasTag("ShipStation") and table.find(o.stations, station.Name) then
			shop.toggle()
		end
	end)
	return shop
end

return ShopFrame
