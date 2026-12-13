local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

-- The gun owns the camera full-time and the character never free-walks (seated
-- for the whole session), so the stock PlayerModule's movement controls would
-- otherwise sit there listening to WASD/arrow keys. Disabling them is what
-- actually stops arrow keys (and WASD) from doing anything stray; the camera
-- fight itself is also closed off below by having updateGun() reassert
-- CameraType/CFrame unconditionally every frame instead of only reactively.
do
	-- WaitForChild with no timeout would hang this whole script forever if this
	-- project doesn't ship a PlayerModule (it doesn't need to, since the camera
	-- is already fully custom) -- a 2s timeout makes this best-effort instead of
	-- a silent freeze.
	local playerScripts = player:FindFirstChildOfClass("PlayerScripts")
	local moduleInst = playerScripts and playerScripts:WaitForChild("PlayerModule", 2)
	if moduleInst then
		local ok, playerModule = pcall(require, moduleInst)
		if ok and playerModule then
			pcall(function() playerModule:GetControls():Disable() end)
		end
	end
end

local GunneryConfig = require(RS:WaitForChild("GunneryConfig"))
local state = RS:WaitForChild("GameState")
local Remotes = RS:WaitForChild("Remotes")
local FireGun = Remotes:WaitForChild("FireGun")
local ReloadGun = Remotes:WaitForChild("ReloadGun")

local turret = Workspace:WaitForChild("Turret5")
local turretSeat = turret:WaitForChild("TurretSeat")

local gunTemplate = RS:WaitForChild("GunneryAssets"):WaitForChild("GunViewmodel")
local gunModel = gunTemplate:Clone()
local body = gunModel.PrimaryPart
local barrel = gunModel:WaitForChild("Barrel")
local muzzle = barrel:WaitForChild("Muzzle")
local flash = muzzle:WaitForChild("Flash")
local smoke = muzzle:WaitForChild("Smoke")
local flashLight = muzzle:WaitForChild("FlashLight")
local fireSound = body:WaitForChild("FireSound")
local emptySound = body:WaitForChild("EmptySound")
local reloadSound = body:WaitForChild("ReloadSound")

local relOffsets = {}
for _, p in ipairs(gunModel:GetDescendants()) do
	if p:IsA("BasePart") and p ~= body then
		relOffsets[p] = body.CFrame:ToObjectSpace(p.CFrame)
	end
end

local GUN_OFFSET = CFrame.new(0.55, -0.5, -1.15) * CFrame.Angles(0, math.rad(4), 0)

-- Reload animation: a procedural dip/tilt applied on top of GUN_OFFSET, driven by
-- the turret's Reloading attribute. Not a KeyframeSequence since this is a viewmodel
-- prop (no rig), and updateGun() recomputes body.CFrame from the camera every frame,
-- so the offset has to be re-applied each frame rather than tweened directly.
local reloadActive = false
local reloadStart = 0
local reloadDuration = 1
local function reloadOffset(): CFrame
	if not reloadActive then return CFrame.new() end
	local t = math.clamp((time() - reloadStart) / reloadDuration, 0, 1)
	-- Dip down and tilt out over the first half, hold briefly, recover over the second half.
	local phase = if t < 0.5 then t * 2 elseif t < 0.7 then 1 else 1 - (t - 0.7) / 0.3
	phase = math.clamp(phase, 0, 1)
	local eased = phase * phase * (3 - 2 * phase)
	return CFrame.new(0, -0.22 * eased, 0.05 * eased) * CFrame.Angles(math.rad(-18 * eased), math.rad(10 * eased), 0)
end

local isSeated = false
local renderConn = nil
local firing = false
local nextFireTime = 0

-- Recoil: a quick camera-pitch kick (so the aim itself jumps, like a real gun)
-- plus a smaller cosmetic kick/tilt on the gun model, both decaying back to
-- rest every frame rather than tweened -- same reasoning as reloadOffset().
local recoilPitch = 0
local recoilKick = 0
local RECOIL_KICK_PITCH = math.rad(2.2)
local RECOIL_RECOVER_RATE = math.rad(14) -- radians/sec the camera kick settles back at
local RECOIL_DECAY_PER_SEC = 6 -- how fast the cosmetic 0..1 kick fades
local lastFrameClock = os.clock()

