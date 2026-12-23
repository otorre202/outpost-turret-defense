--!strict
-- GunClient — first-person (R15) controller for the Plasma Machine Gun.
--
--  * Locked first-person camera; the player walks freely.
--  * You see copies of the soldier's arms and of the gun (Shared.GunView), placed from the camera. The gun on your
--    body is hidden on your own screen: it moves with physics and shakes against the view when you walk.
--    Other players see your character hold the gun, posed by GunHold.client.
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
local Marker = require(RS.Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local UIHelpers = require(RS:WaitForChild("UIHelpers"))
local state = RS:WaitForChild("GameState")
local Remotes = RS:WaitForChild("Remotes")
local FireGun = Remotes:WaitForChild("FireGun") :: RemoteEvent
local ReloadGun = Remotes:WaitForChild("ReloadGun") :: RemoteEvent
local TracerShot = Remotes:WaitForChild("TracerShot") :: RemoteEvent

local TOOL_NAME = "PlasmaMG"

player.CameraMode = Enum.CameraMode.LockFirstPerson

-- ===== tuning =====
-- the whole view, gun and arms, in front of the camera
local VIEW_OFFSET = CFrame.new(0.26, -0.325, -0.23) -- low and to the side: enemies on the right stay in view
local FPS_CAMERA_OFFSET = Vector3.new(0, 0, -0.8) -- eye forward of the shoulders (HRP space)
local RECOIL_CAMERA_PITCH = math.rad(1.6)
local RECOIL_CAMERA_RECOVER = math.rad(12) -- rad/sec
-- running: the gun comes down across the chest. sliding: canted in, one-handed look
local RUN_POSE = CFrame.new(-0.1, -0.16, 0.06) * CFrame.Angles(math.rad(-16), math.rad(34), math.rad(12))
local SLIDE_POSE = CFrame.new(-0.05, -0.02, 0.03) * CFrame.Angles(math.rad(2), 0, math.rad(17))
local UP_ENOUGH = 0.3 -- how far down the gun may still be when it fires
-- ===== per-equip state =====
type Equipped = {
	tool: Tool,
	root: BasePart,
	flash: ParticleEmitter?,
	smoke: ParticleEmitter?,
	sparks: ParticleEmitter?,
	flashLight: PointLight?,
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
-- a dot and four ticks around it
for i, tick in { Vector2.zero, Vector2.new(0, -9), Vector2.new(0, 9), Vector2.new(-9, 0), Vector2.new(9, 0) } do
	local l = Instance.new("Frame")
	l.BackgroundColor3 = Color3.new(1, 1, 1)
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = if i == 1 then UDim2.fromOffset(2, 2) elseif tick.X == 0 then UDim2.fromOffset(2, 7) else UDim2.fromOffset(7, 2)
	l.Position = UDim2.new(0.5, tick.X, 0.5, tick.Y)
	l.Parent = crosshair
end

-- The drum as a ring of light on the visor: it empties with the shots and fills again while it reloads.
local DISPLAY = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local BODY = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.SemiBold)
local FRIENDLY, HEAT = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local DARK, PALE, MUTED = Color3.fromRGB(8, 17, 29), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 195, 210)

