--!strict
-- GunClient — first-person (R15) controller for the Plasma Machine Gun.
--
--  * Locked first-person camera; the player walks freely.
--  * Roblox hides the whole character in first person. Every frame, right after
--    the camera updates, the R15 arms (Upper/Lower arm + hand, both sides) and
--    the gun are forced visible again; head, torso and legs stay hidden.
--  * The gun is jointed to UpperTorso (GunGrip Motor6D, built by the server via
--    GunRig). Locally, GunGrip.C0 is re-aimed to the camera each frame (plus
--    sway / recoil / reload tilt) so the gun stays steady in view.
--  * Hands: a two-bone solver (GunRig.solveArm, run in PreSimulation) pins both
--    R15 hands to the grip attachments every frame. Other players' holds are
--    posed by GunHold.client.
--  * Humanoid.CameraOffset pushes the eye forward of the shoulders so the upper
--    arms sit at the screen edges instead of filling the bottom of the view.
--  * Fire: muzzle flash/sparks/light + belt feed + recoil locally; the server
--    owns ammo, cooldown, projectile and damage.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local GunneryConfig = require(RS:WaitForChild("GunneryConfig"))
local GunRig = require(RS:WaitForChild("GunRig"))
local GunReload = require(RS:WaitForChild("GunReload"))
local state = RS:WaitForChild("GameState")
local Remotes = RS:WaitForChild("Remotes")
local FireGun = Remotes:WaitForChild("FireGun") :: RemoteEvent
local ReloadGun = Remotes:WaitForChild("ReloadGun") :: RemoteEvent
local TracerShot = Remotes:WaitForChild("TracerShot") :: RemoteEvent

local TOOL_NAME = "PlasmaMG"
local ARM_PARTS = { "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand" }

player.CameraMode = Enum.CameraMode.LockFirstPerson

