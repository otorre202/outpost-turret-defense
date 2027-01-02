--!strict
-- SKIP, over a film, in the middle at the bottom: a button for mouse and finger, the space bar (owner, 2026-12-29), and B held on a
-- controller, where a single B is crouch. Destroy what it returns when the film is over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local PadRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("PadRules"))
local Fonts = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Look"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local EARLY = 0.7 -- seconds in which a space bar was still meant as a jump

return function(skip: () -> ()): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DropSkip", false, 51
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- never under a notch or rounded corner
	local b = Instance.new("TextButton")
	b.Name, b.FontFace, b.TextSize = "Skip", Fonts.display(), 20
	b.Modal = true -- frees the mouse: a film hides the screen that does it otherwise (GunClient)
	local function look()
		local mode = H.inputMode()
		b.Text = if mode == "Gamepad" then "HOLD " .. string.upper(H.padWord(Enum.KeyCode.ButtonB)) .. " TO SKIP" elseif mode == "Touch" then "SKIP" else "SPACE TO SKIP"
	end
	look()
	local switched = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(look)
	local born = os.clock()
	b.TextColor3, b.BackgroundColor3, b.BackgroundTransparency, b.AutoButtonColor = Color3.new(1, 1, 1), Look.PANEL, 0.2, true
	b.AnchorPoint, b.Position, b.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12), UDim2.fromOffset(132, 48) -- >= 44 px tap target
	b.AutomaticSize = Enum.AutomaticSize.X
	local corner, stroke, padding = Instance.new("UICorner"), Instance.new("UIStroke"), Instance.new("UIPadding")
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), b
	stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent = Look.CYAN, 1.5, Enum.ApplyStrokeMode.Border, b
	padding.PaddingLeft, padding.PaddingRight, padding.Parent = UDim.new(0, 18), UDim.new(0, 18), b
	b.Activated:Connect(skip)
	b.Parent = gui
	local context, action = Instance.new("InputContext"), Instance.new("InputAction")
	context.Name, context.Priority, context.Sink = "DropSkipContext", 2000, true
	action.Name, action.Parent = "Skip", context
	local bind = Instance.new("InputBinding")
	bind.KeyCode, bind.Parent = Enum.KeyCode.ButtonB, action
	local press = 0
	action.Pressed:Connect(function()
		press += 1
		local this = press
		task.delay(PadRules.HOLD, function()
			if press == this and gui.Parent then
				skip()
			end
		end)
	end)
	action.Released:Connect(function()
		press += 1
	end)
	local space, bar = Instance.new("InputAction"), Instance.new("InputBinding")
	space.Name, bar.KeyCode, bar.Parent, space.Parent = "Space", Enum.KeyCode.Space, space, context
	space.Pressed:Connect(function()
		if os.clock() - born > EARLY then
			skip()
		end
	end)
	context.Parent = ReplicatedStorage
	gui.Destroying:Once(function()
		context:Destroy()
		switched:Disconnect()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end