local float = Instance.new("Frame") -- drifts behind your head like the rest of the HUD (Outpost/Visor)
float.Name, float.Size, float.BackgroundTransparency, float.Parent = "Float", UDim2.fromScale(1, 1), 1, gunGui
local ammoPlate = Instance.new("Frame")
ammoPlate.Name, ammoPlate.Size, ammoPlate.BackgroundTransparency, ammoPlate.Rotation = "Weapon", UDim2.fromOffset(112, 128), 1, -2.5
ammoPlate.AnchorPoint, ammoPlate.Position = Vector2.new(1, 1), UDim2.new(1, -34, 1, -30)
ammoPlate.Parent = float
local function plateText(name: string, text: string, font: Font, size: number, color: Color3, y: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.Text, t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency = name, text, font, size, color, 1
	t.TextStrokeColor3, t.TextStrokeTransparency = DARK, 0.65 -- readable against snow and sun
	t.AutomaticSize, t.AnchorPoint, t.Position, t.Parent = Enum.AutomaticSize.XY, Vector2.one / 2, UDim2.new(0.5, 0, 0, y), ammoPlate
	return t
end
local plateScale = Instance.new("UIScale")
plateScale.Parent = ammoPlate
local function fitPlate()
	plateScale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
end
(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fitPlate)
fitPlate()
local disc = Instance.new("Frame") -- a shade behind the numbers: the gun's stock passes under them
disc.Size, disc.Position, disc.AnchorPoint, disc.BackgroundColor3, disc.BackgroundTransparency, disc.ZIndex = UDim2.fromOffset(106, 106), UDim2.fromOffset(56, 54), Vector2.one / 2, DARK, 0.62, 0
local discCorner = Instance.new("UICorner")
discCorner.CornerRadius, discCorner.Parent, disc.Parent = UDim.new(1, 0), disc, ammoPlate
local TICKS = 30
local ring: { Frame } = {}
for i = 1, TICKS do -- from the bottom left round to the bottom right, open underneath
	local a = math.rad(-140 + 280 * (i - 0.5) / TICKS)
	local tick = Instance.new("Frame")
	tick.Size, tick.AnchorPoint, tick.BorderSizePixel, tick.Rotation = UDim2.fromOffset(3, 10), Vector2.one / 2, 0, math.deg(a)
	tick.Position, tick.Parent = UDim2.fromOffset(56 + 48 * math.sin(a), 54 - 48 * math.cos(a)), ammoPlate
	ring[i] = tick
end
local function fillRing(share: number, color: Color3)
	for i, tick in ring do
		local lit = i <= math.ceil(share * TICKS - 1e-3)
		tick.BackgroundColor3, tick.BackgroundTransparency = if lit then color else MUTED, if lit then 0.12 else 0.78
	end
end
local ammoLabel = plateText("Ammo", "50", DISPLAY, 36, PALE, 50)
local maxLabel = plateText("Max", "/ 50", BODY, 14, MUTED, 76)
plateText("Gun", "TC-16", BODY, 13, MUTED, 116)

-- A visible Modal button is Roblox's supported way to free the mouse in
-- LockFirstPerson: shown in the drop film, while paused and at a mortar. Aboard the mouse
-- looks around as it does on the beach; every menu there frees it with its own Modal scrim.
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
local lowButton: TextButton? = nil
local firing = false

local function isAiming(): boolean
	return player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Mortar") and not state:GetAttribute("Paused")
end

local function ammo(): number return (player:GetAttribute("CurrentAmmo") :: number?) or 0 end
local function maxAmmo(): number return (player:GetAttribute("MaxAmmo") :: number?) or 0 end
local function reloading(): boolean return player:GetAttribute("Reloading") == true end

local filling = false
local updateAmmoLabel: () -> ()
function updateAmmoLabel()
	local low = ammo() <= maxAmmo() * 0.2
	ammoLabel.Text = tostring(ammo())
	ammoLabel.TextColor3 = if low then HEAT else PALE
	maxLabel.Text = if reloading() then "RELOADING" elseif low then (if UserInputService.TouchEnabled then "RELOAD" else "RELOAD  R") else "/ " .. maxAmmo()
	maxLabel.TextColor3 = if reloading() or low then HEAT else MUTED
	if not reloading() then
		fillRing(math.clamp(ammo() / math.max(1, maxAmmo()), 0, 1), if low then HEAT else FRIENDLY)
	elseif not filling then
		filling = true
		task.spawn(function()
			local from, long = os.clock(), GunneryConfig.GetReloadTime((player:GetAttribute("ReloadLevel") :: number?) or 0)
			while reloading() do
				fillRing(math.min(1, (os.clock() - from) / long), HEAT)
				task.wait()
			end
			filling = false
			updateAmmoLabel()
		end)
	end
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
	local function thumbButton(name: string, icon: string, color: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor, b.BackgroundColor3, b.BackgroundTransparency = name, "", true, DARK, 0.35
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(1, 0), b
		local rim = Instance.new("UIStroke")
		rim.Color, rim.Thickness, rim.Transparency, rim.Parent = color, 2, 0.15, b
		local glyph = UIHelpers.icon(icon, 30, b, true)
		glyph.TextColor3, glyph.AnchorPoint, glyph.Position = color, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		b.Parent = gunGui
		return b
	end
	local fb = thumbButton("FireButton", "crosshairs", HEAT)
	fb.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and isAiming() then firing = true end
	end)
	fb.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then firing = false end
	end)
	fireButton = fb
	local rb = thumbButton("ReloadButton", "arrow-rotate-right", FRIENDLY)
	rb.Size = UDim2.fromOffset(56, 56)
	rb.Activated:Connect(doReload)
	reloadButton = rb
	local lb = thumbButton("LowButton", "person-crouching", FRIENDLY) -- crouch, or slide out of a run
	lb.Size = UDim2.fromOffset(56, 56)
	lb.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then player:SetAttribute("LowAsked", os.clock()) end
	end)
	lowButton = lb
	-- TouchLayout.client puts them, and the ammo plate, in their places
