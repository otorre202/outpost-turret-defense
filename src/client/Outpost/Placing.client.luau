--!strict
-- Calling a turret (owner's flow, ship loop spec): a hologram at its real size follows your aim. Light blue: it can stand here.
-- Amber: it can't, and the line above the buttons says why. Place sends the pod; the server checks the spot again.
-- U at one of your turrets moves it: the same hologram, and it flies over with the health and power it has left.
-- The local attribute Placing keeps the gun quiet meanwhile (GunClient).
local Players = game:GetService("Players")
local PromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local TurretLook = require(Shared:WaitForChild("TurretLook"))
local TurretSpot = require(Shared:WaitForChild("TurretSpot"))
local Shield = require(script.Parent:WaitForChild("Shield"))
local ShieldRules = require(Shared.Rules:WaitForChild("ShieldRules"))
local TurretSlots = require(script.Parent:WaitForChild("TurretSlots"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local player = Players.LocalPlayer
local BLUE, AMBER = Color3.fromRGB(120, 215, 255), Color3.fromRGB(255, 170, 50)
local QUARTER = 45 -- degrees a press of Rotate

player:WaitForChild("PlayerGui"):WaitForChild("OutpostHUD") -- its style sheet comes first
local gui = H.screen("TurretHUD", 5, Enum.ScreenInsets.DeviceSafeInsets)
local open, place, cancel
local kind = "MG" -- what is being placed (TurretRules.KINDS)
local moving: Model? = nil -- it is this one, on its way to another place
local turned = 0

local showSlots = TurretSlots.new(gui, function(name)
	open(name)
end)
local row = H.new("Frame", "Placing", gui, "Layout", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), AutomaticSize = Enum.AutomaticSize.XY, Visible = false })
local list = H.list(row, false, 8)
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
local why = H.label(row, "Why", "", { tag = "Strong", order = 1 })
why.TextStrokeTransparency = 0.5
local buttons = H.new("Frame", "Buttons", row, "Layout", { AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2 })
H.list(buttons, true, 10)
H.button(buttons, "Rotate", { text = "Rotate", icon = "arrow-rotate-right", tag = "QuietButton", height = 52, order = 1, key = Enum.KeyCode.R, gamepad = Enum.KeyCode.ButtonX, onPress = function()
	turned -= QUARTER
	UiSound.play("Turn")
end })
H.button(buttons, "Place", { text = "PLACE", icon = "crosshairs", tag = "PrimaryButton", height = 52, order = 2, key = Enum.KeyCode.F, gamepad = Enum.KeyCode.ButtonR2, onPress = function()
	task.defer(place) -- once the gun has seen that this trigger was not for it
end })
H.button(buttons, "Cancel", { text = "Cancel", icon = "x", tag = "QuietButton", height = 52, order = 3, key = Enum.KeyCode.T, gamepad = Enum.KeyCode.ButtonB, onPress = function()
	UiSound.play("Close")
	cancel()
end })
local rowScale = Instance.new("UIScale")
rowScale.Parent = row
local function fit()
	rowScale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize)
end
(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()

-- ===== the hologram =====
local ghosts: { [string]: TurretLook.Look } = {}
for name in TurretRules.KINDS do
	local look = TurretLook.build(name)
	look.model.Name = "TurretHologram"
	for _, p in look.parts do
		p:ClearAllChildren()
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
		p.Material, p.Transparency, p.CastShadow = Enum.Material.Neon, 0.82, false
	end
	ghosts[name] = look
end
local ghost = ghosts.MG
local edge = Instance.new("Highlight")
edge.FillTransparency, edge.OutlineTransparency, edge.DepthMode, edge.Parent = 0.75, 0, Enum.HighlightDepthMode.Occluded, ghost.model
-- what a shield will cover
local dome = Shield.shell()
dome.Size, dome.Parent = Vector3.one * 2 * ShieldRules.RADIUS, ghosts.Shield.model
-- the slice it will watch, on the ground
local slice = Instance.new("Part")
slice.Name, slice.Anchored, slice.CanCollide, slice.CanQuery, slice.CanTouch, slice.Transparency, slice.Size, slice.Parent = "Slice", true, false, false, false, 1, Vector3.one, ghost.model
local lines: { Beam } = {}
do
	local HALF, R = TurretRules.WIDTH / 2, TurretRules.RANGE
	local function point(angle: number, out: number): Attachment
		local a = math.rad(angle)
		local p = Instance.new("Attachment")
		p.Position = Vector3.new(-math.sin(a), 0, -math.cos(a)) * out + Vector3.new(0, 0.8, 0)
		p.Axis = Vector3.new(-math.cos(a), 0, math.sin(a)) -- along the arc, to the left
		p.Parent = slice
		return p
	end
	local function line(from: Attachment, to: Attachment, curve: number, fade: number)
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.CurveSize0, b.CurveSize1, b.Segments = from, to, curve, curve, 20
		b.Width0, b.Width1, b.FaceCamera, b.LightEmission, b.LightInfluence = 0.28, 0.28, true, 1, 0
		b.Transparency, b.Parent = NumberSequence.new(fade, 0.25), slice
		table.insert(lines, b)
	end
	local PARTS = 3
	local each = TurretRules.WIDTH / PARTS
	local bend = 4 / 3 * math.tan(math.rad(each) / 4) * R -- a circle's arc as a Bezier curve
	for i = 1, PARTS do
		line(point(-HALF + each * (i - 1), R), point(-HALF + each * i, R), bend, 0.25)
	end
	for _, side in { -HALF, HALF } do
		line(point(side, 3), point(side, R), 0, 0.9)
	end
end

local at, allowed, checked = CFrame.identity, false, 0
local terrain = RaycastParams.new()
terrain.FilterType, terrain.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }

-- Where you are aiming on the ground, never closer than arm's length or past your reach.
local function aimed(camera: Camera, feet: Vector3): Vector3
	local look = camera.CFrame.LookVector
	local hit = Workspace:Raycast(camera.CFrame.Position, look * TurretRules.REACH * 1.5, terrain)
	local flat = (if hit then hit.Position - feet else look * TurretRules.REACH) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(look.X, 0, look.Z)
	end
	return feet + flat.Unit * math.clamp(flat.Magnitude, 6, TurretRules.REACH)
end

local function follow()
	local camera, char = Workspace.CurrentCamera, player.Character
	if not camera or not char then
		return
	elseif moving and not moving:HasTag("Turret") then -- lost while you were choosing
		cancel()
		return
	end
	local look = camera.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z) + math.rad(turned)
	if os.clock() - checked > 0.05 then
		checked = os.clock()
		local reason
		allowed, at, reason = TurretSpot.check(aimed(camera, char:GetPivot().Position), yaw, moving)
		TurretLook.settle(ghost, at)
		local color = if allowed then BLUE else AMBER
		why.Text = if not allowed then reason elseif moving then "It will move here" else "The pod will land here"
		why.TextColor3 = color
		edge.FillColor, edge.OutlineColor = color, color
		for _, p in ghost.parts do
			p.Color = color
		end
		dome.Color = color
		for _, b in lines do
			b.Color = ColorSequence.new(color)
		end
	end
	TurretLook.pose(ghost, at, 1, if kind == "MG" or kind == "Sam" then 25 * math.sin(os.clock() * 1.6) else 0, if kind == "MG" then 0 else TurretLook.REST, { 0, 0, 0, 0 })
	slice.CFrame, dome.CFrame = at, CFrame.new(at.Position)
	ghost.model.Parent = camera
end

local function can(): boolean
	local there = moving
	return (if there then there:HasTag("Turret") else player:GetAttribute(TurretRules.KINDS[kind].wait) == 0) and not player:GetAttribute("Mortar") and player:GetAttribute("Aboard") == false and not player:GetAttribute("Dropping") and not player:GetAttribute("Downed") and not player:GetAttribute("Menu")
end

function cancel()
	RunService:UnbindFromRenderStep("TurretPlacing")
	ghost.model.Parent, moving = nil, nil
	player:SetAttribute("Placing", nil)
end
function open(name: string, which: Model?)
	if player:GetAttribute("Placing") then
		return
	elseif not TurretRules.KINDS[name] then -- nothing to place: it comes and picks its own fights
		if name == "Gadget" then
			Net.fire("UseGadget")
		else
			Net.fire("CallAir", name)
		end
		return
	end
	kind, moving = name, which
	if not can() then
		moving = nil
		UiSound.play("Deny")
		return
	end
	ghost = ghosts[name]
	edge.Parent, slice.Parent = ghost.model, ghost.model
	for _, b in lines do
		b.Enabled = name == "MG" -- the mortar and the SAM site reach all round, and a shield shows its dome
	end
	turned, checked = 0, 0
	UiSound.play("Holo")
	player:SetAttribute("Placing", true)
	RunService:BindToRenderStep("TurretPlacing", Enum.RenderPriority.Camera.Value + 4, follow)
end
function place()
	if player:GetAttribute("Placing") and not allowed and checked > 0 then
		UiSound.play("Deny")
	elseif player:GetAttribute("Placing") and allowed and checked > 0 then
		UiSound.play("Call")
		local look = at.LookVector
		if moving then
			Net.fire("MoveTurret", moving, at.Position, math.atan2(-look.X, -look.Z))
		else
			Net.fire("PlaceTurret", at.Position, math.atan2(-look.X, -look.Z), kind)
		end
		cancel()
	end
end

-- Only yours can be moved by you, so only yours ask.
local function offer(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and prompt.Name == "Move" then
		local model = prompt:FindFirstAncestorOfClass("Model")
		prompt.Enabled = model ~= nil and model:GetAttribute("Owner") == player.UserId
	end
end
local standing = Workspace:WaitForChild("Turrets")
standing.DescendantAdded:Connect(offer)
for _, d in standing:GetDescendants() do
	offer(d)
end
PromptService.PromptTriggered:Connect(function(prompt)
	local model = prompt:FindFirstAncestorOfClass("Model")
	if prompt.Name == "Move" and model and model:HasTag("Turret") then
		open(model:GetAttribute("Kind") :: string, model)
	end
end)

local function show()
	local placing = player:GetAttribute("Placing") == true
	if placing and not can() then
		cancel()
		return
	end
	row.Visible = placing
	-- while you are down there, whether or not one is ready; aboard they are gray
	local aboard = player:GetAttribute("Aboard") == true
	showSlots(not placing and (aboard or player:GetAttribute("Haul") ~= nil) and not player:GetAttribute("Dropping") and not player:GetAttribute("Downed") and not player:GetAttribute("Mortar") and (aboard or not player:GetAttribute("Menu")), aboard)
end
for _, name in { "Haul", "Aboard", "Dropping", "Downed", "Placing", "Mortar", "Menu" } do
	player:GetAttributeChangedSignal(name):Connect(show)
end
show()

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and input.UserInputType == Enum.UserInputType.MouseButton1 then
		task.defer(place) -- once the gun has seen that this click was not for it
	end
end)
