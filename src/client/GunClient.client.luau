--!strict
-- GunClient — first-person (R15) controller for the Plasma Machine Gun.
--
--  * Locked first-person camera; the player walks freely.
--  * You see the Tideline gloves and sleeves (Shared.GunView), not your avatar's arms. They and the real gun follow
--    one motion, authored in Blender: the gun by re-aiming its GunGrip.C0 each frame, the drum by its AmmoBox joint.
--    Other players see your avatar hold the gun, posed by GunHold.client.
--  * Humanoid.CameraOffset pushes the eye forward of the shoulders.
--  * Fire: muzzle flash/sparks/light + recoil locally; the server ammo, cooldown, projectile and
--    damage.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local GunneryConfig = require(RS:WaitForChild("GunneryConfig"))
local GunRig = require(RS:WaitForChild("GunRig"))
local GunReload = require(RS:WaitForChild("GunReload"))
local GunView = require(RS:WaitForChild("Shared"):WaitForChild("GunView"))
local state = RS:WaitForChild("GameState")
local Remotes = RS:WaitForChild("Remotes")
local FireGun = Remotes:WaitForChild("FireGun") :: RemoteEvent
local ReloadGun = Remotes:WaitForChild("ReloadGun") :: RemoteEvent
local TracerShot = Remotes:WaitForChild("TracerShot") :: RemoteEvent

local TOOL_NAME = "PlasmaMG"

player.CameraMode = Enum.CameraMode.LockFirstPerson

-- ===== tuning =====
-- the whole view, gun and arms, in front of the camera
local VIEW_OFFSET = CFrame.new(0.075, -0.075, 0.2175)
local FPS_CAMERA_OFFSET = Vector3.new(0, 0, -0.8) -- eye forward of the shoulders (HRP space)
local RECOIL_CAMERA_PITCH = math.rad(1.6)
local RECOIL_CAMERA_RECOVER = math.rad(12) -- rad/sec
-- ===== per-equip state =====
type Equipped = {
	tool: Tool,
	grip: Motor6D,
	drum: Motor6D,
	drumC0: CFrame, -- seated
	drumParts: { BasePart },
	root: BasePart,
	upperTorso: BasePart,
	muzzle: Attachment,
	flash: ParticleEmitter?,
	smoke: ParticleEmitter?,
	sparks: ParticleEmitter?,
	flashLight: PointLight?,
	gunParts: { BasePart },
	humanoid: Humanoid?,
	view: GunView.View,
}
local equipped: Equipped? = nil

local function sound(name: string)
	local e = equipped
	local s = e and e.root:FindFirstChild(name)
	if s and s:IsA("Sound") then
		pcall(function() SoundService:PlayLocalSound(s) end)
	end
end

-- Plasma palette on the muzzle FX (kept in GunneryConfig so the bolt matches)
local function tintMuzzle(muzzle: Attachment)
	local PLASMA, CORE = GunneryConfig.PlasmaColor, GunneryConfig.PlasmaCoreColor
	for _, fx in muzzle:GetChildren() do
		if fx:IsA("ParticleEmitter") and fx.Name == "Flash" then
			fx.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, CORE),
				ColorSequenceKeypoint.new(0.12, PLASMA),
				ColorSequenceKeypoint.new(1, PLASMA),
			})
			fx.LightEmission = 1
		elseif fx:IsA("PointLight") then
			fx.Color = PLASMA
		end
	end
end

-- ===== HUD =====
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
for _, rot in { 0, 90 } do
	local l = Instance.new("Frame")
	l.BackgroundColor3 = Color3.new(1, 1, 1)
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = UDim2.new(0, 2, 0, 16)
	l.Position = UDim2.new(0.5, 0, 0.5, 0)
	l.Rotation = rot
	l.Parent = crosshair
end