local function recoilOffset(): CFrame
	return CFrame.new(0, 0, 0.12 * recoilKick) * CFrame.Angles(math.rad(-6 * recoilKick), 0, 0)
end

local function applyRecoilKick()
	recoilPitch = math.min(recoilPitch + RECOIL_KICK_PITCH, RECOIL_KICK_PITCH * 2.2)
	recoilKick = 1
end

-- Scriptable first-person camera: we own camera.CFrame entirely while seated, instead of
-- Humanoid.CameraMode = LockFirstPerson, whose stock camera script keeps re-locking the
-- mouse every frame and fights the Upgrade/Pause dialogs' attempts to free it for clicking.
local yaw, pitch = 0, 0
local MOUSE_SENSITIVITY = 0.008
local PITCH_LIMIT = math.rad(80)

local mouseLookConn = UserInputService.InputChanged:Connect(function(input)
	if not isSeated then return end
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		yaw -= input.Delta.X * MOUSE_SENSITIVITY
		pitch = math.clamp(pitch - input.Delta.Y * MOUSE_SENSITIVITY, -PITCH_LIMIT, PITCH_LIMIT)
	end
end)

local function updateGun()
	local camera = Workspace.CurrentCamera
	if not camera then return end

	local now = os.clock()
	local dt = math.clamp(now - lastFrameClock, 0, 0.25)
	lastFrameClock = now
	recoilPitch = math.max(recoilPitch - RECOIL_RECOVER_RATE * dt, 0)
	recoilKick = math.max(recoilKick - RECOIL_DECAY_PER_SEC * dt, 0)

	-- Reassert every frame, unconditionally: the stock camera module shouldn't
	-- touch CameraType == Scriptable, but re-claiming it here every frame means
	-- even a stray external write can't win for more than one frame.
	camera.CameraType = Enum.CameraType.Scriptable
	local headPos = turretSeat.Position + Vector3.new(0, 2.5, 0)
	camera.CFrame = CFrame.new(headPos) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch + recoilPitch, 0, 0)

	local goal = camera.CFrame * GUN_OFFSET * reloadOffset() * recoilOffset()
	body.CFrame = goal
	for p, rel in pairs(relOffsets) do
		p.CFrame = goal * rel
	end
end

-- Minimal gun-only HUD: ammo readout + a touch fire button for mobile.
-- Everything else (salvage, wave, upgrades, pause) lives in the Outpost HUD.
local playerGui = player:WaitForChild("PlayerGui")
local gunGui = Instance.new("ScreenGui")
gunGui.Name = "GunnerHUD"
gunGui.ResetOnSpawn = false
gunGui.IgnoreGuiInset = true
gunGui.Enabled = false
gunGui.Parent = playerGui

local crosshair = Instance.new("Frame")
crosshair.Name = "Crosshair"
crosshair.Size = UDim2.new(0, 20, 0, 20)
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.new(0.5, 0, 0.5, 0)
crosshair.BackgroundTransparency = 1
crosshair.Parent = gunGui
local function crosshairLine(rotation)
	local l = Instance.new("Frame")
	l.BackgroundColor3 = Color3.new(1, 1, 1)
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = UDim2.new(0, 2, 0, 16)
	l.Position = UDim2.new(0.5, 0, 0.5, 0)
	l.Rotation = rotation
	l.Parent = crosshair
end
crosshairLine(0)
crosshairLine(90)

local ammoLabel = Instance.new("TextLabel")
ammoLabel.Name = "AmmoLabel"
ammoLabel.Size = UDim2.new(0, 160, 0, 36)
ammoLabel.AnchorPoint = Vector2.new(1, 1)
ammoLabel.Position = UDim2.new(1, -24, 1, -90)
ammoLabel.BackgroundTransparency = 0.5
ammoLabel.BackgroundColor3 = Color3.new(0, 0, 0)
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextSize = 22
ammoLabel.TextColor3 = Color3.new(1, 1, 1)
ammoLabel.Text = "40 / 40"
ammoLabel.Parent = gunGui
local ammoCorner = Instance.new("UICorner"); ammoCorner.CornerRadius = UDim.new(0, 8); ammoCorner.Parent = ammoLabel

