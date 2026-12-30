--!strict
-- GunClient — first-person (R15) controller for whichever gun is in your hands (Arsenal; the server says which).
--
--  * Locked first-person camera; the player walks freely. X looks over your soldier's shoulder instead, Z over the other one
--    (CameraRules; the switches Third, Left and Close in the save): the camera script still thinks it is first person, this only moves
--    the picture, shows your body and aims the shot at what the crosshair is on. GunHold poses the soldier then.
--    Local player attribute Shoulder: how far the picture is from your eyes, in the camera's space; nil in first person.
--  * You see copies of the soldier's arms and of the gun (Shared.GunView), placed from the camera. The gun on your
--    body is hidden on your own screen: it moves with physics and shakes against the view when you walk.
--    Other players see your character hold the gun, posed by GunHold.client.
--  * Humanoid.CameraOffset pushes the eye forward of the shoulders.
--  * Fire: muzzle flash/sparks/light and the gun's own motion locally; the server ammo, cooldown, spread, projectile and
--    damage. The crosshair opens by the same rule the server rolls the shot with (SpreadRules).
--  * Right mouse aims; 1, 2 and 3 take the gun, the pistol and the launcher. One of the first two can be the sword: the trigger swings it (Outpost/Blade).
--  * The local attribute Throwing: a grenade is in your left hand (Outpost/Grenades), so the gun waits beside it. Knifing (the server's):
--    the camera is Outpost/Takedown's.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")

local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local GunRig = require(RS:WaitForChild("GunRig"))
local GunReload = require(RS:WaitForChild("GunReload"))
local GunView = require(RS:WaitForChild("Shared"):WaitForChild("GunView"))
local KitView = require(RS.Shared:WaitForChild("KitView"))
local Looks = require(RS.Shared:WaitForChild("Looks"))
local UnlockRules = require(RS.Shared:WaitForChild("Rules"):WaitForChild("UnlockRules"))
local ArmorRules, SuitKit = require(RS.Shared.Rules:WaitForChild("ArmorRules")), require(RS.Shared:WaitForChild("SuitKit"))
local MoveInput = require(script.Parent:WaitForChild("Outpost"):WaitForChild("MoveInput"))
local Net = require(RS.Shared:WaitForChild("Net"))
local Fonts = require(RS.Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Arsenal = require(RS.Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local SpreadRules = require(RS.Shared:WaitForChild("Rules"):WaitForChild("SpreadRules"))
local GunRules = require(RS.Shared.Rules:WaitForChild("GunRules"))
local ReloadTakes = require(RS.Shared.Rules:WaitForChild("ReloadTakes"))
local PadRules = require(RS.Shared.Rules:WaitForChild("PadRules"))
local MoveRules = require(RS.Shared.Rules:WaitForChild("MoveRules"))
local CameraRules = require(RS.Shared.Rules:WaitForChild("CameraRules"))
local Shots = require(RS.Shared:WaitForChild("Shots"))
local SoundRecipes = require(script.Parent:WaitForChild("Outpost"):WaitForChild("SoundRecipes"))
local GunSound = require(script.Parent.Outpost:WaitForChild("GunSound"))
local Muzzle = require(script.Parent:WaitForChild("Outpost"):WaitForChild("Muzzle"))
local Blade = require(script.Parent.Outpost:WaitForChild("Blade"))
local AmmoPanel = require(script.Parent:WaitForChild("Outpost"):WaitForChild("AmmoPanel"))
local UIHelpers = require(RS:WaitForChild("UIHelpers"))
local Remotes = RS:WaitForChild("Remotes")
local FireGun = Remotes:WaitForChild("FireGun") :: RemoteEvent
local ReloadGun = Remotes:WaitForChild("ReloadGun") :: RemoteEvent
local TracerShot = Remotes:WaitForChild("TracerShot") :: RemoteEvent

local TOOL_NAME = "PlasmaMG"

player.CameraMode = Enum.CameraMode.LockFirstPerson

-- ===== tuning =====
local FPS_CAMERA_OFFSET = Vector3.new(0, 0, -0.8) -- eye forward of the shoulders (HRP space)
local RECOIL_CAMERA_PITCH = math.rad(0.4) -- for a kick of 1: plasma hardly has any (owner, 2026-12-23)
local RECOIL_CAMERA_RECOVER = math.rad(5) -- rad/sec
local CABIN_DIM = 0.38 -- how much darker the gun's lights are on the ship
local DRAW = 0.38 -- seconds for the next gun to come up
-- running: the gun comes down across the chest. sliding: canted in, one-handed look
local RUN_POSE = CFrame.new(-0.1, -0.16, 0.06) * CFrame.Angles(math.rad(-16), math.rad(34), math.rad(12))
local DASH_POSE = CFrame.new(-0.05, -0.02, 0.03) * CFrame.Angles(math.rad(2), 0, math.rad(17))
local THROW_POSE = CFrame.new(0.13, -0.17, 0.05) * CFrame.Angles(math.rad(-14), math.rad(-9), math.rad(-15)) -- one-handed, out of the way
local UP_ENOUGH = 0.3 -- how far down the gun may still be when it fires
-- ===== per-equip state =====
type Equipped = {
	tool: Tool,
	root: BasePart,
	humanoid: Humanoid?,
	view: GunView.View,
}
local equipped: Equipped? = nil
local gunId, gun = Arsenal.START.Primary, Arsenal.GUNS[Arsenal.START.Primary]
local sighting, aim = false, 0 -- the button is held; how far the gun is up to your eye, 0 to 1
local drawing = 0 -- 1: the gun has just been taken and is still down; 0: up
local bloom = SpreadRules.new()

local function sound(name: string)
	local e = equipped
	local s = e and e.root:FindFirstChild(name)
	if s and s:IsA("Sound") then
		pcall(function() SoundService:PlayLocalSound(s) end)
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
-- a dot and four ticks around it, as far out as the shot may stray
local hairs: { [Vector2]: Frame } = {}
for i, way in { Vector2.zero, Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } do
	local l = Instance.new("Frame")
	l.BackgroundColor3 = Color3.new(1, 1, 1)
	l.BorderSizePixel = 0
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = if i == 1 then UDim2.fromOffset(2, 2) elseif way.X == 0 then UDim2.fromOffset(2, 7) else UDim2.fromOffset(7, 2)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Parent = crosshair
	hairs[way] = l
end
-- the light in a sight that has a lens: small, round, and bright on sand and sky alike
local lens = Instance.new("Frame")
lens.Name, lens.AnchorPoint, lens.Position, lens.BorderSizePixel, lens.BackgroundTransparency, lens.Parent = "Lens", Vector2.one / 2, UDim2.fromScale(0.5, 0.5), 0, 1, crosshair
local lensRound, lensRing, lensGlow = Instance.new("UICorner"), Instance.new("UIStroke"), Instance.new("UIShadow")
lensRound.CornerRadius, lensRound.Parent = UDim.new(1, 0), lens
lens.BackgroundColor3 = Color3.fromRGB(190, 250, 255)
lensRing.Color, lensRing.Thickness, lensRing.Transparency, lensRing.Parent = Color3.fromRGB(0, 120, 160), 1, 1, lens
lensGlow.Color, lensGlow.Transparency, lensGlow.BlurRadius, lensGlow.Offset, lensGlow.Spread, lensGlow.Parent = Color3.fromRGB(70, 225, 255), 1, UDim.new(0, 8), UDim2.new(), UDim2.fromOffset(3, 3), lens
local CLEAR, STOPPED = Color3.new(1, 1, 1), Color3.fromRGB(255, 175, 80)
-- body: over the shoulder there are no sights to look through. blocked: something is in the way of the gun.
local function openCrosshair(cone: number, camera: Camera, body: boolean, blocked: boolean)
	local color = if blocked then STOPPED else CLEAR
	for _, l in hairs do l.BackgroundColor3 = color end
	local far = math.tan(math.rad(cone)) / math.tan(math.rad(camera.FieldOfView / 2)) * camera.ViewportSize.Y / 2
	for way, l in hairs do
		if way ~= Vector2.zero then
			local at = way * (far + 6)
			l.Position = UDim2.new(0.5, at.X, 0.5, at.Y)
			l.BackgroundTransparency = if body then 0 else math.clamp(aim * 1.6 - 0.4, 0, 1) -- on the sights the dot is enough
		end
	end
	local lit = if gun.hold and gun.hold.dot and not body then math.clamp((aim - 0.7) / 0.25, 0, 1) else 0
	local wide = math.max(6, math.round(camera.ViewportSize.Y * 0.0095))
	lens.Size = UDim2.fromOffset(wide, wide)
	lens.BackgroundTransparency, lensRing.Transparency, lensGlow.Transparency = 1 - lit, 1 - 0.6 * lit, 1 - 0.75 * lit
	hairs[Vector2.zero].BackgroundTransparency = lit
end

local FRIENDLY, HEAT, DARK = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60), Color3.fromRGB(8, 17, 29)
local float = Instance.new("Frame") -- drifts behind your head like the rest of the HUD (Outpost/Visor)
float.Name, float.Size, float.BackgroundTransparency, float.Parent = "Float", UDim2.fromScale(1, 1), 1, gunGui
local panel = AmmoPanel.new(float)
local function showBelt()
	local slots = {}
	for _, slot in Arsenal.SLOTS do slots[slot] = player:GetAttribute(slot) end
	panel.carry(slots, gunId)
	panel.gun(gunId)
end
for _, slot in Arsenal.SLOTS do player:GetAttributeChangedSignal(slot):Connect(showBelt) end
showBelt()
task.spawn(function() -- their paint, before the first one is drawn
	local kits = {}
	for _, it in Arsenal.GUNS do
		if it.kit then table.insert(kits, (RS :: any).Assets:WaitForChild(it.kit)) end
	end
	game:GetService("ContentProvider"):PreloadAsync(kits)
end)

-- A visible Modal button is Roblox's supported way to free the mouse in
-- LockFirstPerson: shown in the drop film, behind the menu and at a mortar. Aboard the mouse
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
local aimButton: TextButton? = nil
local swapButton: TextButton? = nil
local throwButtons: { TextButton } = {}
local firing = false

local function isAiming(): boolean
	return player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Mortar") and not player:GetAttribute("Menu") and not player:GetAttribute("Knifing")
end

local function ammo(): number return (player:GetAttribute("CurrentAmmo") :: number?) or 0 end
local function maxAmmo(): number return (player:GetAttribute("MaxAmmo") :: number?) or 0 end
local function reloading(): boolean return player:GetAttribute("Reloading") == true end

local filling = false
local updateAmmoLabel: () -> ()
function updateAmmoLabel()
	if not reloading() then
		local spare = player:GetAttribute("Spare") :: number?
		if spare then -- all the rockets you have; the pack is making the next one
			local all = ammo() + spare
			panel.count(all, GunRules.of(player, gunId, "Carry"), all == 0, "NEXT ONE SOON")
		else
			panel.count(ammo(), maxAmmo(), ammo() <= maxAmmo() * 0.2)
		end
	elseif not filling then
		filling = true
		task.spawn(function()
			local from, long = os.clock(), GunRules.of(player, gunId, "Reload")
			while reloading() do
				panel.loading(math.min(1, (os.clock() - from) / long))
				task.wait()
			end
			filling = false
			updateAmmoLabel()
		end)
	end
end
for _, a in { "CurrentAmmo", "MaxAmmo", "Reloading", "Spare" } do
	player:GetAttributeChangedSignal(a):Connect(updateAmmoLabel)
end
updateAmmoLabel()

local function doReload()
	if not equipped or reloading() or ammo() >= maxAmmo() or player:GetAttribute("Spare") == 0 then return end
	ReloadGun:FireServer()
end
player:GetAttributeChangedSignal("Spare"):Connect(function() -- a fresh rocket for an empty tube
	if ammo() == 0 and isAiming() then doReload() end
end)

local function take(slot: string)
	local id = player:GetAttribute(slot)
	if equipped and id and id ~= gunId then Net.fire("TakeGun", slot) end
end
local function takeNext()
	local mine = {}
	for _, slot in Arsenal.SLOTS do
		if player:GetAttribute(slot) then table.insert(mine, slot) end
	end
	for i, slot in mine do
		if player:GetAttribute(slot) == gunId then
			take(mine[i % #mine + 1])
			return
		end
	end
end

if UserInputService.TouchEnabled then
	local function thumbButton(name: string, icon: string, color: Color3): TextButton
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor, b.BackgroundColor3, b.BackgroundTransparency = name, "", true, DARK, 0.35
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(1, 0), b
		local rim = Instance.new("UIStroke")
		rim.Color, rim.Thickness, rim.Transparency, rim.ApplyStrokeMode, rim.Parent = color, 2, 0.15, Enum.ApplyStrokeMode.Border, b
		local glyph = UIHelpers.icon(icon, 34, b)
		glyph.ImageColor3, glyph.AnchorPoint, glyph.Position = color, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		b.Parent = gunGui
		return b
	end
	local function glyphOf(b: TextButton): ImageLabel
		return b:FindFirstChildWhichIsA("ImageLabel") :: ImageLabel
	end
	local fb = thumbButton("FireButton", "crosshairs", HEAT)
	local ThumbTurn = require(script.Parent.Outpost:WaitForChild("ThumbTurn"))
	local finger: InputObject? = nil -- the one on the trigger; it aims too
	fb.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin or not isAiming() then return end
		finger, firing = input, true
		ThumbTurn.follow(input, function() return if fb.Visible then ThumbTurn.SWIPE else nil end)
		if finger == input then finger, firing = nil, false end
	end)
	fireButton = fb
	local rb = thumbButton("ReloadButton", "arrow-rotate-right", FRIENDLY)
	rb.Size = UDim2.fromOffset(56, 56)
	rb.Activated:Connect(doReload)
	reloadButton = rb
	local lb = thumbButton("LowButton", "person-crouching", FRIENDLY) -- a dash while you move, a crouch while you don't: it says which
	local word = Instance.new("TextLabel")
	word.Name, word.BackgroundTransparency, word.FontFace, word.TextColor3 = "Word", 1, Fonts.display(), FRIENDLY
	word.AnchorPoint, word.Position, word.Size, word.TextScaled, word.Parent = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.8, 0.22), true, lb
	local function say() word.Text = if player:GetAttribute("Dashes") then "DASH" else "CROUCH" end
	player:GetAttributeChangedSignal("Dashes"):Connect(say)
	say()
	player:GetAttributeChangedSignal("Pace"):Connect(function() -- dim until you can dash again
		if player:GetAttribute("Pace") == "dash" then
			glyphOf(lb).ImageTransparency = 0.75
			TweenService:Create(glyphOf(lb), TweenInfo.new(MoveRules.DASH_REST, Enum.EasingStyle.Linear), { ImageTransparency = 0 }):Play()
		end
	end)
	lb.Size = UDim2.fromOffset(56, 56)
	lb.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then player:SetAttribute("LowAsked", os.clock()) end
	end)
	lowButton = lb
	local ab = thumbButton("AimButton", "eye", FRIENDLY) -- a tap puts it to your eye, another takes it down
	ab.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then sighting = not sighting end
	end)
	aimButton = ab
	local sb = thumbButton("SwapButton", "two-arrows-left-right", FRIENDLY)
	sb.Activated:Connect(takeNext)
	swapButton = sb
	for _, it in { { "PlasmaButton", "Plasma", FRIENDLY }, { "EmpButton", "Emp", Color3.fromRGB(165, 135, 255) }, { "KnifeButton", "Knife", HEAT } } :: { any } do -- Outpost/Grenades and Outpost/Takedown listen to them
		local b = thumbButton(it[1], it[2], it[3])
		b.Size, b.Visible = UDim2.fromOffset(56, 56), false
		if it[1] ~= "KnifeButton" then
			table.insert(throwButtons, b)
		end
	end
	-- TouchLayout.client puts them, and the ammo plate, in their places
