--!strict
-- The view thrown about by something heavy close by. Only moves the camera, never turns it: the camera script starts each frame from
-- where it last looked. Before the gun is put in front of it (GunClient, + 2), or the gun stays behind and shakes on your screen. Several at once don't add up; the strongest counts.
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Hearing = require(script.Parent:WaitForChild("Hearing"))

local player = Players.LocalPlayer
local jolt, rumble = 0, 0
local sway = 0 -- the slow half of it: what is left when the crack is over

RunService:BindToRenderStep("Jolt", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if jolt + sway > 0.01 and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not GuiService.ReducedMotionEnabled then
		local t = os.clock() * 38
		local slow = os.clock() * 11
		(Workspace.CurrentCamera :: Camera).CFrame += Vector3.new(math.noise(t, 1), math.noise(t, 2) * 1.4, math.noise(t, 3)) * jolt + Vector3.new(math.noise(slow, 4), math.noise(slow, 5) * 1.4, 0) * sway
	end
	local shake = if jolt > 0.03 and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and player:GetAttribute("Aboard") == false then math.min(1, jolt * 1.6) else 0
	if shake ~= rumble then -- the controller feels it too
		rumble = shake
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, shake)
	end
	jolt *= math.exp(-dt * 11)
	sway *= math.exp(-dt / 0.35)
end)

-- strength: studs, right on top of it. Nothing from `far` studs on.
return function(strength: number, at: Vector3, far: number?)
	local camera = Workspace.CurrentCamera
	if camera then
		local near = strength * math.clamp(1 - (camera.CFrame.Position - at).Magnitude / (far or 90), 0, 1)
		jolt = math.max(jolt, near)
		sway = math.max(sway, if strength > 0.8 then near * 0.45 else 0) -- only the heavy ones roll on
		if near > 0.6 and player:GetAttribute("Aboard") == false then
			Hearing.stun(near * 0.6)
		end
	end
end