end

local function applyInputMode()
	local aiming = isAiming()
	local armed = aiming and not player:GetAttribute("Placing") -- placing a turret keeps the camera but not the trigger
	unlockButton.Visible = not aiming and (player:GetAttribute("Aboard") == false or player:GetAttribute("Dropping") == true)
	crosshair.Visible = aiming
	ammoPlate.Visible = player:GetAttribute("Aboard") == false and not player:GetAttribute("Placing") and not player:GetAttribute("Mortar")
	if fireButton then fireButton.Visible = armed end
	if reloadButton then reloadButton.Visible = armed end
	if lowButton then lowButton.Visible = armed end
	if not armed then firing = false end
end
for _, name in { "Aboard", "Dropping", "Placing", "Mortar" } do
	player:GetAttributeChangedSignal(name):Connect(applyInputMode)
end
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
local lowered, canted = 0, 0 -- how far into RUN_POSE and SLIDE_POSE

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
		then math.min((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude, 24) else 0
	local pace = player:GetAttribute("Pace")
	lowered += ((if pace == "run" and not reloadActive then 1 else 0) - lowered) * (1 - math.exp(-(if pace == "run" then 9 else 15) * dt))
	canted += ((if pace == "slide" then 1 else 0) - canted) * (1 - math.exp(-14 * dt))
	if pace == "slide" then speed = 0 end
	stride = (stride + speed * dt * 0.63) % (2 * math.pi)
	gait += (speed / 20 - gait) * (1 - math.exp(-10 * dt))
	local scale = if GuiService.ReducedMotionEnabled then 0.15 else 1
	local walk = math.sin(stride) * gait * (1 + 1.3 * lowered)
	local lift = 0.009 * math.sin(now * 1.9) + 0.023 * math.sin(2 * stride - 0.6) * gait
	return CFrame.identity:Lerp(RUN_POSE, lowered) * CFrame.identity:Lerp(SLIDE_POSE, canted) * CFrame.new(Vector3.new(walk * 0.03, lift, 0) * scale)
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
	-- in the capsule drop and over a mortar the camera isn't your eyes: keep the gun and arms out of shot
	if player:GetAttribute("Dropping") or player:GetAttribute("Mortar") then
		gunGui.Enabled = false
		hiddenForDrop = true
		e.view.model.Parent = nil
		lastView = nil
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
	if gameProcessed or not equipped or not isAiming() or player:GetAttribute("Placing") then return end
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
	local pulled = firing and equipped ~= nil and isAiming() and not player:GetAttribute("Reviving") -- not with your hands full
	if (player:GetAttribute("Trigger") == true) ~= pulled then player:SetAttribute("Trigger", pulled) end
	if not pulled or lowered > UP_ENOUGH then return end -- it ends a run (Movement); the gun has to come up first
	local now = time()
	if now >= nextFireTime then
		nextFireTime = now + GunneryConfig.GetFireCooldown(player:GetAttribute("FireRateLevel") or 0)
		tryFireOnce()
	end
end)

-- other players' muzzle flashes (their gun FX run on every client)
TracerShot.OnClientEvent:Connect(function(shooter: Player)
	if shooter == player or typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then return end -- turrets fire too (Turret.client)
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
	if not (root and root:IsA("BasePart")) or tool.Parent ~= character then return end
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
	end
	local assets = RS.GunneryAssets
	local view = GunView.build(assets:WaitForChild("TidelineArms") :: Model, assets:WaitForChild(TOOL_NAME))
	local muzzle = view.muzzle
	tintMuzzle(muzzle)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = FPS_CAMERA_OFFSET
	end
	equipped = {
		tool = tool,
		root = root,
		flash = muzzle:FindFirstChild("Flash") :: ParticleEmitter?,
		smoke = muzzle:FindFirstChild("Smoke") :: ParticleEmitter?,
		sparks = muzzle:FindFirstChild("PlasmaSparks") :: ParticleEmitter?,
		flashLight = muzzle:FindFirstChild("FlashLight") :: PointLight?,
		humanoid = humanoid,
		view = view,
	}
	gunGui.Enabled = true
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, onRender) -- after Movement has moved the camera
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