end

local function applyInputMode()
	local aiming = isAiming()
	local free = aiming and not player:GetAttribute("Placing") -- placing a turret keeps the camera but not the trigger
	local up = not player:GetAttribute("Downed") -- on your knees you have the pistol, and that is all
	local armed = free and not player:GetAttribute("Throwing")
	unlockButton.Visible = not aiming and (player:GetAttribute("Aboard") == false or player:GetAttribute("Dropping") == true)
	crosshair.Visible = aiming
	panel.frame.Visible = not player:GetAttribute("Dropping") and not player:GetAttribute("Placing") and not player:GetAttribute("Mortar")
	if fireButton then fireButton.Visible = armed end
	if reloadButton then reloadButton.Visible = armed and not gun.melee end
	if lowButton then lowButton.Visible = armed and up end
	if aimButton then aimButton.Visible = armed and not gun.melee end
	if swapButton then swapButton.Visible = armed and up end
	for _, b in throwButtons do b.Visible = free and up end
	if not armed then firing, sighting = false, false end
end
for _, name in { "Aboard", "Dropping", "Placing", "Mortar", "Menu", "Throwing", "Knifing", "Downed" } do
	player:GetAttributeChangedSignal(name):Connect(applyInputMode)
end
applyInputMode()

-- ===== reload timeline state (GunReload) =====
local reloadActive = false
local reloadStart = 0
local reloadDuration = 1
local beats: { ReloadTakes.Beat } = {} -- what this one sounds like
local nextBeat, committed = 1, true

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
local lowered, canted, aside = 0, 0, 0 -- how far into RUN_POSE, DASH_POSE and THROW_POSE

