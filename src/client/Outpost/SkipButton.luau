--!strict
-- SKIP, over a film: a button for mouse and finger, and B held on a controller. Nothing you press by accident skips it: no space bar,
-- no single B, those are jump and crouch (owner, 2026-12-24). Destroy what it returns when the film is over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local PadRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("PadRules"))
local Fonts = require(ReplicatedStorage.Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

return function(skip: () -> ()): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DropSkip", false, 51
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- never under a notch or rounded corner
	local b = Instance.new("TextButton")
	b.Name, b.Text, b.FontFace, b.TextSize = "Skip", if H.inputMode() == "Gamepad" then "HOLD " .. string.upper(H.padWord(Enum.KeyCode.ButtonB)) .. " TO SKIP" else "SKIP", Fonts.display(), 20
	b.TextColor3, b.BackgroundColor3, b.BackgroundTransparency, b.AutoButtonColor = Color3.new(1, 1, 1), Color3.fromRGB(15, 20, 28), 0.2, true
	b.AnchorPoint, b.Position, b.Size = Vector2.new(1, 1), UDim2.new(1, -16, 0.9, -8), UDim2.fromOffset(132, 48) -- >= 44 px tap target
	b.AutomaticSize = Enum.AutomaticSize.X
	local corner, stroke = Instance.new("UICorner"), Instance.new("UIStroke")
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), b
	stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode, stroke.Parent = Color3.fromRGB(70, 225, 255), 1.5, Enum.ApplyStrokeMode.Border, b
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
	context.Parent = ReplicatedStorage
	gui.Destroying:Once(function()
		context:Destroy()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end