local ammoLabel = Instance.new("TextLabel")
ammoLabel.Name = "AmmoLabel"
ammoLabel.Size = UDim2.new(0, 170, 0, 36)
ammoLabel.AnchorPoint = Vector2.new(1, 1)
ammoLabel.Position = UDim2.new(1, -24, 1, -90)
ammoLabel.BackgroundTransparency = 0.5
ammoLabel.BackgroundColor3 = Color3.new(0, 0, 0)
ammoLabel.Font = Enum.Font.GothamBold
ammoLabel.TextSize = 22
ammoLabel.TextColor3 = Color3.new(1, 1, 1)
ammoLabel.Parent = gunGui
local ammoCorner = Instance.new("UICorner"); ammoCorner.CornerRadius = UDim.new(0, 8); ammoCorner.Parent = ammoLabel

-- A visible Modal button is Roblox's supported way to free the mouse in
-- LockFirstPerson: shown between waves / while paused so the Outpost HUD's
-- Start Wave, Upgrades and Pause buttons can be clicked.
local unlockGui = Instance.new("ScreenGui")
unlockGui.Name = "FPSMouseUnlock"
unlockGui.ResetOnSpawn = false
unlockGui.Parent = playerGui
local unlockButton = Instance.new("TextButton")
unlockButton.Name = "Unlock"
unlockButton.Modal = true
unlockButton.Text = ""
unlockButton.BackgroundTransparency = 1
unlockButton.Size = UDim2.fromOffset(1, 1)
unlockButton.Visible = false
unlockButton.Parent = unlockGui

local fireButton: TextButton? = nil
local reloadButton: TextButton? = nil
local firing = false

local function isAiming(): boolean
	return state:GetAttribute("Phase") == "Wave" and not state:GetAttribute("Paused")
end

local function ammo(): number return (player:GetAttribute("CurrentAmmo") :: number?) or 0 end
local function maxAmmo(): number return (player:GetAttribute("MaxAmmo") :: number?) or 0 end
local function reloading(): boolean return player:GetAttribute("Reloading") == true end

local function updateAmmoLabel()
	ammoLabel.Text = string.format("%d / %d%s", ammo(), maxAmmo(), if reloading() then "  (reloading)" else "")
end
for _, a in { "CurrentAmmo", "MaxAmmo", "Reloading" } do
	player:GetAttributeChangedSignal(a):Connect(updateAmmoLabel)
end
updateAmmoLabel()

local function doReload()
	if not equipped or reloading() or ammo() >= maxAmmo() then return end
	ReloadGun:FireServer()
end

if UserInputService.TouchEnabled then
	local fb = Instance.new("TextButton")
	fb.Name = "FireButton"
	fb.Size = UDim2.new(0, 96, 0, 96)
	fb.AnchorPoint = Vector2.new(1, 1)
	fb.Position = UDim2.new(1, -30, 1, -220)
	fb.BackgroundColor3 = Color3.fromRGB(255, 90, 70)
	fb.BackgroundTransparency = 0.25
	fb.Text = "FIRE"
	fb.Font = Enum.Font.GothamBold
	fb.TextSize = 20
	fb.TextColor3 = Color3.new(1, 1, 1)
	fb.Parent = gunGui
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = fb
	fb.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and isAiming() then firing = true end
	end)
	fb.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then firing = false end
	end)
	fireButton = fb

	local rb = Instance.new("TextButton")
	rb.Name = "ReloadButton"
	rb.Size = UDim2.new(0, 72, 0, 48)
	rb.AnchorPoint = Vector2.new(1, 1)
	rb.Position = UDim2.new(1, -40, 1, -330)
	rb.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	rb.BackgroundTransparency = 0.25
	rb.Text = "RELOAD"
	rb.Font = Enum.Font.GothamBold
	rb.TextSize = 14
	rb.TextColor3 = Color3.new(1, 1, 1)
	rb.Parent = gunGui
	local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 10); rc.Parent = rb
	rb.Activated:Connect(doReload)
	reloadButton = rb

	-- Fixed offsets from the bottom pushed Reload off the top of short phones (375 px tall),
	-- so place Fire beside Roblox's jump button, Reload above it and the ammo count to its left.
	-- AbsolutePosition is one shared space for every ScreenGui; subtracting our gui's origin
	-- turns it into offsets for this gui, whatever its inset settings.
	task.spawn(function()
		local touchGui = playerGui:WaitForChild("TouchGui", 60)
		local frame = touchGui and touchGui:WaitForChild("TouchControlFrame", 60)
		local jump = frame and frame:WaitForChild("JumpButton", 60)
		if not (jump and jump:IsA("GuiObject")) then return end
		local function place(obj: GuiObject, right: number, bottom: number)
			local origin = gunGui.AbsolutePosition
			obj.AnchorPoint = Vector2.new(1, 1)
			obj.Position = UDim2.fromOffset(right - origin.X, bottom - origin.Y)
		end
		local function layout()
			local jp, js = jump.AbsolutePosition, jump.AbsoluteSize
			local size = math.clamp(math.floor(js.Y * 1.15), 72, 110)
			fb.Size = UDim2.fromOffset(size, size)
			local fireRight, bottom = jp.X - 12, jp.Y + js.Y
			place(fb, fireRight, bottom)
			place(rb, fireRight, bottom - size - 10)
			place(ammoLabel, fireRight - size - 12, bottom)
		end
		jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout)
		jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
		layout()
	end)