player:GetAttributeChangedSignal("Reloading"):Connect(function()
	if reloading() and not reloadActive then
		reloadActive = true
		reloadStart = time()
		reloadDuration = GunRules.of(player, gunId, "Reload")
		beats, nextBeat, committed = ReloadTakes.beats(gunId, player:GetAttribute("ReloadTake")), 1, false
		firing = false
	elseif not reloading() and reloadActive and not committed then -- cut short: a dash has filled it (server/Perks)
		reloadActive = false
	end
end)

local function onBeat(name: string)
	SoundRecipes.play(`Reload{gunId}{name}`)
	if name == "Vent" and equipped then
		local spent = equipped.view.model:FindFirstChild("Kit" .. (gun.motion :: any).load)
		if spent then Muzzle.vent(spent :: BasePart) end
	end
end

-- plays the reload's sounds and tells the server when the drum is in
local function stepReload(): number?
	local dbg = debugReloadT()
	if dbg and not reloadActive then return dbg / GunReload.REF_DURATION end
	if not reloadActive then return nil end
	local t = reloadT()
	while nextBeat <= #beats and beats[nextBeat][1] * GunReload.REF_DURATION <= t do
		onBeat(beats[nextBeat][2])
		nextBeat += 1
	end
	if t >= GunReload.READY and not committed then
		committed = true
		ReloadGun:FireServer("Commit") -- the server refills it and re-enables firing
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
	local speed = if root and MoveInput.floor(humanoid :: Humanoid) ~= Enum.Material.Air
		then math.min((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude, 24) else 0
	local pace = player:GetAttribute("Pace")
	lowered += ((if pace == "run" and not reloadActive then 1 else 0) - lowered) * (1 - math.exp(-(if pace == "run" then 9 else 15) * dt))
	canted += ((if pace == "dash" then 1 else 0) - canted) * (1 - math.exp(-14 * dt))
	aside += ((if player:GetAttribute("Throwing") then 1 else 0) - aside) * (1 - math.exp(-15 * dt))
	if pace == "dash" then speed = 0 end
	stride = (stride + speed * dt * 0.63) % (2 * math.pi)
	gait += (speed / 20 - gait) * (1 - math.exp(-10 * dt))
	local scale = (if GuiService.ReducedMotionEnabled then 0.15 else 1) * (1 - 0.8 * aim)
	local walk = math.sin(stride) * gait * (1 + 1.3 * lowered)
	local lift = 0.009 * math.sin(now * 1.9) + 0.023 * math.sin(2 * stride - 0.6) * gait
	drawing = math.max(0, drawing - dt / DRAW)
	local down = drawing * drawing * (3 - 2 * drawing)
	return CFrame.new(0, -0.75 * down, 0.1 * down) * CFrame.Angles(-0.7 * down, 0, 0.2 * down) * CFrame.identity:Lerp(RUN_POSE, if gun.melee then 0 else lowered) * CFrame.identity:Lerp(DASH_POSE, canted) * CFrame.identity:Lerp(THROW_POSE, aside) * CFrame.new(Vector3.new(walk * 0.03, lift, 0) * scale)
		* CFrame.Angles(-turn.X * 0.006 * scale, -turn.Y * 0.007 * scale, (walk * 0.014 - turn.Y * 0.008) * scale)
end

local function playMuzzleEffects()
	local e = equipped
	if not e then return end
	local body = player:GetAttribute("Shoulder") ~= nil
	local held = if body then e.tool:FindFirstChild("Muzzle", true) else nil
	local muzzle = if body then held else e.view.muzzle
	if muzzle and muzzle:IsA("Attachment") then Muzzle.fire(muzzle, gun.flash, if body then 1 else 1 - 0.6 * aim) end -- at your eye it must not hide the target
	GunSound.mine(gun)
	recoilPitch = math.min(recoilPitch + RECOIL_CAMERA_PITCH * gun.kick, RECOIL_CAMERA_PITCH * 1.5)
	shotTime = os.clock()
	shots += 1
end

-- ===== over the shoulder =====
local EYE = Vector3.new(0, 0.68, 0) -- a shot leaves from there (OutpostGunnery)
local over = 0 -- 0: your own eyes, 1: over the shoulder
local side = 1 -- 1 right, -1 left, and in between while it changes
local away = 0 -- how far back it is now: in at once, out in its own time
local bodyParts: { any }, undressed: { [any]: boolean }, listAt = {}, {}, -math.huge

local function eyes(): Vector3?
	local head = player.Character and player.Character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position + EYE - Vector3.new(0, if player:GetAttribute("Downed") then MoveRules.KNEES else 0, 0) else nil
end

-- what neither the camera nor the crosshair stops at
local function throughMe(): { Instance }
	local list = { Workspace.CurrentCamera :: Instance }
	for _, p in Players:GetPlayers() do
		if p.Character then table.insert(list, p.Character) end
	end
	return list
end

-- see: how much of your soldier and its gun you see. Every frame: the camera script hides them again each time.
local function showBody(e: Equipped, see: number)
	if os.clock() > listAt then -- again soon: another gun, a new helmet
		listAt = os.clock() + 0.25
		table.clear(bodyParts)
		table.clear(undressed)
		local character = e.tool.Parent
		local kit = e.tool:FindFirstChild("Kit")
		for _, d in if character then character:GetDescendants() else {} do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(bodyParts, d)
				undressed[d] = kit ~= nil and d.Parent == e.tool and d.Name:find("_Tideline") ~= nil -- HeldGun shows another gun in its place
			end
		end
	end
	for _, d in bodyParts do
		d.LocalTransparencyModifier = if undressed[d] then 1 else 1 - see
	end
end

-- Moves the camera from your eyes to the shoulder, short of any wall: first to the side, then back.
local function shoulder(camera: Camera, dt: number)
	local from = camera.CFrame
	local want = CameraRules.offset(aim, false) * over
	side += ((if player:GetAttribute("LookLeft") == true then -1 else 1) - side) * (1 - math.exp(-12 * dt))
	local params = Shots.params(throughMe())
	params:AddToFilter(Workspace:WaitForChild("ActiveRobots"))
	local function free(at: Vector3, way: Vector3): number
		if way.Magnitude < 0.01 then return 0 end
		local hit = Workspace:Spherecast(at, CameraRules.WIDE, way.Unit * (way.Magnitude + CameraRules.GAP), params)
		return CameraRules.reach(way.Magnitude, if hit then hit.Distance else nil)
	end
	local out = Vector3.new(want.X * side, want.Y, 0)
	local shift = if out.Magnitude > 0.01 then out.Unit * free(from.Position, from:VectorToWorldSpace(out)) else Vector3.zero
	local tight = 1 - math.min(1, math.abs(shift.X) / math.max(0.01, math.abs(out.X)))
	shift += Vector3.new(0, free(from * shift, from.UpVector * CameraRules.OVER * tight * over), 0) -- a wall beside you: look over your head instead of through it
	local room = free(from * shift, from.LookVector * -want.Z)
	away = if room < away then room else away + (room - away) * (1 - math.exp(-10 * dt))
	shift += Vector3.new(0, 0, away)
	player:SetAttribute("Shoulder", shift)
	camera.CFrame = from * CFrame.new(shift)
end

-- Where the crosshair is, and whether the gun can get there from your eyes.
local function mark(camera: Camera): (Vector3, boolean)
	local from, look = camera.CFrame.Position, camera.CFrame.LookVector
	local eye = eyes() or from
	local params = Shots.params(throughMe())
	local start = from + look * math.max(0, (eye - from):Dot(look)) -- nothing beside or behind you counts
	local hit = Workspace:Raycast(start, look * 600, params)
	local at = if hit then hit.Position else start + look * 600
	local way = at - eye
	local first = if hit then Workspace:Raycast(eye, way, params) else nil
	return at, CameraRules.blocked(way.Magnitude, if first then first.Distance else nil)
end

-- ===== per-frame: after the camera, before render =====
local hiddenForDrop = false -- ammo UI hidden by the capsule drop, shown again once landed
local function onRender()
	local e = equipped
	local camera = Workspace.CurrentCamera
	if not (e and camera) then return end
	-- in the capsule drop and over a mortar the camera isn't your eyes: keep the gun and arms out of shot
	if player:GetAttribute("Dropping") or player:GetAttribute("Mortar") or player:GetAttribute("Knifing") or player:GetAttribute("Watching") then
		gunGui.Enabled = false
		hiddenForDrop = true
		e.view.model.Parent = nil
		if player:GetAttribute("Knifing") then
			showBody(e, 1)
		elseif player:GetAttribute("Dropping") and player:GetAttribute("Shoulder") then
			player:SetAttribute("Shoulder", nil)
			showBody(e, 0)
		end
		lastView = nil
		if aim > 0 then -- the zoom goes with the gun
			aim = 0
			player:SetAttribute("Zoom", 1)
			UserInputService.MouseDeltaSensitivity = 1
		end
		return
	end
	if hiddenForDrop then
		hiddenForDrop = false
		if not player:GetAttribute("Shoulder") then showBody(e, 0) end
		gunGui.Enabled = true
	end
	local now = os.clock()
	local dt = math.clamp(now - lastClock, 0, 0.1)
	lastClock = now
	local eye = sighting and not gun.melee and isAiming() and not reloadActive and drawing == 0 and not player:GetAttribute("Reviving")
	aim += ((if eye then 1 else 0) - aim) * (1 - math.exp(-gun.steady * dt))
	if math.abs(aim) < 1e-3 then aim = 0 end
	if (player:GetAttribute("Aiming") == true) ~= eye then
		player:SetAttribute("Aiming", eye)
		if not reloadActive then SoundRecipes.play(if eye then "Shoulder" else "Sling", nil, 0.74) end
	end -- it ends a run and slows your walk (Movement)
	player:SetAttribute("Zoom", 1 + (gun.zoom - 1) * aim)
	UserInputService.MouseDeltaSensitivity = 1 + (gun.zoom - 1) * aim -- as far on the screen as without the zoom
	local third = player:GetAttribute("LookThird") == true and not (eye and player:GetAttribute("LookClose") == true)
	over += ((if third then 1 else 0) - over) * (if GuiService.ReducedMotionEnabled then 1 else 1 - math.exp(-14 * dt))
	if math.abs(over - (if third then 1 else 0)) < 0.01 then over = if third then 1 else 0 end
	local body, blocked = over > 0, false
	local straight = camera.CFrame -- from your eyes
	if body then
		shoulder(camera, dt)
		local _, stopped = mark(camera)
		blocked = stopped
		showBody(e, CameraRules.seen((camera.CFrame.Position - straight.Position).Magnitude))
	elseif player:GetAttribute("Shoulder") then
		player:SetAttribute("Shoulder", nil)
		away = 0
		showBody(e, 0) -- the gun stays hidden, the camera script sees to the rest
	end
	local view = camera.CFrame * carry(camera.CFrame, e.humanoid, dt, now)
	local aboard = player:GetAttribute("Aboard") == true
	if aboard then
		view *= CFrame.new(0.02, -0.055, 0) * CFrame.Angles(math.rad(-6), 0, 0)
	end
	local root = e.humanoid and e.humanoid.RootPart
	local speed = if root then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
	openCrosshair(SpreadRules.cone(bloom, now, GunRules.spread(player, gunId), aim, speed, player:GetAttribute("Pace") == "crouch"), camera, body, blocked and isAiming())

	-- camera recoil kick: an additive offset the camera module overwrites next
	-- frame, so it recovers on its own as recoilPitch decays
	recoilPitch = math.max(0, recoilPitch - RECOIL_CAMERA_RECOVER * dt)
	if recoilPitch > 0 then
		local kick = CFrame.Angles(recoilPitch, 0, 0)
		view = camera.CFrame * kick * camera.CFrame:ToObjectSpace(view)
		camera.CFrame *= kick
	end

	e.view.pose(view, { since = now - shotTime, shots = shots, reload = stepReload(), take = player:GetAttribute("ReloadTake") :: string?, aim = aim, dim = if aboard then CABIN_DIM else 0 })
	for _, p in e.view.model:GetChildren() do -- the hand that has the grenade is not on the gun
		if p:IsA("BasePart") and p.Name:find("_Left$") then p.LocalTransparencyModifier = if player:GetAttribute("Throwing") then 1 else 0 end
	end
	e.view.model.Parent = if body or player:GetAttribute("Menu") then nil else camera
end

-- ===== firing =====
local nextFireTime = 0
local swinging = false -- the trigger was down a frame ago
local function tryFireOnce()
	local camera = Workspace.CurrentCamera
	if not (camera and equipped) or reloading() then return end
	if ammo() <= 0 then
		sound("EmptySound")
		ReloadGun:FireServer()
		return
	end
	playMuzzleEffects()
	SpreadRules.shot(bloom, os.clock(), GunRules.spread(player, gunId), aim > 0.6)
	local way = camera.CFrame.LookVector
	local eye = eyes()
	if eye and player:GetAttribute("Shoulder") then way = (mark(camera) - eye).Unit end
	FireGun:FireServer(way, aim > 0.6)
	if not gun.auto then firing = false end -- one pull, one shot
	if maxAmmo() == 1 then task.delay(0.55, doReload) end -- a launcher takes its next cell by itself
end

local function flip(name: string)
	local on = player:GetAttribute("Look" .. name) ~= true
	player:SetAttribute("Look" .. name, on)
	Net.fire("SaveLook", name, on)
end

local swapping = 0
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if equipped and not gameProcessed and not (player:GetAttribute("Dropping") or player:GetAttribute("Menu") or player:GetAttribute("Mortar")) then
		if input.KeyCode == Enum.KeyCode.X then flip("Third") elseif input.KeyCode == Enum.KeyCode.Z then flip("Left") end
	end
	if gameProcessed or not equipped or not isAiming() or player:GetAttribute("Placing") or player:GetAttribute("Throwing") then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		firing = true
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		sighting = true
	elseif input.KeyCode == PadRules.FIRE then
		firing = true
	elseif input.KeyCode == PadRules.AIM then
		sighting = true
	elseif input.KeyCode == PadRules.SWAP then
		swapping = os.clock() -- on release: held, it calls the ride home (OutpostUI)
	elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == PadRules.RELOAD then
		doReload()
	else
		local slot = Arsenal.SLOTS[(table.find({ Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }, input.KeyCode) or 0)]
		if slot then take(slot) end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == PadRules.FIRE then firing = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == PadRules.AIM then sighting = false
	elseif input.KeyCode == PadRules.SWAP then
		if os.clock() - swapping < PadRules.HOLD then takeNext() end
		swapping = 0
	end
end)
RunService.Heartbeat:Connect(function()
	local pulled = firing and equipped ~= nil and isAiming() and not player:GetAttribute("Reviving") and not player:GetAttribute("Throwing") -- not with your hands full
	if (player:GetAttribute("Trigger") == true) ~= pulled then player:SetAttribute("Trigger", pulled) end
	if gun.melee then
		if pulled and drawing <= UP_ENOUGH then Blade.slash(swinging) end
		swinging = pulled
		return
	end
	if not pulled or lowered > UP_ENOUGH or drawing > UP_ENOUGH then return end -- it ends a run (Movement); the gun has to come up first
	local now = time()
	if now >= nextFireTime then
		nextFireTime = now + 1 / GunRules.of(player, gunId, "FireRate")
		tryFireOnce()
	end
end)

