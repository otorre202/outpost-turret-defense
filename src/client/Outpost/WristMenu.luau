--!strict
-- Your menu, thrown up by the watch on your right wrist (Wrist): go on, go home, the ship's shops, the settings, and your suits
-- (ArmorRules): what you own you may look like, the next one is bought here, aboard. The server decides (UpgradeService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArmorRules = require(Shared:WaitForChild("Rules"):WaitForChild("ArmorRules"))
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Net = require(Shared:WaitForChild("Net"))
local PadRules = require(Shared.Rules:WaitForChild("PadRules"))
local RunRules = require(Shared.Rules:WaitForChild("RunRules"))
local SuitKit = require(Shared:WaitForChild("SuitKit"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Holo = require(script.Parent:WaitForChild("Holo"))
local MenuHold = require(script.Parent:WaitForChild("MenuHold"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))
local Wrist = require(script.Parent:WaitForChild("Wrist"))

local WristMenu = {}
WristMenu.suit = nil :: ((tier: number) -> ())? -- opens it at one of the suits (HonorHall)
local player = Players.LocalPlayer
local PALE, MUTED, GOLD, GREEN, DEEP, CELL, INK = Color3.fromRGB(239, 245, 249), Color3.fromRGB(165, 192, 206), Color3.fromRGB(255, 190, 72), Color3.fromRGB(120, 230, 165), Color3.fromRGB(6, 18, 30), Color3.fromRGB(27, 56, 78), Color3.fromRGB(18, 24, 32)
local WIDE, TALL, LEFT, RIGHT = 780, 476, 20, 226
local LOOK = CFrame.Angles(0, math.rad(205), 0) -- a little from the side

export type Places = { upgrades: () -> (), class: () -> (), settings: () -> (), home: () -> (), mayGoHome: () -> boolean }

local function text(on: Instance, font: Font, size: number, color: Color3, x: number, y: number, w: number, words: string, side: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.Text, t.TextXAlignment = font, size, color, 1, words, side or Enum.TextXAlignment.Left
	t.Position, t.Size, t.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, size * 1.3), on
	return t
end
local function cell(on: Instance, name: string, x: number, y: number, w: number, h: number): (TextButton, UIStroke)
	local b, corner, line = Instance.new("TextButton"), Instance.new("UICorner"), Instance.new("UIStroke")
	b.Name, b.Text, b.BackgroundColor3, b.BackgroundTransparency, b.BorderSizePixel = name, "", CELL, 0.4, 0
	b.Position, b.Size, b.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), on
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), b
	line.Thickness, line.Color, line.Transparency, line.ApplyStrokeMode, line.Parent = 1.5, Holo.CYAN, 0.6, Enum.ApplyStrokeMode.Border, b
	return b, line
end

-- One suit, standing there.
local function stand(view: ViewportFrame, tier: number)
	local from = StarterPlayer:FindFirstChild("StarterCharacter")
	if not from then
		return
	end
	local body = from:Clone() :: Model
	for _, d in body:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Constraint") and not d:IsA("WeldConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	body:PivotTo(LOOK)
	SuitKit.wear(body, tier)
	local camera = Instance.new("Camera")
	camera.FieldOfView, camera.CFrame = 24, CFrame.lookAt(Vector3.new(0, 1.5, 13.5), Vector3.new(0, 0.75, 0))
	camera.Parent, view.CurrentCamera, body.Parent = view, camera, view
end

function WristMenu.build(sheet: StyleSheet, aboard: () -> boolean, places: Places): () -> ()
	local scrimGui = H.screen("WristScrim", 37, Enum.ScreenInsets.None, sheet)
	local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", { Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false })
	scrim.BackgroundTransparency = 0.78 -- your arm and the world stay in sight
	local gui = H.screen("WristMenu", 38, Enum.ScreenInsets.DeviceSafeInsets, sheet)
	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint, panel.BackgroundTransparency, panel.Visible, panel.Parent = "Panel", Vector2.one / 2, 1, false, gui
	local inner, scale = Instance.new("Frame"), Instance.new("UIScale")
	inner.Name, inner.Size, inner.BackgroundColor3, inner.BackgroundTransparency, inner.BorderSizePixel, inner.Parent = "Inner", UDim2.fromOffset(WIDE, TALL), DEEP, 0.2, 0, panel
	scale.Parent = inner
	Holo.plate(inner)

	local dialog: any
	local title = text(inner, Fonts.display(), 26, Holo.CYAN, LEFT + 4, 14, 330, "")
	local line = text(inner, Fonts.body(), 16, MUTED, LEFT + 4, 44, 420, "")
	local purse = text(inner, Fonts.display(), 17, GOLD, 420, 26, 270, "", Enum.TextXAlignment.Right)
	local x = H.button(inner, "Close", { icon = "x", tag = "QuietButton", height = 44, gamepad = Enum.KeyCode.ButtonB, onPress = function()
		dialog.close()
	end })
	x.AnchorPoint, x.Position = Vector2.new(1, 0), UDim2.fromOffset(WIDE - 14, 12)

	-- ===== where to go
	type Tile = { button: TextButton, when: () -> boolean }
	local tiles: { Tile } = {}
	local function tile(name: string, icon: string, words: string, color: Color3?, when: () -> boolean, act: () -> ()): (TextButton, TextLabel)
		local b, edge = cell(inner, name, LEFT, 0, 190, 58)
		if color then
			b.BackgroundColor3, b.BackgroundTransparency, edge.Color = color, 0.05, color
		end
		local sign = H.icon(icon, 26, b)
		sign.ImageColor3, sign.AnchorPoint, sign.Position = if color then INK else Holo.CYAN, Vector2.new(0, 0.5), UDim2.new(0, 14, 0.5, 0)
		local word = text(b, Fonts.display(), 18, if color then INK else PALE, 52, 17, 132, words)
		b.Activated:Connect(act)
		table.insert(tiles, { button = b, when = when })
		return b, word
	end
	local function always(): boolean
		return true
	end
	local resume, resumeWord = tile("Resume", "play-large", "RESUME", GOLD, always, function()
		dialog.close()
	end)
	H.shortcut(resume, { key = Enum.KeyCode.P, gamepad = PadRules.MENU }, function()
		dialog.close()
	end)
	local function to(act: () -> ()): () -> ()
		return function()
			dialog.close()
			act()
		end
	end
	tile("Upgrades", "crosshairs", "ARMORY", nil, aboard, to(places.upgrades))
	tile("Class", "person", "CLASS", nil, aboard, to(places.class))
	tile("Home", "chevron-large-right", "GO HOME", nil, places.mayGoHome, to(places.home))
	tile("Settings", "gear", "SETTINGS", nil, always, places.settings)

	-- ===== the suits
	local picked = 1
	local cards = {}
	local refresh: () -> ()
	for i, suit in ArmorRules.LIST do
		local w, h = 172, 146
		local b, edge = cell(inner, suit.id, RIGHT + (i - 1) % 3 * (w + 9), 74 + (i - 1) // 3 * (h + 8), w, h)
		local view = Instance.new("ViewportFrame")
		view.Size, view.Position, view.BackgroundTransparency, view.LightDirection, view.Ambient, view.LightColor, view.Parent = UDim2.fromOffset(110, h - 4), UDim2.fromOffset(-4, 2), 1, Vector3.new(-0.5, -0.8, -1), Color3.fromRGB(150, 156, 166), Color3.fromRGB(255, 246, 232), b
		text(b, Fonts.display(), 12, PALE, 84, 10, 82, suit.word, Enum.TextXAlignment.Right)
		text(b, Fonts.display(), 26, suit.light, 104, 28, 62, tostring(suit.armor), Enum.TextXAlignment.Right)
		text(b, Fonts.body(), 13, MUTED, 104, 58, 62, "armor", Enum.TextXAlignment.Right)
		local note = text(b, Fonts.display(), 13, GOLD, 84, h - 26, 82, "", Enum.TextXAlignment.Right)
		b.Activated:Connect(function()
			picked = i
			refresh()
		end)
		cards[i] = { edge = edge, view = view, note = note, button = b }
	end
	local detail = text(inner, Fonts.body(), 17, PALE, RIGHT + 4, 386, 330, "")
	local why = text(inner, Fonts.body(), 15, MUTED, RIGHT + 4, 412, 330, "")
	why.TextWrapped, why.Size, why.TextYAlignment = true, UDim2.fromOffset(330, 44), Enum.TextYAlignment.Top
	local act = cell(inner, "Act", WIDE - 206, 384, 184, 66)
	local actWord = text(act, Fonts.display(), 19, INK, 0, 21, 184, "", Enum.TextXAlignment.Center)

	-- What the button does for the suit picked: words, color, and the doing of it (nil: nothing).
	local function choice(): (string, string, (() -> ())?)
		local best, suit = ArmorRules.tier(player:GetAttribute("SuitTier")), ArmorRules.LIST[picked]
		if picked == ArmorRules.shown(player) then
			return "WEARING", if picked < best then `Your armor still counts {ArmorRules.LIST[best].armor}: only the looks change.` else "", nil
		elseif picked <= best then
			return "WEAR", if picked < best then `Your armor still counts {ArmorRules.LIST[best].armor}: only the looks change.` else "", function()
				Net.fire("ShowSuit", picked)
			end
		end
		local cost = `{suit.points} points` .. (if suit.xenite > 0 then ` and {suit.xenite} Xenite` else "")
		if picked > best + 1 then
			return "LOCKED", `{ArmorRules.LIST[best + 1].word} comes first. Then level {suit.level}, {cost}.`, nil
		end
		local ok, no = ArmorRules.buy(best, player:GetAttribute("Level") or 1, player:GetAttribute("Points") or 0, player:GetAttribute("Xenite") or 0)
		if not ok then
			return if ((player:GetAttribute("Level") or 1) :: number) < suit.level then `LEVEL {suit.level}` else "NOT YET", `{no} It costs {cost}.`, nil
		elseif not aboard() then
			return "ON THE SHIP", `Yours for {cost}, back on the ship.`, nil
		end
		return "BUY", `It costs {cost}.`, function()
			Net.fire("BuySuit")
		end
	end
	act.Activated:Connect(function()
		local _, _, go = choice()
		if go then
			go()
		end
	end)

	function refresh()
		local up, alone = aboard(), RunRules.mayPause(#Players:GetPlayers())
		local best, shown = ArmorRules.tier(player:GetAttribute("SuitTier")), ArmorRules.shown(player)
		title.Text = `LEVEL {player:GetAttribute("Level") or 1}  {ArmorRules.LIST[best].word}`
		line.Text = if up then "The planet waits for you." elseif alone then "Paused. The mission waits for you." else "The fight goes on! Enemies can still hit you."
		line.TextColor3 = if up or alone then MUTED else GOLD
		purse.Text = `{player:GetAttribute("Points") or 0} POINTS   {player:GetAttribute("Xenite") or 0} XENITE`
		resumeWord.Text = if up then "DONE" else "RESUME"
		local y = 74
		for _, t in tiles do
			t.button.Visible = t.when()
			t.button.Position = UDim2.fromOffset(LEFT, y)
			y += if t.button.Visible then 64 else 0
		end
		for i, c in cards do
			local owned = i <= best
			c.edge.Color, c.edge.Transparency, c.edge.Thickness = if i == picked then PALE else Holo.CYAN, if i == picked then 0 else 0.6, if i == picked then 2.5 else 1.5
			c.view.ImageTransparency = if owned then 0 elseif i == best + 1 then 0.15 else 0.5
			c.note.Text = if i == shown then "ON" elseif owned then "YOURS" elseif i == best + 1 and ((player:GetAttribute("Level") or 1) :: number) >= ArmorRules.LIST[i].level then "NEXT" else `LEVEL {ArmorRules.LIST[i].level}`
			c.note.TextColor3 = if i == shown then GREEN elseif owned then PALE elseif i == best + 1 then GOLD else MUTED
		end
		local word, reason, go = choice()
		detail.Text, why.Text, actWord.Text = ArmorRules.LIST[picked].line, reason, word
		act:SetAttribute("Ready", go ~= nil) -- the sound a press makes (UiSound)
		act.BackgroundColor3, act.BackgroundTransparency, actWord.TextColor3 = if go then (if word == "BUY" then GOLD else GREEN) else CELL, if go then 0.05 else 0.4, if go then INK else MUTED
	end

	-- ===== up out of the wrist
	local fitted, openedAt = 1, 0
	local function fit()
		local room = if gui.AbsoluteSize.X > 0 then gui.AbsoluteSize else workspace.CurrentCamera.ViewportSize -- before it was ever shown it has none
		if room.X > 0 and room.Y > 0 then
			fitted = math.min((room.X - 16) / WIDE, (room.Y - 16) / TALL, math.max(1, room.Y / 850))
			scale.Scale = fitted
			panel.Size = UDim2.fromOffset(WIDE * fitted, TALL * fitted)
			local spare = room.X - WIDE * fitted
			panel.Position = if Wrist.body() then UDim2.new(0.5, math.max(0, spare / 2 - 16), 0.5, 0) -- you stand beside it
				else UDim2.new(0.5, 0, 0.5, -math.min(room.Y * 0.06, (room.Y - TALL * fitted) / 2 - 4)) -- room below for the arm
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.delay(if os.clock() - openedAt < 0.4 then 0.4 else 0, function() -- not into the way it opens
			if dialog.isOpen() then
				fit()
			end
		end)
	end)
	local built = false
	dialog = H.dialog(panel, {
		scrim = scrim, first = resume, freeze = true,
		onOpen = function()
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default -- the first-person camera locks the mouse
			UiSound.play("Open")
			openedAt = os.clock()
			MenuHold.set("Wrist", true)
			local best = ArmorRules.tier(player:GetAttribute("SuitTier"))
			picked = math.min(best + 1, #ArmorRules.LIST) -- what there is to look forward to
			refresh()
			Wrist.show(panel)
			fit()
			local home, spot = panel.Position, Wrist.spot()
			if spot then
				local at = spot - gui.AbsolutePosition
				panel.Position = UDim2.fromOffset(at.X, at.Y)
			end
			scale.Scale = fitted * 0.04
			local ease = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.12) -- the arm is on its way up
			TweenService:Create(panel, ease, { Position = home }):Play()
			TweenService:Create(scale, ease, { Scale = fitted }):Play()
			if not built then
				built = true
				for i, c in cards do
					stand(c.view, i)
					task.wait()
				end
			end
		end,
		onClose = function()
			UiSound.play("Close")
			Wrist.show(nil)
			MenuHold.set("Wrist", false)
		end,
	})
	for _, name in { "Level", "Points", "Xenite", "SuitTier", "SuitShown" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dialog.isOpen() then
				refresh()
			end
		end)
	end
	for _, name in { "Aboard", "Dropping" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dialog.isOpen() then
				dialog.close()
			end
		end)
	end
	for _, signal in { Players.PlayerAdded, Players.PlayerRemoving } do
		signal:Connect(function()
			task.defer(function()
				if dialog.isOpen() then
					refresh()
				end
			end)
		end)
	end
	WristMenu.suit = function(tier)
		if not dialog.isOpen() then
			dialog.open()
		end
		picked = tier
		refresh()
	end
	return function()
		dialog.toggle()
	end
end

return WristMenu