end

local function applyInputMode()
	local aiming = isAiming()
	unlockButton.Visible = not aiming
	crosshair.Visible = aiming
	if fireButton then fireButton.Visible = aiming end
	if reloadButton then reloadButton.Visible = aiming end
	if not aiming then firing = false end
end
state:GetAttributeChangedSignal("Phase"):Connect(applyInputMode)
state:GetAttributeChangedSignal("Paused"):Connect(applyInputMode)
applyInputMode()

-- ===== reload timeline state (GunReload) =====
local reloadActive = false
local reloadStart = 0
local reloadDuration = 1
local nextMarker = 1

-- Tuning aid: set the LocalPlayer attribute "DebugReloadT" (seconds, 0..1.8)
-- from the command bar to freeze the reload pose at that moment.
local function debugReloadT(): number?
	local v = player:GetAttribute("DebugReloadT")
	return if typeof(v) == "number" then v else nil
end

-- seconds along GunReload's reference timeline
local function reloadT(): number
	return debugReloadT() or (time() - reloadStart) * (GunReload.REF_DURATION / math.max(reloadDuration, 0.1))
end

-- ===== motion state =====
local recoilPitch = 0 -- camera kick (radians), recovers over time
local shotTime, shots = -math.huge, 0
local lastClock = os.clock()
local lastView: CFrame? = nil
local turn = Vector2.zero -- how fast you are looking around, smoothed
local stride, gait = 0, 0

player:GetAttributeChangedSignal("Reloading"):Connect(function()
	if reloading() and not reloadActive then
		reloadActive = true
		reloadStart = time()
		reloadDuration = GunneryConfig.GetReloadTime(player:GetAttribute("ReloadLevel") or 0)
		nextMarker = 1
		firing = false
	end
end)

local function onMarker(name: string)
	local snd = GunReload.MARKER_SOUNDS[name]
	if snd then sound(snd) end
	if name == "Ready" then
		-- the new drum is locked: server refills and re-enables firing
		ReloadGun:FireServer("Commit")
	end
end

-- plays the reload's sounds and tells the server when the drum is in
local function stepReload(): number?
	local dbg = debugReloadT()
	if dbg and not reloadActive then return dbg / GunReload.REF_DURATION end
	if not reloadActive then return nil end
	local t = reloadT()
	local markers = GunReload.MARKERS
	while nextMarker <= #markers and markers[nextMarker].t <= t do
		onMarker(markers[nextMarker].name)
		nextMarker += 1
	end
	if t >= GunReload.REF_DURATION then
		reloadActive = false
		return nil
	end
	return t / GunReload.REF_DURATION
end