-- other players' muzzle flashes (their gun FX run on every client)
TracerShot.OnClientEvent:Connect(function(shooter: Player, _: any, _: any, _: any, id: any)
	if shooter == player or typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then return end -- turrets fire too (Turret.client)
	local c = shooter and shooter.Character
	local tool = c and c:FindFirstChild(TOOL_NAME)
	local m = tool and tool:FindFirstChild("Muzzle", true)
	if m and m:IsA("Attachment") then Muzzle.fire(m, (Arsenal.GUNS[id] or Arsenal.GUNS.AR01).flash, 1) end
end)

-- ===== equip / unequip =====
local RENDER_NAME = "PlasmaMG_FPS"

-- the arms and the gun in hand, drawn on the camera
local function buildView(): GunView.View
	if gun.melee then return Blade.view() end
	local assets = RS.GunneryAssets
	local arms, base = SuitKit.arms(ArmorRules.shown(player)), assets:WaitForChild(TOOL_NAME)
	local light = UnlockRules.worn(player, "Gun")
	local view = if gun.kit then KitView.build(arms, (RS :: any).Assets:WaitForChild(gun.kit), gun, base:FindFirstChild("Muzzle", true) :: Attachment, light and light.color) else GunView.build(arms, base)
	if not gun.kit then
		Looks.gun(view.model, light)
	end
	return view
