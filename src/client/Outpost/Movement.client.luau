--!strict
-- Your own soldier's movement (MoveRules): Shift runs, Ctrl dashes, C crouches (in a run it dashes). On a phone, pushing the stick all
-- the way forward runs. A phone's button and B on a controller dash when the stick is pushed and crouch when it isn't. (Roblox's own
-- Shift Lock is off in StarterPlayer.) The Humanoid does the walking; this sets its speed and height, and Blink does the dash.
-- Local player attributes: Pace (the stance now, for GunClient), LowAsked (set by the phone's button), Dashes (that button would dash now), Trigger, Aiming, Zoom (GunClient: firing, on the sights, and how far in).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local ClassRules = require(Shared:WaitForChild("Rules"):WaitForChild("ClassRules"))
local MoveRules = require(Shared:WaitForChild("Rules"):WaitForChild("MoveRules"))
local PadRules = require(Shared:WaitForChild("Rules"):WaitForChild("PadRules"))
local Footfall = require(Shared.Rules:WaitForChild("Footfall"))
local MoveInput = require(script.Parent:WaitForChild("MoveInput"))
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))
local Blink = require(script.Parent:WaitForChild("Blink"))
local Boots = require(script.Parent:WaitForChild("Boots"))

local player = Players.LocalPlayer

local FLAT = Vector3.new(1, 0, 1)
local FOV: { [string]: number } = { stand = 70, crouch = 68, run = 77, dash = 98 }
local PUSHED = 0.3 -- seconds the stick is all the way forward before a phone runs
local FULL, EASED = 0.95, 0.8 -- that far is all the way; once you run a thumb may slip back to this
local BUFFER = 0.25 -- seconds a press waits: for the ground, or for the next dash

local move = MoveRules.new()
local held, latched, pushed, asked, jumped = false, false, 0, -math.huge, false
local kind = "low" -- what was asked for: "dash", "low", or "both" (one button for the two)
local humanoid: Humanoid? = nil
local tall, drop = 2, 0 -- HipHeight standing, and how far down now
local dip, dipping = 0, 0 -- the camera's knees after a landing
local fov, lean = FOV.stand, 0

local lastPosition: Vector3? = nil
local phase, left = 0.7, false
local off: string? = nil -- the floor you last stood on: in the air there is none
local ran = 0 -- seconds of this run: a stop out of a real one digs in
local function boots(h: Humanoid, root: BasePart, blocked: boolean, dt: number)
	local position = root.Position * FLAT
	local last, floor = lastPosition, Footfall.surface(MoveInput.floor(h))
	off = floor or off
	local still = MoveInput.get(h).Magnitude < 0.05
	if blocked or move.stance == "dash" or not floor or still then
		if still and floor and not blocked and ran > 0.5 then
			Boots.stop(floor, nil, 1)
		end
		lastPosition, phase, ran = nil, 0.7, 0
		return
	end
	lastPosition, ran = position, if move.stance == "run" then ran + dt else math.max(0, ran - 4 * dt)
	if not last then return end
	local gone, hit = (position - last).Magnitude, false
	phase, hit = Footfall.advance(phase, gone, move.stance)
	if hit then
		left = not left
		Boots.step(floor, move.stance, left, nil, math.clamp(gone / math.max(dt, 1e-3) / move.speed, 0.6, 1)) -- a stick pushed a little way: softer
	end
end

local function stance(now: string)
	if player:GetAttribute("Pace") == now then
		return
	end
	local was = player:GetAttribute("Pace")
	player:SetAttribute("Pace", now)
	if MoveRules.POSES[now] or MoveRules.POSES[was] then -- a run shows by itself
		Net.fire("Stance", now)
	end
end

