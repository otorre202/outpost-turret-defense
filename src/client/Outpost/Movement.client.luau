--!strict
-- Your own soldier's movement (MoveRules): Shift runs, C or Ctrl crouches, or slides out of a run. On a phone, pushing the
-- stick all the way forward runs, and the button slides whenever the stick is pushed. On a controller the left stick runs when you press it, B crouches. (Roblox's own Shift Lock is off in StarterPlayer.) The Humanoid does the walking; this sets its speed, height and, in a slide, its direction.
-- Local player attributes: Pace (the stance now, for GunClient), LowAsked (set by the phone's button), Dashes (that button would slide now), Trigger, Aiming, Zoom (GunClient: firing, on the sights, and how far in).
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
local SoundRecipes = require(script.Parent:WaitForChild("SoundRecipes"))

local player = Players.LocalPlayer

local FLAT = Vector3.new(1, 0, 1)
local FOV: { [string]: number } = { stand = 70, crouch = 68, run = 77, slide = 83 }
local PUSHED = 0.3 -- seconds the stick is all the way forward before a phone runs
local FULL, EASED = 0.95, 0.8 -- that far is all the way; once you run a thumb may slip back to this
local BUFFER = 0.25 -- a crouch pressed in the air counts when you land

local move = MoveRules.new()
local held, latched, pushed, asked, jumped = false, false, 0, -math.huge, false
local thumb = false -- the last crouch was asked for with the phone's button
local humanoid: Humanoid? = nil
local tall, drop = 2, 0 -- HipHeight standing, and how far down now
local dip, dipping = 0, 0 -- the camera's knees after a landing
local fov, lean = FOV.stand, 0

local function stance(now: string)
	if player:GetAttribute("Pace") == now then
		return
	end
	local was = player:GetAttribute("Pace")
	player:SetAttribute("Pace", now)
	if MoveRules.POSES[now] or MoveRules.POSES[was] then -- a run shows by itself
		Net.fire("Stance", now)
	end
	if now == "slide" then
		SoundRecipes.play("Slide")
	end
end

local function onCharacter(character: Model)
	local h = character:WaitForChild("Humanoid", 20)
	if not (h and h:IsA("Humanoid")) or player.Character ~= character then
		return
	end
	humanoid, tall, drop, move, latched = h, h.HipHeight, 0, MoveRules.new(), false
	stance("stand")
	local fall = 0
	h.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Jumping then
			jumped = true
		elseif state == Enum.HumanoidStateType.Landed then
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

UserInputService.InputBegan:Connect(function(input, taken)
	if taken then
		return
	end
	if input.KeyCode == Enum.KeyCode.LeftShift then
		held, latched = true, true -- a tap keeps you running until you stop or shoot
	elseif input.KeyCode == PadRules.RUN then
		latched = true
	elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == PadRules.LOW then
		asked, thumb = os.clock(), false
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		held = false
	end
end)
player:GetAttributeChangedSignal("LowAsked"):Connect(function()
	asked, thumb = os.clock(), true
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
		local push, touch = h.MoveDirection * FLAT, UserInputService.PreferredInput == Enum.PreferredInput.Touch
		pushed = if touch and push.Magnitude > (if pushed > PUSHED then EASED else FULL) then pushed + dt else 0
		local look = camera.CFrame.LookVector * FLAT
		local grounded = h.FloorMaterial ~= Enum.Material.Air
		local low = grounded and os.clock() - asked < BUFFER
		if low then
			asked = -math.huge
		end
		look = if look.Magnitude > 0.01 then look.Unit else root.CFrame.LookVector
		if (player:GetAttribute("Dashes") == true) ~= MoveRules.dashes(push, look) then
			player:SetAttribute("Dashes", MoveRules.dashes(push, look))
		end
		MoveRules.step(move, {
			move = push, look = look, dash = thumb,
			run = (held or latched or pushed > PUSHED) and not player:GetAttribute("Reviving"),
			aim = player:GetAttribute("Aiming") == true, low = low, jump = jumped, trigger = player:GetAttribute("Trigger") == true, grounded = grounded,
		}, dt)
		if move.stance == "stand" then
			latched = false
		elseif move.stance == "slide" then
			h:Move(move.dir)
		end
		local gun = Arsenal.GUNS[(player:GetAttribute("Gun") :: string?) or ""]
		h.WalkSpeed = move.speed * (if player:GetAttribute("Stim") then ClassRules.GADGETS.Stim.legs :: number else 1) * (if gun and player:GetAttribute("Aboard") == false then gun.move else 1) -- a heavy gun slows you down
	end
	jumped = false
	stance(move.stance)
	local want = MoveRules.DROP[move.stance] or 0
	if math.abs(want - drop) > 0.005 then
		drop += (want - drop) * (1 - math.exp(-16 * dt))
		h.HipHeight = tall - drop
	end
end)

-- The camera's share: wider when fast, a lean in turns and slides, knees on landing. Before GunClient puts the gun in it.
RunService:BindToRenderStep("OutpostMoveView", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera, h = Workspace.CurrentCamera, humanoid
	local root = h and h.RootPart
	if not (camera and root) or player:GetAttribute("Dropping") then
		return
	end
	local calm = GuiService.ReducedMotionEnabled
	dt = math.min(dt, 1 / 30)
	local want = if calm then FOV.stand else FOV[move.stance]
	fov += (want - fov) * (1 - math.exp(-9 * dt))
	camera.FieldOfView = fov * ((player:GetAttribute("Zoom") :: number?) or 1) -- GunClient's, on the sights
	dipping += (-190 * dip - 20 * dipping) * dt
	dip += dipping * dt
	if calm then
		return
	end
	local aside = camera.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity).X / MoveRules.WALK
	local tilt = if move.stance == "slide" then 3 else -0.9 * math.clamp(aside, -1.5, 1.5)
	lean += (tilt - lean) * (1 - math.exp(-9 * dt))
	camera.CFrame *= CFrame.new(0, -dip, 0) * CFrame.Angles(0, 0, math.rad(lean))
end)