end

-- Dim only the first-person copy. Always restore the original tint on departure. (A kit's own lights change all the time: KitView dims those.)
local cabinGlow: { [BasePart]: Color3 } = {}
local function refreshCabinGlow()
	local aboard = player:GetAttribute("Aboard") == true
	for part, color in cabinGlow do
		part.Color = if aboard then color:Lerp(Color3.new(), CABIN_DIM) else color
	end
end
player:GetAttributeChangedSignal("Aboard"):Connect(refreshCabinGlow)

local function useView(e: Equipped, view: GunView.View)
	e.view = view
	table.clear(cabinGlow)
	for _, part in view.model:GetDescendants() do
		if part:IsA("BasePart") and part.Material == Enum.Material.Neon and not part.Name:find("^Kit") then
			cabinGlow[part] = part.Color
		end
	end
	refreshCabinGlow()
end

for _, kind in { "WornGun", "SuitTier", "SuitShown" } do -- another look
	player:GetAttributeChangedSignal(kind):Connect(function()
		local e = equipped
		if e then
			e.view.destroy()
			useView(e, buildView())
		end
	end)
end

-- another gun: the server has put it in your hands
local function onGun()
	local id = player:GetAttribute("Gun")
	if type(id) ~= "string" or not Arsenal.GUNS[id] or id == gunId then return end
	gunId, gun = id, Arsenal.GUNS[id]
	reloadActive, firing, sighting, aim, drawing = false, false, false, 0, 1
	shotTime, shots, bloom = -math.huge, 0, SpreadRules.new()
	showBelt()
	updateAmmoLabel()
	applyInputMode()
	local e = equipped
	if e then
		e.view.destroy()
		useView(e, buildView())
		SoundRecipes.play(if gun.melee then "SwordOut" else "Sling")
	end
end
player:GetAttributeChangedSignal("Gun"):Connect(onGun)
onGun()

local function onEquip(tool: Tool, character: Model)
	local root = tool:WaitForChild(GunRig.ROOT, 5)
	if not (root and root:IsA("BasePart")) or tool.Parent ~= character then return end
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
	end
	local view = buildView()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.CameraOffset = FPS_CAMERA_OFFSET
	end
	over, away, listAt = 0, 0, -math.huge
	local e: Equipped = { tool = tool, root = root, humanoid = humanoid, view = view }
	useView(e, view)
	equipped = e
	gunGui.Enabled = true
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, onRender) -- after Movement has moved the camera
end

local function onUnequip()
	RunService:UnbindFromRenderStep(RENDER_NAME)
	local e = equipped
	reloadActive = false
	if e then
		e.view.destroy()
		table.clear(cabinGlow)
		if e.humanoid and e.humanoid.Parent then e.humanoid.CameraOffset = Vector3.zero end
	end
	equipped = nil
	firing, sighting, aim = false, false, 0
	player:SetAttribute("Aiming", false)
	player:SetAttribute("Shoulder", nil)
	player:SetAttribute("Zoom", 1)
	UserInputService.MouseDeltaSensitivity = 1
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