local fireButton = nil
local reloadButton = nil
if UserInputService.TouchEnabled then
	fireButton = Instance.new("TextButton")
	fireButton.Name = "FireButton"
	fireButton.Size = UDim2.new(0, 96, 0, 96)
	fireButton.AnchorPoint = Vector2.new(1, 1)
	fireButton.Position = UDim2.new(1, -30, 1, -220)
	fireButton.BackgroundColor3 = Color3.fromRGB(255, 90, 70)
	fireButton.BackgroundTransparency = 0.25
	fireButton.Text = "FIRE"
	fireButton.Font = Enum.Font.GothamBold
	fireButton.TextSize = 20
	fireButton.TextColor3 = Color3.new(1, 1, 1)
	fireButton.Parent = gunGui
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = fireButton

	reloadButton = Instance.new("TextButton")
	reloadButton.Name = "ReloadButton"
	reloadButton.Size = UDim2.new(0, 72, 0, 48)
	reloadButton.AnchorPoint = Vector2.new(1, 1)
	reloadButton.Position = UDim2.new(1, -40, 1, -330)
	reloadButton.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	reloadButton.BackgroundTransparency = 0.25
	reloadButton.Text = "RELOAD"
	reloadButton.Font = Enum.Font.GothamBold
	reloadButton.TextSize = 14
	reloadButton.TextColor3 = Color3.new(1, 1, 1)
	reloadButton.Parent = gunGui
	local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 10); rc.Parent = reloadButton

	reloadButton.Activated:Connect(function()
		ReloadGun:FireServer()
		pcall(function() SoundService:PlayLocalSound(reloadSound) end)
	end)

	fireButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and state:GetAttribute("Phase") == "Wave" then firing = true end
	end)
	fireButton.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then firing = false end
	end)
end

local function updateAmmoLabel()
	ammoLabel.Text = string.format("%d / %d", turret:GetAttribute("CurrentAmmo") or 0, turret:GetAttribute("MaxAmmo") or 0)
	if turret:GetAttribute("Reloading") then
		ammoLabel.Text = ammoLabel.Text .. "  (reloading)"
	end
end
turret:GetAttributeChangedSignal("CurrentAmmo"):Connect(updateAmmoLabel)
turret:GetAttributeChangedSignal("MaxAmmo"):Connect(updateAmmoLabel)
turret:GetAttributeChangedSignal("Reloading"):Connect(updateAmmoLabel)
updateAmmoLabel()

turret:GetAttributeChangedSignal("Reloading"):Connect(function()
	if turret:GetAttribute("Reloading") then
		reloadActive = true
		reloadStart = time()
		reloadDuration = GunneryConfig.GetReloadTime(state:GetAttribute("ReloadLevel") or 0)
	else
		reloadActive = false
	end
end)

local function playMuzzleEffects()
	flash:Emit(6)
	smoke:Emit(4)
	flashLight.Brightness = 7
	task.delay(0.05, function() flashLight.Brightness = 0 end)
	pcall(function() SoundService:PlayLocalSound(fireSound) end)
end

local function tryFireOnce()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	if turret:GetAttribute("Reloading") then return end

	local ammo = turret:GetAttribute("CurrentAmmo") or 0
	if ammo <= 0 then
		pcall(function() SoundService:PlayLocalSound(emptySound) end)
		ReloadGun:FireServer()
		return
	end

	playMuzzleEffects()
	applyRecoilKick()
	FireGun:FireServer(camera.CFrame.LookVector)
end

