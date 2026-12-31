--!strict
-- Phones: puts the thumb buttons (GunClient's, and Roblox's jump) where they belong, and lets a player move them, make each one bigger
-- or smaller, and see through them (owner, 2026-12-24). The turret icons go along as one block (TurretSlots).
-- The local attribute EditingTouch opens the editor (PauseMenu). What they chose comes back from the save as the attributes TouchFire,
-- TouchAim and so on (TouchRules.NAMES): shares of the screen and times the usual size; and TouchFade.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

if not UserInputService.TouchEnabled then
	return
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local Net = require(Shared:WaitForChild("Net"))
local TouchRules = require(Shared:WaitForChild("Rules"):WaitForChild("TouchRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Chunky = require(script.Parent:WaitForChild("Chunky"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("GunnerHUD") :: ScreenGui
local plate = hud:WaitForChild("Float"):WaitForChild("Weapon") :: GuiObject
local real = { Fire = hud:WaitForChild("FireButton"), Reload = hud:WaitForChild("ReloadButton"), Low = hud:WaitForChild("LowButton"), Aim = hud:WaitForChild("AimButton"), Swap = hud:WaitForChild("SwapButton"), Plasma = hud:WaitForChild("PlasmaButton"), Emp = hud:WaitForChild("EmpButton"), Knife = hud:WaitForChild("KnifeButton") } :: { [string]: GuiObject }
local jump = playerGui:WaitForChild("TouchGui"):WaitForChild("TouchControlFrame"):WaitForChild("JumpButton") :: ImageButton
local callsGui = playerGui:WaitForChild("TurretHUD") :: ScreenGui
local calls = callsGui:WaitForChild("Float"):WaitForChild("Calls") :: GuiObject

-- Roblox places its jump button again whenever the screen changes. Any place or size that isn't ours is its new usual one.
-- It also makes the button anew now and then (another device, another way to steer): then we go on with that one (follow).
local usualAt, usualSize = jump.Position, jump.Size
local ourAt, ourSize = nil :: UDim2?, nil :: UDim2?

type Place = { center: Vector2, size: Vector2, times: number } -- size: the usual one. All in the HUD's own pixels
local function usual(): { [string]: Place }
	local frame = jump.Parent :: GuiObject
	local size, p = usualSize.Y.Offset, usualAt
	local corner = frame.AbsolutePosition + Vector2.new(p.X.Scale, p.Y.Scale) * frame.AbsoluteSize + Vector2.new(p.X.Offset, p.Y.Offset)
	local all: { [string]: Place } = {}
	for name, spot in TouchRules.usual(corner + Vector2.one * size / 2 - hud.AbsolutePosition, size) do
		all[name] = { center = spot.center, size = Vector2.one * spot.size, times = 1 }
	end
	local at, block = calls:GetAttribute("HomeAt"), calls:GetAttribute("HomeSize")
	if typeof(at) == "Vector2" and typeof(block) == "Vector2" then
		all.Calls = { center = at + callsGui.AbsolutePosition - hud.AbsolutePosition, size = block, times = 1 }
	end
	return all
end

local LATER = { Plasma = true, Emp = true, Knife = true }
local function chosen(): { [string]: Place }
	local all = usual()
	for name, place in all do
		local own = player:GetAttribute("Touch" .. name)
		if typeof(own) == "Vector3" then
			place.times = own.Z
			place.center = TouchRules.inside(Vector2.new(own.X, own.Y) * hud.AbsoluteSize, place.size * own.Z, hud.AbsoluteSize)
		end
	end
	-- the newest ones step aside for a layout made before they were there, for the crosshair and for the panels at the top
	local buttons, middle = {}, hud.AbsoluteSize / 2
	for name, place in all do
		if name ~= "Calls" and (not LATER[name] or player:GetAttribute("Touch" .. name)) then
			table.insert(buttons, { center = place.center, size = place.size.X * place.times })
		end
	end
	local panels = { Rect.new(middle - Vector2.one * 44, middle + Vector2.one * 44) }
	local outpost = playerGui:FindFirstChild("OutpostHUD")
	local function panel(name: string): Rect
		local it = outpost and outpost:FindFirstChild(name, true)
		it = if it and name == "Objective" then it:FindFirstChildWhichIsA("GuiObject") else it
		if not (it and it:IsA("GuiObject")) then
			return Rect.new(0, 0, 0, 0)
		end
		local at = it.AbsolutePosition - hud.AbsolutePosition
		return Rect.new(at, at + it.AbsoluteSize)
	end
	-- GO HOME sits under the order when there is one, and the number on it grows: it keeps both places
	local order, home, under = panel("Objective"), panel("Action"), panel("Mission").Max.Y
	table.insert(panels, panel("Haul"))
	table.insert(panels, panel("Mission"))
	table.insert(panels, Rect.new(home.Min.X, under, home.Max.X + 16, under + home.Height + order.Height + 8))
	table.insert(panels, Rect.new(order.Min.X, under, order.Max.X, under + order.Height + 2))
	for _, name in { "Plasma", "Emp", "Knife" } do
		if not player:GetAttribute("Touch" .. name) then
			local place = all[name]
			place.center = TouchRules.free(place.center, place.size.X, buttons, panels, hud.AbsoluteSize)
			table.insert(buttons, { center = place.center, size = place.size.X })
		end
	end
	return all
end

local function fade(): number
	local f = player:GetAttribute("TouchFade")
	return if typeof(f) == "number" then f else 0
end

-- Dresses one of GunClient's round buttons.
local function dress(button: GuiObject, times: number, clear: number)
	local glyph, rim = button:FindFirstChild("Icon") :: ImageLabel, button:FindFirstChildOfClass("UIStroke") :: UIStroke
	glyph.Size, glyph.ImageTransparency = UDim2.fromOffset(34 * times, 34 * times), clear
	local word = button:FindFirstChild("Word")
	if word and word:IsA("TextLabel") then -- the picture makes room for it
		glyph.Position, word.TextTransparency = UDim2.fromScale(0.5, 0.4), clear
	end
	button.BackgroundTransparency, rim.Transparency = 0.35 + 0.65 * clear, 0.15 + 0.85 * clear
end

local function layout()
	if not jump.Parent then
		return -- between the old one and the new one
	end
	-- both, whichever changed: Roblox sets the size and the place together, and hearing of the first we would write over the second
	usualAt = if jump.Position ~= ourAt then jump.Position else usualAt
	usualSize = if jump.Size ~= ourSize then jump.Size else usualSize
	local home, all, clear = usual(), chosen(), fade()
	for name, button in real do
		local place = all[name]
		local size = place.size * place.times
		button.AnchorPoint, button.Size, button.Position = Vector2.one / 2, UDim2.fromOffset(size.X, size.Y), UDim2.fromOffset(place.center.X, place.center.Y)
		dress(button, place.times, clear)
	end
	-- the ammo count stays left of Fire's usual place, and out of the way of whatever stands there now
	local size = plate.AbsoluteSize
	local right = home.Fire.center.X - home.Fire.size.X / 2 - 12
	local bottom = math.min(home.Fire.center.Y + home.Fire.size.Y / 2, hud.AbsoluteSize.Y - 44)
	for _ = 1, 6 do
		for name, place in all do
			local half = place.size * place.times / 2
			if name ~= "Calls" and place.center.X - half.X < right and place.center.X + half.X > right - size.X and place.center.Y - half.Y < bottom and place.center.Y + half.Y > bottom - size.Y then
				right = place.center.X - half.X - 12
			end
		end
	end
	plate.AnchorPoint, plate.Position = Vector2.one, UDim2.fromOffset(math.max(size.X + 8, right), bottom)

	local by, times = all.Jump.center - home.Jump.center, all.Jump.times
	local grown = (times - 1) * usualSize.Y.Offset / 2 -- it is placed by its corner
	ourSize = UDim2.fromOffset(math.round(usualSize.X.Offset * times), math.round(usualSize.Y.Offset * times))
	ourAt = usualAt + UDim2.fromOffset(math.round(by.X - grown), math.round(by.Y - grown))
	jump.ImageTransparency = clear
	jump.Size, jump.Position = ourSize :: UDim2, ourAt :: UDim2

	local block = all.Calls
	local moved = block and player:GetAttribute("TouchCalls") ~= nil
	local at = if moved then block.center + hud.AbsolutePosition - callsGui.AbsolutePosition else Vector2.zero
	calls:SetAttribute("Moved", if moved then Vector3.new(at.X, at.Y, block.times) else nil)
end
local function follow(button: ImageButton)
	jump, usualAt, usualSize, ourAt, ourSize = button, button.Position, button.Size, nil, nil
	for name, ours in { Position = function() return ourAt end, Size = function() return ourSize end } :: { [string]: () -> UDim2? } do
		button:GetPropertyChangedSignal(name :: any):Connect(function()
			if button == jump and (button :: any)[name] ~= ours() then
				layout()
			end
		end)
	end
end
follow(jump)
playerGui.DescendantAdded:Connect(function(thing)
	if thing.Name == "JumpButton" and thing:IsA("ImageButton") then
		task.defer(function() -- once Roblox has placed it
			if thing.Parent then
				follow(thing)
				layout()
			end
		end)
	end
end)
hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
plate:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
calls:GetAttributeChangedSignal("HomeAt"):Connect(layout)
calls:GetAttributeChangedSignal("HomeSize"):Connect(layout)
for _, name in { "Fade", table.unpack(TouchRules.NAMES) } do
	player:GetAttributeChangedSignal("Touch" .. name):Connect(layout)
end
layout()

-- ===== the editor =====
local LABELS = { Fire = "FIRE", Reload = "RELOAD", Low = "DASH / CROUCH", Aim = "AIM", Swap = "NEXT GUN", Jump = "JUMP", Calls = "TURRETS", Plasma = "GRENADE", Emp = "EMP", Knife = "KNIFE" }
local AMBER = Color3.fromRGB(255, 175, 80)
local WIDE, TALL = 290, 172
local editor: ScreenGui? = nil

-- A finger (or the mouse) on `grab`: down once, then moved with how far it has come.
local function drag(gui: Instance, grab: GuiObject, down: () -> (), moved: (by: Vector2) -> ())
	grab.InputBegan:Connect(function(input)
		local mouse = input.UserInputType == Enum.UserInputType.MouseButton1
		if not mouse and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		down()
		local from = input.Position
		local moving = UserInputService.InputChanged:Connect(function(change)
			if change == input or (mouse and change.UserInputType == Enum.UserInputType.MouseMovement) then
				local by = change.Position - from
				moved(Vector2.new(by.X, by.Y))
			end
		end)
		local ended: RBXScriptConnection
		ended = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				moving:Disconnect()
				ended:Disconnect()
			end
		end)
		gui.Destroying:Once(function()
			moving:Disconnect()
		end)
	end)
end

local function edit()
	local gui = H.screen("TouchEditor", 60, Enum.ScreenInsets.None)
	editor = gui
	local all, home, clear = chosen(), usual(), fade()
	local picked: string? = nil -- nil: all of them
	local handles: { [string]: { frame: GuiObject, rim: UIStroke, draw: (times: number) -> () } } = {}
	local show: () -> ()

	local shade = Instance.new("TextButton")
	shade.Name, shade.Size, shade.Text, shade.AutoButtonColor, shade.Selectable = "Shade", UDim2.fromScale(1, 1), "", false, false
	shade.BackgroundColor3, shade.BackgroundTransparency, shade.BorderSizePixel, shade.Parent = Color3.fromRGB(4, 10, 18), 0.06, 0, gui
	shade.Activated:Connect(function()
		picked = nil
		show()
	end)

	for name, place in all do
		local frame: GuiObject
		local draw: (times: number) -> ()
		if name == "Calls" then
			local block = Instance.new("Frame")
			block.BackgroundColor3 = Color3.fromRGB(8, 17, 29)
			Chunky.round(block, 10)
			local picture = calls:Clone()
			picture.AnchorPoint, picture.Position, picture.Visible, picture.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), true, block
			local scale = picture:FindFirstChildOfClass("UIScale") :: UIScale
			local base = (calls:GetAttribute("HomeScale") or 1) :: number
			frame, draw = block, function(times)
				scale.Scale = base * times
			end
		else
			local round = (real[name] or real.Low):Clone() -- jump is Roblox's own picture: ours stands in for it
			if not real[name] then
				HudIcons.show(round:FindFirstChild("Icon") :: ImageLabel, "arrow-large-up");
				(round:FindFirstChild("Word") :: TextLabel):Destroy()
			end
			frame, draw = round, function(times)
				dress(round, times, 0)
				round.BackgroundTransparency = 0.35 + 0.65 * clear
			end
		end
		for _, d in frame:GetDescendants() do
			if d:IsA("GuiObject") then
				d.Active, d.Interactable = false, false
			end
		end
		frame.Name, frame.Visible, frame.ZIndex, frame.AnchorPoint = name, true, 3, Vector2.one / 2
		local rim = frame:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
		rim.Parent = frame
		local text = Chunky.text(frame, "Label", LABELS[name], 12, Chunky.PALE)
		text.TextStrokeTransparency, text.TextXAlignment = 0.4, Enum.TextXAlignment.Center
		text.AnchorPoint, text.Position, text.Size, text.ZIndex = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, -2), UDim2.fromOffset(110, 14), 4
		local grab = Instance.new("TextButton")
		grab.Name, grab.Text, grab.BackgroundTransparency, grab.Size, grab.ZIndex, grab.Selectable, grab.Parent = "Grab", "", 1, UDim2.fromScale(1, 1), 20, false, frame
		frame.Parent = gui
		handles[name] = { frame = frame, rim = rim, draw = draw }
		local was = place.center
		drag(gui, grab, function()
			picked, was = name, place.center
			show()
		end, function(by)
			place.center = was + by
			show()
		end)
	end

	-- ===== the panel: on top in the middle, and you can push it out of the way =====
	local panel = Chunky.plate(gui, "Panel")
	panel.Active, panel.ZIndex, panel.Size = true, 30, UDim2.fromOffset(WIDE, TALL)
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = math.clamp(math.min(hud.AbsoluteSize.X / 667, hud.AbsoluteSize.Y / 375), 1, 1.5), panel
	local stands = Vector2.new(hud.AbsoluteSize.X * 0.293, 6)
	panel.Position = UDim2.fromOffset(stands.X, stands.Y)
	local stood = stands
	drag(gui, panel, function()
		stood = stands
	end, function(by)
		stands = Vector2.new(math.clamp(stood.X + by.X, 0, hud.AbsoluteSize.X - WIDE * scale.Scale), math.clamp(stood.Y + by.Y, 0, hud.AbsoluteSize.Y - TALL * scale.Scale))
		panel.Position = UDim2.fromOffset(stands.X, stands.Y)
	end)
	local function put(thing: GuiObject, px: number, py: number, w: number, h: number, middle: boolean?)
		thing.Position, thing.Size, thing.ZIndex = UDim2.fromOffset(px, py), UDim2.fromOffset(w, h), 31
		if middle and thing:IsA("TextLabel") then
			thing.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	local grip = Instance.new("Frame") -- says that it can be moved
	grip.Name, grip.BorderSizePixel, grip.BackgroundColor3, grip.Parent = "Grip", 0, Chunky.MUTED, panel
	Chunky.round(grip, 2)
	put(grip, WIDE - 50, 12, 36, 4)
	local title = Chunky.text(panel, "Title", "", 17, Chunky.CYAN)
	put(title, 14, 8, 262, 20)
	local hint = Chunky.text(panel, "Hint", "", 13, Chunky.MUTED, true)
	put(hint, 14, 28, 268, 16)
	-- One word with - and + under it. Returns what sets the number between them.
	local function stepper(name: string, words: string, px: number, step: (by: number) -> ()): TextLabel
		put(Chunky.text(panel, name .. "Word", words, 11, Chunky.MUTED), px, 48, 126, 14, true)
		local value = Chunky.text(panel, name, "", 14, Chunky.PALE)
		put(value, px + 40, 64, 46, 40, true)
		for i, sign in { "minus-large", "plus-large" } do
			local b = Chunky.button(panel, name .. (if i == 1 then "Less" else "More"), { size = UDim2.fromOffset(40, 42), icon = sign, textSize = 15, onPress = function()
				step(if i == 1 then -1 else 1)
				show()
			end })
			put(b, px + (if i == 1 then 0 else 86), 64, 40, 42)
		end
		return value
	end
	local size = stepper("Size", "SIZE", 14, function(by)
		local corner = home.Jump.center + home.Jump.size / 2
		for name, place in all do
			if picked == nil or picked == name then
				local times = TouchRules.resize(place.times, by)
				if picked == nil and name ~= "Calls" then -- all at once: they move apart too, away from the corner they stand in
					place.center = corner + (place.center - corner) * times / place.times
				end
				place.times = times
			end
		end
	end)
	local through = stepper("Clear", "SEE-THROUGH", 150, function(by)
		clear = math.clamp(math.round((clear + by * TouchRules.FADE_STEP) * 10) / 10, 0, TouchRules.FADE)
	end)
	put(Chunky.button(panel, "Reset", { size = UDim2.new(), icon = "arrow-rotate-left", text = "RESET", textSize = 14, onPress = function()
		home = usual()
		for name, place in all do
			place.center, place.times = home[name].center, 1
		end
		picked, clear = nil, 0
		show()
	end }), 14, 116, 126, 46)
	put(Chunky.button(panel, "Done", { size = UDim2.new(), color = Chunky.GOLD, ink = Chunky.INK, icon = "check", text = "DONE", textSize = 14, onPress = function()
		local save: { [string]: { number } } = {}
		for name, place in all do
			local share = place.center / hud.AbsoluteSize
			if (place.center - home[name].center).Magnitude > 1 or place.times ~= 1 then
				save[name] = { math.clamp(share.X, 0, 1), math.clamp(share.Y, 0, 1), place.times }
			end
			local own = save[name] -- now; the server says the same once it has saved
			player:SetAttribute("Touch" .. name, if own then Vector3.new(own[1], own[2], own[3]) else nil)
		end
		if clear > 0 then
			save.Fade = { clear }
		end
		player:SetAttribute("TouchFade", clear)
		Net.fire("SaveTouch", save)
		player:SetAttribute("EditingTouch", nil)
	end }), 150, 116, 126, 46)

	function show()
		local crowded = false
		for name, handle in handles do
			local place = all[name]
			local grown = place.size * place.times
			place.center = TouchRules.inside(place.center, grown, hud.AbsoluteSize)
			handle.frame.Position, handle.frame.Size = UDim2.fromOffset(place.center.X, place.center.Y), UDim2.fromOffset(grown.X, grown.Y)
			handle.draw(place.times)
		end
		for name, handle in handles do
			local a, touching = all[name], false
			for other, b in all do
				local apart = (a.center - b.center):Abs() - (a.size * a.times + b.size * b.times) / 2
				touching = touching or (other ~= name and apart.X < -2 and apart.Y < -2)
			end
			crowded = crowded or touching
			local on = picked == name
			handle.rim.Color = if touching then AMBER elseif on then Chunky.PALE else Chunky.CYAN
			handle.rim.Thickness, handle.rim.Transparency = if on then 4 else 2, if on or touching then 0 else 0.25
		end
		title.Text = if picked then LABELS[picked] else "ALL BUTTONS"
		hint.Text = if crowded then "The orange ones are on top of each other." elseif picked then "Drag it, or change its size." else "Drag a button, or tap one to change it."
		hint.TextColor3 = if crowded then AMBER else Chunky.MUTED
		local sum, n = 0, 0
		for name, place in all do
			if picked == nil or picked == name then
				sum, n = sum + place.times, n + 1
			end
		end
		size.Text, through.Text = `{math.round(sum / n * 100)}%`, `{math.round(clear * 100)}%`
	end
	show()
end

player:GetAttributeChangedSignal("EditingTouch"):Connect(function()
	local on = player:GetAttribute("EditingTouch") == true
	if on and not editor then
		edit()
	elseif not on and editor then
		editor:Destroy()
		editor = nil
	end
	GuiService.TouchControlsEnabled = not on -- the stick and Roblox's jump button step aside
end)
player:GetAttributeChangedSignal("Dropping"):Connect(function()
	if player:GetAttribute("Dropping") and editor then
		player:SetAttribute("EditingTouch", nil)
	end
end)
