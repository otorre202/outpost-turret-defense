--!strict
-- The view thrown about by something heavy close by. Only moves the camera, never turns it: the camera script starts each frame from
-- where it last looked. Several at once don't add up; the strongest counts.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local jolt = 0

RunService:BindToRenderStep("Jolt", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if jolt > 0.01 and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not GuiService.ReducedMotionEnabled then
		local t = os.clock() * 38
		(Workspace.CurrentCamera :: Camera).CFrame += Vector3.new(math.noise(t, 1), math.noise(t, 2) * 1.4, math.noise(t, 3)) * jolt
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
