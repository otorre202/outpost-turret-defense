--!strict
-- The view thrown about by something heavy close by. Only moves the camera, never turns it: the camera script starts each frame from
-- where it last looked. Before the gun is put in front of it (GunClient, + 2), or the gun stays behind and shakes on your screen. Several at once don't add up; the strongest counts.
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local jolt, rumble = 0, 0

RunService:BindToRenderStep("Jolt", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if jolt > 0.01 and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not GuiService.ReducedMotionEnabled then
		local t = os.clock() * 38
		(Workspace.CurrentCamera :: Camera).CFrame += Vector3.new(math.noise(t, 1), math.noise(t, 2) * 1.4, math.noise(t, 3)) * jolt
	end
	local shake = if jolt > 0.03 and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and player:GetAttribute("Aboard") == false then math.min(1, jolt * 1.6) else 0
	if shake ~= rumble then -- the controller feels it too
		rumble = shake
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, shake)
	end
	jolt *= math.exp(-dt * 7)
end)

-- strength: studs, right on top of it. Nothing from `far` studs on.
return function(strength: number, at: Vector3, far: number?)
	local camera = Workspace.CurrentCamera
	if camera then
		jolt = math.max(jolt, strength * math.clamp(1 - (camera.CFrame.Position - at).Magnitude / (far or 90), 0, 1))
	end
end
