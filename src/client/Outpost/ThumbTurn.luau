--!strict
-- A thumb held on a button turns the view from there (Fire in GunClient, the grenades). The button swallows that touch, so the camera
-- script never sees it, and another finger on the screen still looks around as usual.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local STEEPEST = 1.35 -- radians up or down
local ThumbTurn = {}
ThumbTurn.SWIPE = Vector2.new(1, 0.66) * math.rad(1) -- radians a pixel: what Roblox's camera (CameraInput) makes of a finger on the screen

local turn = Vector2.zero -- radians since the last frame

-- Yields until the finger is up. speed: radians a pixel right now; nil: it turns nothing.
function ThumbTurn.follow(input: InputObject, speed: () -> Vector2?)
	local at = input.Position
	local moved = UserInputService.InputChanged:Connect(function(change)
		if change == input then
			local by = change.Position - at
			at = change.Position
			turn += Vector2.new(by.X, by.Y) * (speed() or Vector2.zero)
		end
	end)
	while input.UserInputState ~= Enum.UserInputState.End and input.UserInputState ~= Enum.UserInputState.Cancel do
		task.wait()
	end
	moved:Disconnect()
end

-- After the camera script, which starts each frame from where the camera last looked.
RunService:BindToRenderStep("ThumbTurn", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = Workspace.CurrentCamera
	if camera and turn ~= Vector2.zero then
		local cf = camera.CFrame
		local pitch = math.asin(math.clamp(cf.LookVector.Y, -1, 1))
		local up = math.clamp(pitch - turn.Y * UserSettings():GetService("UserGameSettings"):GetCameraYInvertValue(), -STEEPEST, STEEPEST) - pitch
		camera.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, -turn.X, 0) * cf.Rotation * CFrame.Angles(up, 0, 0)
	end
	turn = Vector2.zero
end)

return ThumbTurn
