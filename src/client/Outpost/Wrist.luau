--!strict
-- The menu's arm: your right one comes up as if to read a watch, and light fans out of the wrist to where the menu hangs. From your eyes
-- it is a copy of your arm; where you see your own body, the camera comes round to its front, beside the menu, and the body does it
-- (GunHold calls Wrist.pose while it holds a gun). Only you see it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GunRig = require(ReplicatedStorage:WaitForChild("GunRig"))
local ArmorRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"):WaitForChild("ArmorRules"))
local Posing = require(ReplicatedStorage.Shared:WaitForChild("Posing"))
local ViewArm = require(script.Parent:WaitForChild("ViewArm"))

local Wrist = {}
local player = Players.LocalPlayer
local V = Vector3.new
local FAST = 13 -- how quickly it comes up
-- where the hand is, from the camera and from the chest; y points back to the elbow; the watch is at -x of the one, at x of the other
local EYE = CFrame.fromMatrix(V(-0.8, -1.75, -3.2), V(0.1, -0.8, -0.6).Unit, V(0.95, -0.12, 0.28).Unit):Orthonormalize()
local CHEST = CFrame.fromMatrix(V(-0.1, 0.45, -1.5), V(0, 0.85, 0.5).Unit, V(1, 0, 0))
local EYE_LAMP, LAMP = CFrame.new(-0.55, 0.45, 0), CFrame.new(0.55, 0.55, 0) -- the watch, on the back of the wrist

local place = ViewArm.new("WristArm", true)
local up = 0 -- 0 down, 1 before you
local panel: GuiObject? = nil
local arms: { [Model]: GunRig.Arm } = setmetatable({}, { __mode = "k" }) :: any
local lamp: CFrame? = nil
local body = false -- it is your body you see, not your eyes' view
local turned, plain = 0, nil :: CFrame? -- how far the camera has come round, and where it would be
local FAR, HIGH = 7, 0.5 -- the camera before you

local root = Instance.new("Part")
root.Name, root.Size, root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.Transparency = "WristLight", Vector3.one * 0.05, true, false, false, false, 1
local from, to, fan = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
fan.Attachment0, fan.Attachment1, fan.FaceCamera, fan.LightEmission, fan.LightInfluence, fan.Segments = from, to, true, 1, 0, 1
fan.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.78), NumberSequenceKeypoint.new(1, 0.94) })
from.Parent, to.Parent, fan.Parent = root, root, root

function Wrist.light(): Color3
	return ArmorRules.LIST[ArmorRules.shown(player)].light
end

-- Up, and light on this panel; nil: down again.
function Wrist.show(on: GuiObject?)
	if on and not panel then
		local head, camera = player.Character and player.Character:FindFirstChild("Head"), Workspace.CurrentCamera
		body = head ~= nil and camera ~= nil and (camera.CFrame.Position - (head :: BasePart).Position).Magnitude > 2.5
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and body then
		humanoid.AutoRotate = on == nil -- or you would turn away from the camera in front of you, round and round
	end
	panel = on
	fan.Color = ColorSequence.new(Wrist.light())
end

function Wrist.body(): boolean
	return body
end

-- Where on the screen the watch is, for the menu to come out of.
function Wrist.spot(): Vector2?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	if body then
		return nil
	end
	local seen = lamp or camera.CFrame * EYE * EYE_LAMP
	local at, inFront = camera:WorldToScreenPoint(seen.Position)
	return if inFront then Vector2.new(at.X, at.Y) else nil
end

function Wrist.pose(who: Player, character: Model)
	if who ~= player or up < 0.01 then
		return
	end
	local arm = arms[character] or GunRig.getArm(character, "Right")
	if not arm then
		return
	end
	arms[character] = arm
	local torso, hand = arm.torso, character:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local rest = torso.CFrame * CFrame.new(1.3, -1, -0.2)
	local goal = rest:Lerp(torso.CFrame * CHEST, up)
	GunRig.solveArm(arm, goal, torso.CFrame:VectorToWorldSpace(V(1, -0.7, 0.2)))
	lamp = goal * LAMP
end

Posing.each(function()
	local character = player.Character
	if character and up > 0.01 and not player:GetAttribute("Shoulder") then
		Wrist.pose(player, character)
	end
end)

-- Round to your front, so far aside that you stand in the room the menu leaves.
local function front(camera: Camera): CFrame?
	local character = player.Character
	local chest = character and character:FindFirstChild("HumanoidRootPart")
	if not (chest and chest:IsA("BasePart")) then
		return nil
	end
	local wide = camera.ViewportSize.X
	local tan = math.tan(math.rad(camera.FieldOfView) / 2) * wide / camera.ViewportSize.Y
	local left = if panel then panel.AbsolutePosition.X else wide / 3 -- the menu begins there
	local eye = chest.Position + Vector3.yAxis * HIGH
	local look = (chest.CFrame * CFrame.Angles(0, math.rad(-14), 0)).LookVector
	local rules = RaycastParams.new()
	rules.FilterType, rules.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { character :: Instance, camera }
	local wall = Workspace:Raycast(eye, look * (FAR + 0.5), rules)
	local far = if wall then math.max(2.6, wall.Distance - 0.5) else FAR
	return CFrame.lookAlong(eye + look * far, -look) * CFrame.new((1 - math.clamp(left / wide, 0.2, 1)) * tan * far, 0, 0)
end
RunService:BindToRenderStep("WristBefore", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = Workspace.CurrentCamera
	if plain and camera then -- the camera's own script goes on from where it was
		camera.CFrame = plain
	end
	plain = nil
end)

RunService:BindToRenderStep("WristView", Enum.RenderPriority.Camera.Value + 5, function(dt)
	local camera = Workspace.CurrentCamera
	up += ((if panel then 1 else 0) - up) * (1 - math.exp(-FAST * dt))
	if up < 0.01 or not camera then
		if root.Parent then
			root.Parent = nil
			place(nil)
			lamp = nil
		end
		return
	end
	if body then
		place(nil)
		turned += ((if panel then 1 else 0) - turned) * (1 - math.exp(-FAST * dt))
		local to = front(camera)
		if to and turned > 0.01 then
			plain = camera.CFrame
			camera.CFrame = camera.CFrame:Lerp(to, turned)
		end
	else
		local at = camera.CFrame * CFrame.new(0.8 * (1 - up), -1.8 * (1 - up), 0) * EYE
		place(at)
		lamp = at * EYE_LAMP
	end
	root.Parent = camera
	fan.Enabled = panel ~= nil and lamp ~= nil and up > 0.6
	if panel and lamp then
		local depth = math.max(1, -camera.CFrame:PointToObjectSpace(lamp.Position).Z)
		local corner, size = panel.AbsolutePosition, panel.AbsoluteSize
		local function world(x: number, y: number): Vector3
			local ray = camera:ScreenPointToRay(x, y)
			return ray.Origin + ray.Direction * (depth / math.max(0.1, ray.Direction:Dot(camera.CFrame.LookVector)))
		end
		local a, b = Vector2.new(corner.X, corner.Y + size.Y * 0.94), corner + size * Vector2.new(1, 0.94) -- its lower edge, or beside you the left one
		if body then
			b = corner + Vector2.new(0, size.Y * 0.06)
		end
		local one, other = world(a.X, a.Y), world(b.X, b.Y)
		fan.Width0, fan.Width1 = 0.12, (one - other).Magnitude
		from.WorldPosition, to.WorldPosition = lamp.Position, one:Lerp(other, 0.5)
	end
end)

return Wrist