-- The gun trails your turns and moves with your stride and breath. Looks only: the shot follows the camera.
local function carry(camera: CFrame, humanoid: Humanoid?, dt: number, now: number): CFrame
	local pitch, yaw = (lastView or camera):ToObjectSpace(camera):ToOrientation()
	lastView = camera
	local rate = Vector2.new(pitch, yaw) / math.max(dt, 1 / 240)
	turn = turn:Lerp(if rate.Magnitude > 4 then rate.Unit * 4 else rate, 1 - math.exp(-14 * dt))
	local root = humanoid and humanoid.RootPart
	local speed = if root and (humanoid :: Humanoid).FloorMaterial ~= Enum.Material.Air
		then math.min((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude, 20) else 0
	stride = (stride + speed * dt * 0.63) % (2 * math.pi)
	gait += (speed / 20 - gait) * (1 - math.exp(-10 * dt))
	local scale = if GuiService.ReducedMotionEnabled then 0.15 else 1
	local walk = math.sin(stride) * gait
	local lift = 0.009 * math.sin(now * 1.9) + 0.023 * math.sin(2 * stride - 0.6) * gait
	return CFrame.new(Vector3.new(walk * 0.03, lift, 0) * scale)
		* CFrame.Angles(-turn.X * 0.006 * scale, -turn.Y * 0.007 * scale, (walk * 0.014 - turn.Y * 0.008) * scale)
end

local function playMuzzleEffects()
	local e = equipped
	if not e then return end
	if e.flash then e.flash:Emit(6) end
	if e.smoke then e.smoke:Emit(4) end
	if e.sparks then e.sparks:Emit(8) end
	local light = e.flashLight
	if light then
		light.Brightness = 7
		task.delay(0.05, function() light.Brightness = 0 end)
	end
	sound("FireSound")
	recoilPitch = math.min(recoilPitch + RECOIL_CAMERA_PITCH, RECOIL_CAMERA_PITCH * 3)
	shotTime = os.clock()
	shots += 1
end

-- ===== per-frame: after the camera, before render =====
local hiddenForDrop = false -- ammo UI hidden by the capsule drop, shown again once landed
local function onRender()
	local e = equipped
	local camera = Workspace.CurrentCamera
	if not (e and camera) then return end
	-- during the capsule drop the cutscene owns the camera: keep the gun and arms out of shot
	if player:GetAttribute("Dropping") then
		gunGui.Enabled = false
		hiddenForDrop = true
		e.view.model.Parent = nil
		lastView = nil
		for _, p in e.gunParts do p.LocalTransparencyModifier = 1 end
		return
	end
	if hiddenForDrop then
		hiddenForDrop = false
		gunGui.Enabled = true
	end
	local now = os.clock()
	local dt = math.clamp(now - lastClock, 0, 0.1)
	lastClock = now
	local view = camera.CFrame * carry(camera.CFrame, e.humanoid, dt, now) * VIEW_OFFSET

	-- camera recoil kick: an additive offset the camera module overwrites next
	-- frame, so it recovers on its own as recoilPitch decays
	recoilPitch = math.max(0, recoilPitch - RECOIL_CAMERA_RECOVER * dt)
	if recoilPitch > 0 then
		local kick = CFrame.Angles(recoilPitch, 0, 0)
		view = camera.CFrame * kick * camera.CFrame:ToObjectSpace(view)
		camera.CFrame *= kick
	end

	local frame = GunView.frame(now - shotTime, shots, stepReload())
	e.view.pose(view, frame)
	e.view.model.Parent = camera
	e.grip.C0 = e.upperTorso.CFrame:ToObjectSpace(view * GunView.sample("Gun", frame))
	-- the drum's track is in the gun's frame; its joint sits at the drum
	local seat = e.grip.C1:Inverse() * e.drumC0
	e.drum.C0 = e.drumC0 * seat:Inverse() * GunView.sample("Drum", frame) * seat
	for _, p in e.gunParts do p.LocalTransparencyModifier = 0 end
	if GunView.drumHidden(frame) then
		for _, p in e.drumParts do p.LocalTransparencyModifier = 1 end
	end
end

-- ===== firing =====
local nextFireTime = 0
local function tryFireOnce()
	local camera = Workspace.CurrentCamera
	if not (camera and equipped) or reloading() then return end
	if ammo() <= 0 then
		sound("EmptySound")
		ReloadGun:FireServer()
		return
	end
	playMuzzleEffects()
	FireGun:FireServer(camera.CFrame.LookVector)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not equipped or not isAiming() then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		firing = true
	elseif input.KeyCode == Enum.KeyCode.R then
		doReload()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then firing = false end
end)
RunService.Heartbeat:Connect(function()
	if not firing or not equipped or not isAiming() then return end
	local now = time()
	if now >= nextFireTime then
		nextFireTime = now + GunneryConfig.GetFireCooldown(player:GetAttribute("FireRateLevel") or 0)
		tryFireOnce()
	end
end)