local function doReload()
	if turret:GetAttribute("Reloading") then return end
	if (turret:GetAttribute("CurrentAmmo") or 0) >= (turret:GetAttribute("MaxAmmo") or 0) then return end
	pcall(function() SoundService:PlayLocalSound(reloadSound) end)
	ReloadGun:FireServer()
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if not isSeated then return end
	if state:GetAttribute("Phase") ~= "Wave" or state:GetAttribute("Paused") then return end -- mouse is free for the HUD/upgrade shop between waves and while paused
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		firing = true
	elseif input.KeyCode == Enum.KeyCode.R then
		doReload()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		firing = false
	end
end)

RunService.Heartbeat:Connect(function()
	if not isSeated or not firing then return end
	if state:GetAttribute("Paused") then return end
	if state:GetAttribute("Phase") ~= "Wave" then return end
	local now = time()
	if now >= nextFireTime then
		local fireRateLevel = player:GetAttribute("FireRateLevel")
		fireRateLevel = state:GetAttribute("FireRateLevel") or 0
		nextFireTime = now + GunneryConfig.GetFireCooldown(fireRateLevel)
		tryFireOnce()
	end
end)

-- Pure POV: mouse is locked+hidden for aiming during a Wave, and freed (visible,
-- unlocked) during Intermission/Defeat so the Outpost HUD's Upgrade shop, Start
-- Wave, Pause and Restart buttons are actually clickable. Fire/reload input and
-- the touch buttons are gated the same way (see InputBegan/Heartbeat above and
-- the FireButton handler) so a click meant for a HUD button never fires the gun.
local function applyInputMode()
	if not isSeated then return end
	local aiming = state:GetAttribute("Phase") == "Wave" and not state:GetAttribute("Paused")
	UserInputService.MouseBehavior = if aiming then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not aiming
	crosshair.Visible = aiming
	if fireButton then fireButton.Visible = aiming end
	if reloadButton then reloadButton.Visible = aiming end
end
state:GetAttributeChangedSignal("Phase"):Connect(applyInputMode)
state:GetAttributeChangedSignal("Paused"):Connect(applyInputMode)

-- Hides the local player's own avatar from their own camera (does not affect
-- what the server or other clients see) so POV shows only the held weapon.
local function hidePartLocally(part: Instance)
	if part:IsA("BasePart") or part:IsA("Decal") then
		(part :: BasePart).LocalTransparencyModifier = 1
	end
end
local function hideCharacterLocally(character: Model)
	for _, part in ipairs(character:GetDescendants()) do
		hidePartLocally(part)
	end
	character.DescendantAdded:Connect(hidePartLocally)
end

local function onSeatedChanged(active, seatPart)
	if active and seatPart == turretSeat then
		isSeated = true
		local camera = Workspace.CurrentCamera
		-- Face the attack lane (-Z, the direction AttackRoutes' nodes approach from), not the
		-- seat's own orientation: TurretSeat faces +Z (it sits behind the gun, away from
		-- enemies) so the turret mesh doesn't clip the camera. yaw = 0 keeps the default
		-- CFrame.Angles forward (-Z), which is the correct starting aim.
		yaw, pitch = 0, 0
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 80
		applyInputMode()
		gunModel.Parent = camera
		gunGui.Enabled = true
		if renderConn then renderConn:Disconnect() end
		renderConn = RunService.RenderStepped:Connect(updateGun)
	else
		isSeated = false
		firing = false
		gunGui.Enabled = false
		local camera = Workspace.CurrentCamera
		if camera then camera.CameraType = Enum.CameraType.Custom end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		gunModel.Parent = nil
	end
end

local function onCharacterAdded(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.Seated:Connect(onSeatedChanged)
	hideCharacterLocally(character)
	-- The server seats the player immediately on spawn (seatPlayer() in
	-- OutpostGunnery), often before this script finishes its WaitForChild calls
	-- and reaches the line above -- Humanoid.Seated is edge-triggered, so a seat
	-- that already happened before we connected would otherwise never fire our
	-- handler at all. Catch that already-seated case explicitly.
	if humanoid.SeatPart == turretSeat then
		onSeatedChanged(true, turretSeat)
	end
end

if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)
