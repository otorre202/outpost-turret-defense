--!strict
-- Phones: puts the thumb buttons (GunClient's, and Roblox's jump) where they belong, and lets a player drag them somewhere else.
-- The local attribute EditingTouch opens the editor (OutpostUI's "Move buttons"). Their places come back from the save as the
-- attributes TouchFire, TouchAim and so on (TouchRules.NAMES): shares of the screen.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

if not UserInputService.TouchEnabled then
	return
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TouchRules = require(Shared:WaitForChild("Rules"):WaitForChild("TouchRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("GunnerHUD") :: ScreenGui
local plate = hud:WaitForChild("Float"):WaitForChild("Weapon") :: GuiObject
local real = { Fire = hud:WaitForChild("FireButton"), Reload = hud:WaitForChild("ReloadButton"), Low = hud:WaitForChild("LowButton"), Aim = hud:WaitForChild("AimButton"), Swap = hud:WaitForChild("SwapButton") } :: { [string]: GuiObject }
local jump = playerGui:WaitForChild("TouchGui"):WaitForChild("TouchControlFrame"):WaitForChild("JumpButton") :: GuiObject

-- Roblox places its jump button again whenever the screen changes. Any place that isn't ours is its new usual one.
local usualJump, ourJump = jump.Position, nil :: UDim2?

-- Every place here is in the HUD's own pixels.
local function usual(): { [string]: TouchRules.Spot }
	local frame = jump.Parent :: GuiObject
	local size, p = jump.AbsoluteSize, usualJump
	local corner = frame.AbsolutePosition + Vector2.new(p.X.Scale, p.Y.Scale) * frame.AbsoluteSize + Vector2.new(p.X.Offset, p.Y.Offset) - jump.AnchorPoint * size
	return TouchRules.usual(corner + size / 2 - hud.AbsolutePosition, size.Y)
end

local function spots(): { [string]: TouchRules.Spot }
	local all = usual()
	for name, spot in all do
		local moved = player:GetAttribute("Touch" .. name)
		if typeof(moved) == "Vector2" then
			spot.center = TouchRules.inside(moved * hud.AbsoluteSize, spot.size, hud.AbsoluteSize)
		end
	end
	return all
end

local function layout()
	local home, all = usual(), spots()
	for name, button in real do
		local spot = all[name]
		button.AnchorPoint, button.Size, button.Position = Vector2.one / 2, UDim2.fromOffset(spot.size, spot.size), UDim2.fromOffset(spot.center.X, spot.center.Y)
	end
	-- the ammo count stays left of Fire's usual place
	plate.AnchorPoint, plate.Position = Vector2.one, UDim2.fromOffset(home.Fire.center.X - home.Fire.size / 2 - 12, math.min(home.Fire.center.Y + home.Fire.size / 2, hud.AbsoluteSize.Y - 44))
	local by = all.Jump.center - home.Jump.center
	local at = usualJump + UDim2.fromOffset(by.X, by.Y)
	if jump.Position ~= at then
		ourJump = at
		jump.Position = at
	end
end
jump:GetPropertyChangedSignal("Position"):Connect(function()
	if jump.Position ~= ourJump then
		usualJump, ourJump = jump.Position, nil
		layout()
	end
end)
jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
for _, name in TouchRules.NAMES do
	player:GetAttributeChangedSignal("Touch" .. name):Connect(layout)
end
layout()

-- ===== moving them =====
local LABELS = { Fire = "Fire", Reload = "Reload", Low = "Crouch / slide", Aim = "Aim", Swap = "Next gun", Jump = "Jump" }
local PALE = Color3.fromRGB(239, 245, 249)
local editor: ScreenGui? = nil

local function edit()
	local gui = H.screen("TouchEditor", 60, Enum.ScreenInsets.None)
	editor = gui
	local shade = H.new("TextButton", "Shade", gui, nil, { Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(4, 10, 18), BackgroundTransparency = 0.3, BorderSizePixel = 0 })
	local top = H.new("Frame", "Top", gui, "Layout", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.14), AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 2 })
	H.list(top, false, 10).HorizontalAlignment = Enum.HorizontalAlignment.Center
	H.label(top, "Hint", "Drag each button to where your thumb wants it.", { tag = "Strong", order = 1 })
	local row = H.new("Frame", "Row", top, "Layout", { AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2 })
	H.list(row, true, 10)

	local all, home = spots(), usual()
	local handles: { [string]: GuiObject } = {}
	local function put(name: string, center: Vector2)
		local spot = all[name]
		spot.center = TouchRules.inside(center, spot.size, hud.AbsoluteSize)
		handles[name].Position = UDim2.fromOffset(spot.center.X, spot.center.Y)
	end
	for name, spot in all do
		local handle: GuiObject
		if real[name] then
			handle = real[name]:Clone()
		else
			handle = real.Low:Clone() -- jump is Roblox's own picture: ours stands in for it
			local icon = handle:FindFirstChild("Icon") :: TextLabel
			icon.Text = "arrow-large-up"
		end
		handle.Name, handle.Visible, handle.ZIndex, handle.Size, handle.AnchorPoint = name, true, 3, UDim2.fromOffset(spot.size, spot.size), Vector2.one / 2
		handle.BackgroundTransparency = 0.1
		handle.Parent = gui
		handles[name] = handle
		put(name, spot.center)
		local text = Instance.new("TextLabel")
		text.Text, text.TextSize, text.TextColor3, text.BackgroundTransparency, text.TextStrokeTransparency = LABELS[name], 13, PALE, 1, 0.4
		text.FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.SemiBold)
		text.AnchorPoint, text.Position, text.Size, text.ZIndex, text.Parent = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, -1), UDim2.fromOffset(110, 14), 3, handle
		handle.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end
			local from, was = input.Position, spot.center
			local moving = UserInputService.InputChanged:Connect(function(change)
				if change == input or (input.UserInputType == Enum.UserInputType.MouseButton1 and change.UserInputType == Enum.UserInputType.MouseMovement) then
					local by = change.Position - from
					put(name, was + Vector2.new(by.X, by.Y))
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

	H.button(row, "Default", { text = "Default", icon = "arrow-rotate-left", tag = "QuietButton", height = 44, order = 1, onPress = function()
		home = usual()
		for name, spot in home do
			put(name, spot.center)
		end
	end })
	H.button(row, "Done", { text = "Done", icon = "check", tag = "PrimaryButton", height = 44, order = 2, onPress = function()
		local save = {}
		for name, spot in all do
			local moved = (spot.center - home[name].center).Magnitude > 1
			local share = spot.center / hud.AbsoluteSize
			player:SetAttribute("Touch" .. name, if moved then share else nil) -- now; the server says the same once it has saved
			if moved then
				save[name] = { share.X, share.Y }
			end
		end
		Net.fire("SaveTouch", save)
		player:SetAttribute("EditingTouch", nil)
	end })
	shade.Selectable = false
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