-- other players' muzzle flashes (their gun FX run on every client)
TracerShot.OnClientEvent:Connect(function(shooter: Player)
	if shooter == player then return end
	local c = shooter and shooter.Character
	local tool = c and c:FindFirstChild(TOOL_NAME)
	local m = tool and tool:FindFirstChild("Muzzle", true)
	if m then
		for _, fx in m:GetChildren() do
			if fx:IsA("ParticleEmitter") and (fx.Name == "Flash" or fx.Name == "PlasmaSparks") then fx:Emit(6) end
		end
	end
end)

-- ===== equip / unequip =====
local RENDER_NAME = "PlasmaMG_FPS"

local function onEquip(tool: Tool, character: Model)
	local root = tool:WaitForChild(GunRig.ROOT, 5)
	local upperTorso = character:WaitForChild("UpperTorso", 5)
	if not (root and root:IsA("BasePart") and upperTorso and upperTorso:IsA("BasePart")) then return end
	root:WaitForChild(GunRig.GRIP, 5) -- server joins the gun to UpperTorso on equip
	if tool.Parent ~= character then return end
	local grip, drum = root:FindFirstChild(GunRig.GRIP), root:WaitForChild("AmmoBox", 5)
	if not (grip and grip:IsA("Motor6D") and drum and drum:IsA("Motor6D")) then return end
	local muzzle = tool:FindFirstChild("Muzzle", true) :: Attachment
	tintMuzzle(muzzle)
	local gunParts, drumParts = {}, {}
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(gunParts, d)
			if d.Name:find("^AmmoBox_") then table.insert(drumParts, d) end
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = FPS_CAMERA_OFFSET
	end
	equipped = {
		tool = tool,
		grip = grip,
		drum = drum,
		drumC0 = drum.C0,
		drumParts = drumParts,
		root = root,
		upperTorso = upperTorso,
		muzzle = muzzle,
		flash = muzzle:FindFirstChild("Flash") :: ParticleEmitter?,
		smoke = muzzle:FindFirstChild("Smoke") :: ParticleEmitter?,
		sparks = muzzle:FindFirstChild("PlasmaSparks") :: ParticleEmitter?,
		flashLight = muzzle:FindFirstChild("FlashLight") :: PointLight?,
		gunParts = gunParts,
		humanoid = humanoid,
		view = GunView.build(RS.GunneryAssets:WaitForChild("TidelineArms") :: Model),
	}
	gunGui.Enabled = true
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, onRender)
end

local function onUnequip()
	RunService:UnbindFromRenderStep(RENDER_NAME)
	local e = equipped
	reloadActive = false
	if e then
		e.view.destroy()
		if e.humanoid and e.humanoid.Parent then e.humanoid.CameraOffset = Vector3.zero end
	end
	equipped = nil
	firing = false
	gunGui.Enabled = false
end

local function onCharacterAdded(character: Model)
	onUnequip()
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child.Name == TOOL_NAME then task.spawn(onEquip, child, character) end
	end)
	character.ChildRemoved:Connect(function(child)
		if equipped and child == equipped.tool then onUnequip() end
	end)
	local existing = character:FindFirstChild(TOOL_NAME)
	if existing and existing:IsA("Tool") then task.spawn(onEquip, existing, character) end
end
if player.Character then onCharacterAdded(player.Character) end
player.CharacterAdded:Connect(onCharacterAdded)
