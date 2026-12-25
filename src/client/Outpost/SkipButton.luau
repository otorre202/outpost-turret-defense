--!strict
-- SKIP, over a film: a button for mouse and finger, the space bar, and B on a controller. Destroy what it returns when the film is over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

return function(skip: () -> ()): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DropSkip", false, 51
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- never under a notch or rounded corner
	local b = Instance.new("TextButton")
	b.Name, b.Text, b.Font, b.TextSize = "Skip", if H.inputMode() == "Gamepad" then "SKIP  " .. string.upper(H.padWord(Enum.KeyCode.ButtonB)) else "SKIP  ▶", Enum.Font.GothamBold, 20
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
	for _, key in { Enum.KeyCode.Space, Enum.KeyCode.ButtonB } do
		local bind = Instance.new("InputBinding")
		bind.KeyCode, bind.Parent = key, action
	end
	action.Pressed:Connect(skip)
	context.Parent = ReplicatedStorage
	gui.Destroying:Once(function()
		context:Destroy()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end