local function onCharacter(character: Model)
	local h = character:WaitForChild("Humanoid", 20)
	if not (h and h:IsA("Humanoid")) or player.Character ~= character then
		return
	end
	humanoid, tall, drop, move, latched = h, h.HipHeight, 0, MoveRules.new(), false
	lastPosition = nil
	stance("stand")
	local fall = 0
	h.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Jumping then
			jumped = true
			if not player:GetAttribute("Dropping") then
				SoundRecipes.play("Pack")
				if off then SoundRecipes.play("Toe" .. off, nil, 0.7) end -- he pushes off
			end
		elseif state == Enum.HumanoidStateType.Landed then
			if fall > 12 and not player:GetAttribute("Dropping") and h.Health > 0 then
				local floor = Footfall.surface(MoveInput.floor(h))
				if floor then Boots.land(floor, nil, math.clamp(fall / 30, 0.7, 1.4)) end
			end
			dipping += math.clamp(fall, 0, 60) * 0.12
			fall = 0
		end
	end)
	h.FreeFalling:Connect(function(falling)
		while falling and h.Parent and h.RootPart and h:GetState() == Enum.HumanoidStateType.Freefall do
			fall = math.max(0, -h.RootPart.AssemblyLinearVelocity.Y)
			RunService.Heartbeat:Wait()
		end
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- High-Fidelity Motion puts up a red "AvatarJointUpgrade is not enabled" bar when it finds any Motor6D on you. It is enabled:
-- the ones it finds are the gun's moving parts (GunRig). Its bar of key hints ("Space Jump") lies on the HUD, so that goes too.
local playerGui = player:WaitForChild("PlayerGui")
local function tidy(gui: Instance)
	if gui.Name == "AvatarJointUpgradeRequired" then
		task.defer(gui.Destroy, gui)
	elseif gui.Name == "AbilitiesGui" then
		local bar = gui:WaitForChild("AbilityKeybindBar", 10)
		if bar and bar:IsA("GuiObject") then
			local function hide()
				bar.Visible = false
			end
			bar:GetPropertyChangedSignal("Visible"):Connect(hide)
			hide()
		end
	end
end
playerGui.ChildAdded:Connect(tidy)
for _, gui in playerGui:GetChildren() do
	task.spawn(tidy, gui)
end

UserInputService.InputBegan:Connect(function(input, taken)
	if taken then
		return
	end
	if input.KeyCode == Enum.KeyCode.LeftShift then
		held, latched = true, true -- a tap keeps you running until you stop or shoot
	elseif input.KeyCode == PadRules.RUN then
		latched = true
	elseif input.KeyCode == Enum.KeyCode.C then
		asked, kind = os.clock(), "low"
	elseif input.KeyCode == Enum.KeyCode.LeftControl then
		asked, kind = os.clock(), "dash"
	elseif input.KeyCode == PadRules.LOW then
		asked, kind = os.clock(), "both"
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		held = false
	end
end)
player:GetAttributeChangedSignal("LowAsked"):Connect(function()
	asked, kind = os.clock(), "both"
end)

-- After the default controls have set the direction, before the body moves.
RunService:BindToRenderStep("OutpostMovement", Enum.RenderPriority.Input.Value + 1, function(dt)
	local h, camera = humanoid, Workspace.CurrentCamera
	local root = h and h.RootPart
	if not (h and root and camera) or h.Health <= 0 then
		return
	end
	local down = player:GetAttribute("Downed") == true
	-- in a cutscene, or held still by an open menu (UIHelpers.setFrozen puts the speed at 0)
	local still = player:GetAttribute("Dropping") or root.Anchored or h.WalkSpeed == 0
	if down or still then
		move, latched = MoveRules.new(), false
		if down and not still then
			h.WalkSpeed = MoveRules.CRAWL
		end
	else
		local push, touch = MoveInput.get(h) * FLAT, UserInputService.PreferredInput == Enum.PreferredInput.Touch
		pushed = if touch and push.Magnitude > (if pushed > PUSHED then EASED else FULL) then pushed + dt else 0
		local look = camera.CFrame.LookVector * FLAT
		local grounded = MoveInput.floor(h) ~= Enum.Material.Air
		local wants = os.clock() - asked < BUFFER
		local dash = wants and (kind == "dash" or kind == "both" and MoveRules.dashes(push) or kind == "low" and move.stance == "run") and not player:GetAttribute("Reviving")
		local low = wants and not dash and kind ~= "dash" and grounded
		if low or dash and move.rest == 0 then
			asked = -math.huge
		end
		look = if look.Magnitude > 0.01 then look.Unit else root.CFrame.LookVector
		if (player:GetAttribute("Dashes") == true) ~= MoveRules.dashes(push) then
			player:SetAttribute("Dashes", MoveRules.dashes(push))
		end
		MoveRules.step(move, {
			move = push, look = look, dash = dash,
			run = (held or latched or pushed > PUSHED) and not player:GetAttribute("Reviving"),
			aim = player:GetAttribute("Aiming") == true, low = low, jump = jumped, trigger = player:GetAttribute("Trigger") == true,
		}, dt)
		if move.stance == "dash" and player:GetAttribute("Pace") ~= "dash" then
			SoundRecipes.play("Dash")
			Blink.dash(h, root, move.dir, MoveRules.DASH, MoveRules.DASH_TIME, move.speed)
		end
		if move.stance == "stand" then
			latched = false
		end
		local gun = Arsenal.GUNS[(player:GetAttribute("Gun") :: string?) or ""]
		h.WalkSpeed = move.speed * (if player:GetAttribute("Stim") then ClassRules.GADGETS.Stim.legs :: number else 1) * (if gun and player:GetAttribute("Aboard") == false then gun.move else 1) -- a heavy gun slows you down
	end
	jumped = false
	stance(move.stance)
	boots(h, root, down or still or player:GetAttribute("Riding") == true, dt)
	local want = MoveRules.DROP[move.stance] or 0
	if math.abs(want - drop) > 0.005 then
		drop += (want - drop) * (1 - math.exp(-16 * dt))
		h.HipHeight = tall - drop
	end
end)

-- The camera's share: wider when fast, a lean in turns, knees on landing. Before GunClient puts the gun in it.
RunService:BindToRenderStep("OutpostMoveView", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera, h = Workspace.CurrentCamera, humanoid
	local root = h and h.RootPart
	if not (camera and root) or player:GetAttribute("Dropping") then
		return
	end
	local calm = GuiService.ReducedMotionEnabled
	dt = math.min(dt, 1 / 30)
	local want = if calm then FOV.stand else FOV[move.stance]
	fov += (want - fov) * (1 - math.exp(-(if move.stance == "dash" then 14 else 9) * dt))
	camera.FieldOfView = fov * ((player:GetAttribute("Zoom") :: number?) or 1) -- GunClient's, on the sights
	dipping += (-190 * dip - 20 * dipping) * dt
	dip += dipping * dt
	if calm then
		return
	end
	local aside = camera.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity).X / MoveRules.WALK
	local tilt = -0.9 * math.clamp(aside, -1.5, 1.5)
	lean += (tilt - lean) * (1 - math.exp(-9 * dt))
	camera.CFrame *= CFrame.new(0, -dip, 0) * CFrame.Angles(0, 0, math.rad(lean))
end)

-- High-Fidelity Motion moves you as fast as its clips do, 22.4 studs/s at most. A run goes at the
-- game's speed once its clip is at full speed. After its own step (3100), before the body moves. Last here: without
-- Workspace.UseFixedSimulation this can't bind, and the Legacy Humanoid doesn't need it.
local CLIP_TOP = 21
RunService:BindToSimulation(function()
	local h = humanoid
	local manager = h and h.Health > 0 and h.Parent and h.Parent:FindFirstChildOfClass("ControllerManager")
	if not manager then
		return
	end
	local way = manager.MovingDirection
	if move.stance == "run" and way.Magnitude < 1 and way.Magnitude * manager.BaseMoveSpeed > CLIP_TOP then
		manager.MovingDirection = way.Unit
	end
end, Enum.StepFrequency.Hz60, 3200)
