--!strict
-- The training deploy as the player sees it: the offer, the line that says what to do now, and the light on the deck that leads to
-- the next station. The server decides what is done (TrainingService, player attributes Training and TrainingLeft).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Marker = require(Shared:WaitForChild("Rules"):WaitForChild("Marker"))
local TrainingRules = require(Shared.Rules:WaitForChild("TrainingRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Holo = require(script.Parent:WaitForChild("Holo"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local player = Players.LocalPlayer
local CYAN = Color3.fromRGB(70, 225, 255)
local REWARD = `{TrainingRules.XP} XP + {TrainingRules.POINTS} points`

player:WaitForChild("PlayerGui"):WaitForChild("OutpostHUD") -- its style sheet comes first

-- ===== the offer, on the first visit to the ship =====
local gui = H.screen("TrainingOffer", 34, Enum.ScreenInsets.CoreUISafeInsets)
local dimGui = H.screen("TrainingDim", 33, Enum.ScreenInsets.None)
H.new("TextButton", "Dim", dimGui, "Scrim", { Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false, Modal = true, Selectable = false })
dimGui.Enabled = false
local panel = H.new("Frame", "Panel", gui, "Panel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 0), AutomaticSize = Enum.AutomaticSize.Y })
H.list(panel, false, 12)
local title = H.label(panel, "Title", "", { tag = "Title", order = 1 })
local text = H.label(panel, "Text", "", { order = 2, wrap = 396 })
local reward = H.label(panel, "Reward", "", { tag = "Gold", order = 3 })
local sure = false
local fill: () -> ()
local dialog: any
local function answer(yes: boolean)
	dialog.close()
	Net.fire("TrainingChoice", yes)
end
local go, _, goWord = H.button(panel, "Start", { text = "Start training", icon = "play-large", tag = "PrimaryButton", height = 48, order = 4, key = Enum.KeyCode.Return, gamepad = Enum.KeyCode.ButtonX, onPress = function()
	answer(true)
end })
local skip, _, skipWord = H.button(panel, "Skip", { text = "Skip", tag = "QuietButton", height = 44, order = 5, gamepad = Enum.KeyCode.ButtonY, onPress = function()
	if sure then
		answer(false)
	else
		sure = true
		fill()
	end
end })
for _, b in { go, skip } do
	b.AutomaticSize, b.Size = Enum.AutomaticSize.None, UDim2.new(1, 0, 0, b.Size.Y.Offset)
end
function fill()
	title.Text = if sure then "SKIP THE TRAINING?" else "WELCOME ABOARD, SOLDIER"
	text.Text = if sure then "You can't get this reward later." else "Learn your gun, your turret and the way home on a short practice drop. You can't lose anything."
	reward.Text = if sure then "You give up " .. REWARD else "Reward: " .. REWARD
	goWord.Text = if sure then "Do the training" else "Start training"
	skipWord.Text = if sure then "Skip and lose the reward" else "Skip"
end
dialog = H.dialog(panel, {
	first = go,
	onBack = function() -- it wants an answer; back only takes back the "are you sure"
		sure = false
		fill()
	end,
	onOpen = function()
		UiSound.play("Open")
		dimGui.Enabled = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end,
	onClose = function()
		UiSound.play("Close")
		dimGui.Enabled = false
	end,
})

-- ===== what to do now =====
-- keyboard, touch, gamepad: {Button} becomes what is printed on it
local HOW: { [string]: { string } } = {
	gun = { "Buy your first upgrade", "Follow the light to Weapon Upgrades" },
	turret = { "Meet your turret", "Follow the light and open the Turret Workshop" },
	deploy = { "Drop to the planet", "Follow the light and board a drop pod" },
	shoot = { "Take out troopers", "Hold right mouse to aim. Hit the head for double damage", "Tap the eye to aim. Hit the head for double damage", "Hold {ButtonL2} to aim, {ButtonR2} to shoot. Hit the head for double damage" },
	place = { "Call down a turret", "Press T, find a light blue spot, press F", "Tap Turret, find a light blue spot, tap Place", "Press D-pad left, find a light blue spot, press {ButtonR2}" },
	hold = { "Hold off the attack", "Stay near your turret" },
	portal = { "Call your ride home", "Press N", "Tap Call Pickup", "Hold {ButtonY}" },
	extract = { "Get to the blue smoke", "Climb aboard as soon as the craft is down" },
}
local board = H.screen("TrainingHUD", 5, Enum.ScreenInsets.DeviceSafeInsets)
local plate = H.new("Frame", "Objective", board, "Layout", { Size = UDim2.fromOffset(300, 74), Visible = false })
Holo.plate(plate)
local calls = player:WaitForChild("PlayerGui"):WaitForChild("TurretHUD"):WaitForChild("Float"):WaitForChild("Calls") :: GuiObject
local scale = H.new("UIScale", "Compact", plate)
local step = H.label(plate, "Step", "", { tag = "Caption" })
step.Position = UDim2.fromOffset(14, 6)
local what = H.label(plate, "What", "", { tag = "Strong" })
what.Position = UDim2.fromOffset(14, 24)
local how = H.label(plate, "How", "", { tag = "Caption", wrap = 276 })
how.Position = UDim2.fromOffset(14, 46)

local function update()
	local name = player:GetAttribute("Training")
	local aboard, dropping = player:GetAttribute("Aboard") == true, player:GetAttribute("Dropping") == true
	if name == "offer" and aboard and not dropping and not dialog.isOpen() then
		sure = false
		fill()
		dialog.open()
	elseif name ~= "offer" and dialog.isOpen() then
		dialog.close()
	end
	local words = HOW[name :: string]
	plate.Visible = words ~= nil and not dropping
	if not words then
		return
	end
	for i, info in TrainingRules.STEPS do
		if info.name == name then
			step.Text = `TRAINING  {i} / {#TrainingRules.STEPS}`
			local left = player:GetAttribute("TrainingLeft") :: number?
			what.Text = words[1] .. (if info.count > 1 and left then `  {info.count - left} / {info.count}` else "")
		end
	end
	local mode = H.inputMode()
	how.Text = ((if mode == "Touch" then words[3] elseif mode == "Gamepad" then words[4] else nil) or words[2]):gsub("{(%w+)}", function(name)
		return H.padWord((Enum.KeyCode :: any)[name])
	end)
	local camera = Workspace.CurrentCamera
	scale.Scale = Marker.scale(camera.ViewportSize)
end
local function settle() -- under what you can call, and floating with it
	plate.Position = UDim2.fromOffset(26, calls.AbsolutePosition.Y + calls.AbsoluteSize.Y - board.AbsolutePosition.Y + 26 * scale.Scale)
end
for _, name in { "AbsolutePosition", "AbsoluteSize" } do
	calls:GetPropertyChangedSignal(name):Connect(settle)
end
settle()
for _, name in { "Training", "TrainingLeft", "Aboard", "Dropping" } do
	player:GetAttributeChangedSignal(name):Connect(update)
end
H.onInputChanged(update)
Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(update)

-- ===== the light on the deck =====
local STATION = { gun = "Gunsmith", turret = "TurretWorkshop", deploy = "DropPod" }
local base = Instance.new("Part")
base.Name, base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.Transparency, base.Size = "TrainingGuide", true, false, false, false, 1, Vector3.one * 0.1
local a, b, strip = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
a.Parent, b.Parent = base, base
strip.Attachment0, strip.Attachment1, strip.FaceCamera, strip.LightEmission, strip.LightInfluence, strip.Brightness = a, b, false, 1, 0, 2
strip.Color, strip.Width0, strip.Width1, strip.Segments, strip.Enabled, strip.Parent = ColorSequence.new(CYAN), 0.7, 0.7, 20, false, base
base.Parent = Workspace

RunService.Heartbeat:Connect(function()
	local name = STATION[player:GetAttribute("Training") :: string]
	local ship = Workspace:FindFirstChild("LongWatch")
	local station = if name and ship and player:GetAttribute("Aboard") == true then ship:FindFirstChild(name) else nil
	local char = player.Character
	local root = char and char.PrimaryPart
	if not (station and station:IsA("BasePart") and root) then
		strip.Enabled = false
		return
	end
	local floor = (ship :: Model):GetPivot().Position.Y + 0.09
	local from, to = Vector3.new(root.Position.X, floor, root.Position.Z), Vector3.new(station.Position.X, floor, station.Position.Z)
	local way = to - from
	strip.Enabled = way.Magnitude > 5
	if not strip.Enabled then
		return
	end
	from += way.Unit * 2.5
	local flat = CFrame.fromMatrix(from, way.Unit, Vector3.yAxis:Cross(way.Unit)) -- a ribbon is as wide as its Y, so lay that flat on the deck
	a.WorldCFrame, b.WorldCFrame = flat, flat - from + to
	-- pulses run along it, toward the station
	local keys, far, t = {}, way.Magnitude, os.clock()
	for i = 0, 18 do
		local u = i / 18
		local wave = 0.5 + 0.5 * math.cos(2 * math.pi * (u * far / 7 - t * 1.1))
		table.insert(keys, NumberSequenceKeypoint.new(u, 0.85 - 0.6 * wave * wave))
	end
	strip.Transparency = NumberSequence.new(keys)
end)

task.wait(1)
update()
