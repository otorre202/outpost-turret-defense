--!strict
-- What you look through. Three things:
--  * The glass: helmet rim, scratches, prints and dust, and a streak of light. It lies under every other screen, so nothing
--    the HUD says is behind a scratch. The marks are faint until you face a light, as on real glass.
--  * The HUD floats a little behind your head (the "Float" frames of OutpostHUD and GunnerHUD).
--  * Depth of field. Light on purpose: everything in fighting range stays sharp, only the far distance softens. A study of
--    32 shooter players found it cost no aim but gave ten of them eye strain, so it has a switch (LookBlur, as the marks have LookMarks).
-- Pictures: vault Assets/Visor v01, from the owner's CC0 sources.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local state = ReplicatedStorage:WaitForChild("GameState")

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder = "VisorGlass", false, Enum.ScreenInsets.None, -5
gui.Parent = playerGui
local function layer(name: string, id: number, size: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name, l.Image, l.BackgroundTransparency, l.ImageTransparency = name, "rbxassetid://" .. id, 1, 1
	l.AnchorPoint, l.Position, l.Size, l.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(size, size), gui
	return l
end
local wear, glare, rim = layer("Wear", 112288528009497, 1), layer("Glare", 106459512055396, 1.35), layer("Rim", 122797235024785, 1)
rim.ImageTransparency = 0

local blur = Instance.new("DepthOfFieldEffect")
blur.Name, blur.Enabled = "VisorFocus", false

local INDOORS = 0.35 -- how lit the glass is by the ship's lamps
local FLOAT = 7 -- pixels the HUD may lag
local light, focus, far, near, deep = 0, 60, 0, 0, 60
local float, lastLook = Vector2.zero, Vector3.zAxis
local look, lookAt = 40, 0

-- What is in the middle of the view, in studs. Asked ten times a second.
local function ahead(camera: Camera, reach: number): number
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { player.Character :: Instance, camera }
	local hit = Workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * reach, params)
	return if hit then hit.Distance else reach
end

local function sunlit(camera: Camera): (number, Vector2)
	local sun = Lighting:GetSunDirection()
	local facing = math.max(0, camera.CFrame.LookVector:Dot(sun))
	if facing == 0 then
		return 0, Vector2.zero
	end
	local at = camera:WorldToViewportPoint(camera.CFrame.Position + sun * 1000)
	return facing ^ 5, Vector2.new(math.clamp(at.X / camera.ViewportSize.X - 0.5, -1, 1), math.clamp(at.Y / camera.ViewportSize.Y - 0.5, -1, 1))
end

RunService:BindToRenderStep("Visor", Enum.RenderPriority.Camera.Value + 4, function(dt)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	dt = math.min(dt, 0.1)
	local aboard, down = player:GetAttribute("Aboard") ~= false, player:GetAttribute("Downed") == true
	local wearing = not player:GetAttribute("Dropping") and not player:GetAttribute("Mortar") and player.Character ~= nil -- those have their own cameras and focus
	gui.Enabled = wearing
	if blur.Parent ~= camera then
		blur.Parent = camera
	end
	if not wearing then
		blur.Enabled = false
		return
	end

	-- the glass
	local want, at = INDOORS, Vector2.new(camera.CFrame.LookVector.X * 0.4, -0.3)
	if not aboard then
		want, at = sunlit(camera)
	end
	light += (want - light) * (1 - math.exp(-6 * dt))
	local marks = player:GetAttribute("LookMarks") ~= false
	wear.ImageTransparency = if marks then 1 - (0.07 + 0.07 * light) else 1
	glare.ImageTransparency = if marks then 1 - (0.02 + 0.1 * light) else 1
	glare.Position = UDim2.fromScale(0.5 - at.X * 0.16, 0.5 - at.Y * 0.1) -- slides against the light

	-- the HUD behind your head
	local turn = camera.CFrame:VectorToObjectSpace(camera.CFrame.LookVector - lastLook) / math.max(dt, 1 / 240)
	lastLook = camera.CFrame.LookVector
	local lag = if GuiService.ReducedMotionEnabled then Vector2.zero else Vector2.new(-turn.X, turn.Y) * 2.2
	if lag.Magnitude > FLOAT then
		lag = lag.Unit * FLOAT
	end
	float = float:Lerp(lag, 1 - math.exp(-12 * dt))
	for _, name in { "OutpostHUD", "GunnerHUD" } do
		local screen = playerGui:FindFirstChild(name)
		local frame = screen and screen:FindFirstChild("Float", true)
		if frame and frame:IsA("GuiObject") then
			frame.Position = UDim2.fromOffset(float.X, float.Y)
		end
	end

	-- the focus
	blur.Enabled = player:GetAttribute("LookBlur") ~= false
	if not blur.Enabled then
		return
	end
	if aboard and os.clock() - lookAt > 0.1 then
		lookAt, look = os.clock(), ahead(camera, 120)
	end
	local toFocus, toDeep, toFar, toNear = 0, 0, 0, 0
	if state:GetAttribute("Paused") and not aboard then
		toFocus, toDeep, toFar = 0, 1, 0.8 -- behind a menu the world falls back
	elseif down then
		toFocus, toDeep, toFar = 5, 6, 0.55
	elseif aboard then
		toFocus, toDeep, toFar, toNear = look, 5 + look * 0.7, 0.28, 0.12 -- nothing to shoot at: a lens that follows your eyes
	else
		toFocus, toDeep, toFar = 60, 60, 0.1 -- the gun and everything out to 120 studs is sharp (they shoot from 60), then it softens a touch: the wreck off the beach has to read
	end
	local ease = 1 - math.exp(-5 * dt) -- eyes take a moment
	focus += (toFocus - focus) * ease
	deep += (toDeep - deep) * ease
	far += (toFar - far) * ease
	near += (toNear - near) * ease
	blur.FocusDistance, blur.InFocusRadius, blur.FarIntensity, blur.NearIntensity = focus, deep, far, near
end)