-- ===== tuning =====
-- gun pivot (bore line above the pistol grip) in camera space: low and forward,
-- so the R15 arms reach forward/down to it (upper arms stay below the view)
-- and virtual shoulders absorb any extra reach at steep camera angles
local GUN_CAM_OFFSET = CFrame.new(0.34, -0.48, -0.70) * CFrame.Angles(math.rad(1.5), math.rad(2), 0)
local FPS_CAMERA_OFFSET = Vector3.new(0, 0, -0.8) -- eye forward of the shoulders (HRP space)
-- blocky R15 arms are ~1 stud thick and fill the screen this close to the eye:
-- locally slim their width/depth while the gun is out (joints are unaffected,
-- other players still see the normal arms)
local ARM_THIN = 0.42
-- elbow pole directions in UpperTorso space: down, outward, a little back
local RIGHT_POLE = Vector3.new(0.38, -1, 0.12)
local LEFT_POLE = Vector3.new(-0.42, -1, 0.12)
-- chest turned right, like the held pose others see (GunRig.BLADE, 40), but less so the
-- left shoulder stays out of the camera: it brings the left hand under the barrel within
-- R15 arm reach. The upper arms are hidden in this view (they'd fill the bottom corners).
local FP_TURN = math.rad(30)
local FP_HIDDEN = { LeftUpperArm = true, RightUpperArm = true }
local SWAY_PER_PIXEL = 0.0022 -- radians of gun lag per pixel of mouse movement
local SWAY_MAX = math.rad(6)
local SWAY_RETURN = 10 -- per second
local BOB_AMOUNT = Vector2.new(0.035, 0.025)
local RECOIL_CAMERA_PITCH = math.rad(1.6)
local RECOIL_CAMERA_RECOVER = math.rad(12) -- rad/sec
-- ===== per-equip state =====
type Equipped = {
	tool: Tool,
	rig: GunRig.Rig,
	root: BasePart,
	upperTorso: BasePart,
	muzzle: Attachment,
	flash: ParticleEmitter?,
	smoke: ParticleEmitter?,
	sparks: ParticleEmitter?,
	flashLight: PointLight?,
	gunParts: { BasePart },
	humanoid: Humanoid?,
	rightArm: GunRig.Arm?,
	leftArm: GunRig.Arm?,
	rightAtt: Attachment?,
	leftAtt: Attachment?,
	waist: Instance?, -- Motor6D or AnimationConstraint (both have Transform)
	handsConn: RBXScriptConnection?,
	armSizes: { [BasePart]: Vector3 },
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

-- ===== belt visibility (an empty magazine has no belt left) =====
local function refreshBelt()
	local e = equipped
	if e and not reloadActive then GunRig.setBeltVisible(e.rig, ammo() > 0) end
end
player:GetAttributeChangedSignal("CurrentAmmo"):Connect(refreshBelt)

-- ===== motion state =====
local recoilPitch = 0 -- camera kick (radians), recovers over time
local shotTime = -math.huge
local elbowOpening = 0
local swayX, swayY = 0, 0 -- gun lag (radians)
local bobPhase = 0
local lastClock = os.clock()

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
	local e = equipped
	if name == "MagSwap" then
		-- the dumped box took the old belt (and any rounds left) with it
		if e then GunRig.setBeltVisible(e.rig, false) end
	elseif name == "MagIn" then
		if e then GunRig.setBeltVisible(e.rig, true) end
	elseif name == "Ready" then
		-- cover is shut: server refills and re-enables firing
		ReloadGun:FireServer("Commit")
	end
end

local function endReload()
	reloadActive = false
	local e = equipped
	if e then table.clear(e.rig.offsets) end
	refreshBelt()
end

player:GetAttributeChangedSignal("DebugReloadT"):Connect(function()
	local e = equipped
	if e and debugReloadT() == nil and not reloadActive then table.clear(e.rig.offsets) end
end)

-- advances the reload: part poses + markers; returns the whole-gun offset
local function stepReload(): CFrame
	local dbg = debugReloadT()
	if dbg and not reloadActive then
		local e = equipped
		if e then
			for _, name in { "FeedCover", "CoverButton", "AmmoBox", "AmmoBelt" } do
				e.rig.offsets[name] = GunReload.scaled(GunReload.sample((GunReload :: any)[name], dbg), e.rig.scale)
			end
		end
		return GunReload.sample(GunReload.GUN, dbg)
	end
	if not reloadActive then return CFrame.identity end
	local t = reloadT()
	local markers = GunReload.MARKERS
	while nextMarker <= #markers and markers[nextMarker].t <= t do
		onMarker(markers[nextMarker].name)
		nextMarker += 1
	end
	if t >= GunReload.REF_DURATION then
		endReload()
		return CFrame.identity
	end
	local e = equipped
	if e then
		local s = e.rig.scale
		for _, name in { "FeedCover", "CoverButton", "AmmoBox", "AmmoBelt" } do
			e.rig.offsets[name] = GunReload.scaled(GunReload.sample((GunReload :: any)[name], t), s)
		end
	end
	return GunReload.sample(GunReload.GUN, t)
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
	GunRig.cycleBelt(e.rig, GunneryConfig.GetFireCooldown(player:GetAttribute("FireRateLevel") or 0))
	recoilPitch = math.min(recoilPitch + RECOIL_CAMERA_PITCH, RECOIL_CAMERA_PITCH * 3)
	shotTime = os.clock()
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
		for _, p in e.gunParts do p.LocalTransparencyModifier = 1 end
		local ch = player.Character
		if ch then
			for _, n in ARM_PARTS do
				local p = ch:FindFirstChild(n)
				if p and p:IsA("BasePart") then p.LocalTransparencyModifier = 1 end
			end
		end
		return
	end
	if hiddenForDrop then
		hiddenForDrop = false
		gunGui.Enabled = true
	end
	local now = os.clock()
	local dt = math.clamp(now - lastClock, 0, 0.1)
	lastClock = now

	-- camera recoil kick: an additive offset the camera module overwrites next
	-- frame, so it recovers on its own as recoilPitch decays
	recoilPitch = math.max(0, recoilPitch - RECOIL_CAMERA_RECOVER * dt)
	if recoilPitch > 0 then
		camera.CFrame = camera.CFrame * CFrame.Angles(recoilPitch, 0, 0)
	end

	-- arms + gun visible in first person; the camera module hides the rest
	local character = player.Character
	if character then
		for _, n in ARM_PARTS do
			local p = character:FindFirstChild(n)
			if p and p:IsA("BasePart") then p.LocalTransparencyModifier = if FP_HIDDEN[n] then 1 else 0 end
		end
	end
	for _, p in e.gunParts do p.LocalTransparencyModifier = 0 end

	-- sway: lag behind mouse motion, spring back
	local delta = UserInputService:GetMouseDelta()
	swayX = math.clamp(swayX - delta.Y * SWAY_PER_PIXEL, -SWAY_MAX, SWAY_MAX)
	swayY = math.clamp(swayY - delta.X * SWAY_PER_PIXEL, -SWAY_MAX, SWAY_MAX)
	local k = math.exp(-SWAY_RETURN * dt)
	swayX *= k
	swayY *= k
	-- walk bob
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local speed = if hrp and hrp:IsA("BasePart") then Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude else 0
	local bobScale = math.clamp(speed / 16, 0, 1)
	bobPhase += dt * (4 + speed * 0.45)
	local bob = CFrame.new(math.sin(bobPhase) * BOB_AMOUNT.X * bobScale, -math.abs(math.cos(bobPhase)) * BOB_AMOUNT.Y * bobScale, 0)
	local sway = CFrame.Angles(swayX, swayY, swayY * 0.6)
	local recoil, kickFlex = GunRig.kick(now - shotTime)
	local breath, restFlex = GunRig.breathe(time())
	if reloadActive or debugReloadT() then
		breath, restFlex = CFrame.identity, 0
	end
	elbowOpening = kickFlex + restFlex

	local grip = e.rig.grip
	if grip then
		local goal = camera.CFrame * GUN_CAM_OFFSET * bob * sway * breath * stepReload() * recoil
		grip.C0 = e.upperTorso.CFrame:ToObjectSpace(goal)
	end
	GunRig.step(e.rig, dt)
end

-- Hands onto the gun. Runs in PreSimulation: R15 joints (Motor6D, or kinematic
-- AnimationConstraint with the avatar joint upgrade) take Transform during the
-- physics step, after the Animator, so a write here is the one that sticks.
-- Targets come from GunGrip.C0 (torso-relative), so hands and gun agree.
local function solveHands()
	local e = equipped
	if not e then return end
	local grip = e.rig.grip
	if not grip then return end
	if e.waist then
		(e.waist :: any).Transform = CFrame.Angles(0, -FP_TURN, 0)
	end
	local torsoCF = e.upperTorso.CFrame
	local rootCF = torsoCF * grip.C0 * grip.C1:Inverse()
	if e.rightArm and e.rightAtt then
		GunRig.solveArm(e.rightArm, rootCF * e.rightAtt.CFrame, torsoCF:VectorToWorldSpace(RIGHT_POLE + Vector3.xAxis * elbowOpening), true)
	end
	if e.leftArm and e.leftAtt then
		local leftGoal = rootCF * e.leftAtt.CFrame
		if reloadActive or debugReloadT() then
			local rig, leftAtt = e.rig, e.leftAtt
			local motors, base = rig.motors, rig.baseC0
			leftGoal = GunReload.sampleHand(reloadT(), function(anchor: string): CFrame
				if anchor == "button" and motors.CoverButton then
					return rootCF * motors.CoverButton.C0
				elseif anchor == "boxSeat" and base.AmmoBox then
					return rootCF * base.AmmoBox
				elseif (anchor == "box" or anchor == "belt") and motors.AmmoBox then
					local box = motors.AmmoBox
					if anchor == "box" then return rootCF * box.C0 end
					local belt = motors.AmmoBelt
					if belt then return rootCF * box.C0 * box.C1:Inverse() * belt.C0 end
					return rootCF * box.C0
				end
				return rootCF * leftAtt.CFrame
			end)
		end
		GunRig.solveArm(e.leftArm, leftGoal, torsoCF:VectorToWorldSpace(LEFT_POLE - Vector3.xAxis * elbowOpening), true)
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
	local rig = GunRig.bind(tool)
	local muzzle = tool:FindFirstChild("Muzzle", true) :: Attachment
	tintMuzzle(muzzle)
	local gunParts = {}
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then table.insert(gunParts, d) end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = FPS_CAMERA_OFFSET
	end
	local armSizes: { [BasePart]: Vector3 } = {}
	for _, n in ARM_PARTS do
		local p = character:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			armSizes[p] = p.Size
			p.Size = Vector3.new(p.Size.X * ARM_THIN, p.Size.Y, p.Size.Z * ARM_THIN)
		end
	end
	local rightAtt = root:FindFirstChild("RightGripAtt")
	local leftAtt = root:FindFirstChild("LeftGripAtt")
	equipped = {
		tool = tool,
		rig = rig,
		root = root,
		upperTorso = upperTorso,
		muzzle = muzzle,
		flash = muzzle:FindFirstChild("Flash") :: ParticleEmitter?,
		smoke = muzzle:FindFirstChild("Smoke") :: ParticleEmitter?,
		sparks = muzzle:FindFirstChild("PlasmaSparks") :: ParticleEmitter?,
		flashLight = muzzle:FindFirstChild("FlashLight") :: PointLight?,
		gunParts = gunParts,
		humanoid = humanoid,
		rightArm = GunRig.getArm(character, "Right"),
		leftArm = GunRig.getArm(character, "Left"),
		rightAtt = if rightAtt and rightAtt:IsA("Attachment") then rightAtt else nil,
		leftAtt = if leftAtt and leftAtt:IsA("Attachment") then leftAtt else nil,
		waist = upperTorso:FindFirstChild("Waist"),
		handsConn = RunService.PreSimulation:Connect(solveHands),
		armSizes = armSizes,
	}
	refreshBelt()
	gunGui.Enabled = true
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, onRender)
end

local function onUnequip()
	RunService:UnbindFromRenderStep(RENDER_NAME)
	local e = equipped
	if reloadActive then endReload() end
	if e then
		if e.handsConn then e.handsConn:Disconnect() end
		for part, size in e.armSizes do
			if part.Parent then part.Size = size end
		end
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
