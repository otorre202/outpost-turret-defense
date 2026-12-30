--!strict
-- What you look through. Four things:
--  * The helmet round the glass. It is fixed to your head and the view is not, so it moves the most: against your turns, and with your steps.
--  * The glass: scratches, prints and dust, and a streak of light. It lies under every other screen, so nothing
--    the HUD says is behind a scratch. The marks are faint until you face a light, as on real glass.
--  * The HUD floats a little behind your head (the "Float" frames of the screens in FLOATS). It comes on in turn when you
--    put your feet down, and jumps when you are hit. Not with reduced motion.
--  * Depth of field. Light on purpose: everything in fighting range stays sharp, only the far distance softens. A study of
--    32 shooter players found it cost no aim but gave ten of them eye strain, so it has a switch (LookBlur, as the marks have LookMarks).
-- Pictures: vault Assets/Visor v01, from the owner's CC0 sources, and Assets/Visor v02 for the helmet.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HudIcons"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ScreenInsets, gui.DisplayOrder = "VisorGlass", false, Enum.ScreenInsets.None, -5
gui.Parent = playerGui
local function layer(name: string, id: number, size: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name, l.Image, l.BackgroundTransparency, l.ImageTransparency = name, "rbxassetid://" .. id, 1, 1
	l.AnchorPoint, l.Position, l.Size, l.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(size, size), gui
	return l
end
local wear, glare, shell = layer("Wear", 112288528009497, 1), layer("Glare", 106459512055396, 1.35), layer("Shell", 0, 1.035)
shell.Image, shell.ImageTransparency = HudIcons.SHELL, 0
local seal = require(script.Parent:WaitForChild("Helmet")).mount(gui)
seal.Size = UDim2.new(1, 28, 1, 28) -- it moves: no gap at the edge

local blur = Instance.new("DepthOfFieldEffect")
blur.Name, blur.Enabled = "VisorFocus", false

local INDOORS = 0.35 -- how lit the glass is by the ship's lamps
local FLOAT = 7 -- pixels the HUD may lag
local FLOATS = { "OutpostHUD", "GunnerHUD", "TurretHUD" }
local JUMP = 0.2 -- seconds the HUD is thrown off by a hit
local landed, struck, worn = -math.huge, -math.huge, false
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Hurt").OnClientEvent:Connect(function()
	struck = os.clock()
end)
-- A projector starting: on, off, on, off, on. since: seconds from its turn.
local function lit(since: number): boolean
	return since > 0 and not (since > 0.07 and since < 0.15) and not (since > 0.24 and since < 0.29)
end
local light, focus, far, near, deep = 0, 60, 0, 0, 60
local float, lastLook = Vector2.zero, Vector3.zAxis
local strides, stepping = 0, 0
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
	if wearing and not worn and not aboard then
		landed = os.clock()
	end
	worn, gui.Enabled = wearing, wearing and not player:GetAttribute("Shoulder") -- over your shoulder there is no helmet round the picture
	seal.Visible = wearing and player:GetAttribute("LookMarks") ~= false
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
	local bob = Vector2.zero
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and not GuiService.ReducedMotionEnabled then
		local pace = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		strides += pace * dt * 0.42
		stepping += (math.clamp(pace / 26, 0, 1) - stepping) * (1 - math.exp(-8 * dt))
		bob = Vector2.new(math.sin(strides) * 2.5, math.abs(math.cos(strides)) * 4 + math.sin(os.clock() * 1.3) * 0.8) * stepping + Vector2.new(0, math.sin(os.clock() * 1.5) * 1.2)
	end
	shell.Position = UDim2.new(0.5, -float.X * 1.2 + bob.X, 0.5, -float.Y * 1.2 + bob.Y)
	seal.Position = UDim2.fromOffset(bob.X - float.X * 1.2 - 14, bob.Y - float.Y * 1.2 - 14) -- its lit edge is part of it
	local calm, thrown = GuiService.ReducedMotionEnabled, Vector2.zero
	local left = 1 - (os.clock() - struck) / JUMP
	if left > 0 and not calm then
		local n = math.floor(os.clock() * 40) -- a new place forty times a second
		thrown = Vector2.new(math.noise(n * 0.7, 3), math.noise(n * 0.7, 9)) * 14 * left
	end
	for i, name in FLOATS do
		local screen = playerGui:FindFirstChild(name)
		local frame = screen and screen:FindFirstChild("Float", true)
		if frame and frame:IsA("GuiObject") then
			frame.Position = UDim2.fromOffset(float.X + thrown.X, float.Y + thrown.Y)
			frame.Visible = calm or lit(os.clock() - landed - 0.18 * (i - 1))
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
	if player:GetAttribute("Menu") and not aboard then
		toFocus, toDeep, toFar = if player:GetAttribute("Shoulder") then 6 else 3, 3, 0.8 -- behind a menu the world falls back; you and your wrist (Wrist) stay sharp
	elseif down then
		toFocus, toDeep, toFar = 5, 6, 0.55
	elseif aboard then
		toFocus, toDeep, toFar, toNear = look, 8 + look * 0.9, 0.035, 0.05 -- keep the view through the bridge glass readable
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
