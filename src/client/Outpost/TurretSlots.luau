--!strict
-- What you can call down, in the visor's upper left: a slot for each turret with its drawing and key. Bright: ready. Filling from
-- below with a number: seconds until you can call it again. Standing: a bar with its health, and for the SAM its missiles. Hatched:
-- the only one of this run is gone. Placing.client decides what a press does.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local TurretSlots = {}
local player = Players.LocalPlayer
local SIZE, GAP = 78, 10
local CYAN, AMBER, RED = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 90, 70)
local DARK, PALE, MUTED = Color3.fromRGB(8, 17, 29), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 195, 210)
local DISPLAY = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local BODY = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold)
local ORDER = {
	{ kind = "MG", word = "TWIN MG", key = Enum.KeyCode.T, pad = Enum.KeyCode.DPadLeft },
	{ kind = "Mortar", word = "MORTAR", key = Enum.KeyCode.G, pad = Enum.KeyCode.DPadUp },
	{ kind = "Shield", word = "SHIELD", key = Enum.KeyCode.B, pad = Enum.KeyCode.DPadRight },
	{ kind = "Sam", word = "SAM", key = Enum.KeyCode.H, pad = Enum.KeyCode.ButtonL3 },
	{ kind = "Air", word = "GUARDIAN", key = Enum.KeyCode.J, pad = Enum.KeyCode.ButtonR3, wait = "AirWait" }, -- not a turret: it flies in by itself
} :: { { kind: string, word: string, key: Enum.KeyCode, pad: Enum.KeyCode, wait: string? } }

local function mine(kind: string): Instance?
	if kind == "Air" then -- its bar is the time it still has
		local air = Workspace:FindFirstChild("FriendlyAir")
		for _, craft in if air then air:GetChildren() else {} do
			if craft:GetAttribute("Owner") == player.UserId then
				return craft
			end
		end
		return nil
	end
	for _, model in CollectionService:GetTagged("Turret") do
		if model:GetAttribute("Owner") == player.UserId and model:GetAttribute("Kind") == kind and not model:GetAttribute("Dead") then
			return model
		end
	end
	return nil
end

-- press: what a slot does. Returns show(visible).
function TurretSlots.new(gui: ScreenGui, press: (kind: string) -> ()): (visible: boolean) -> ()
	local float = Instance.new("Frame")
	float.Name, float.Size, float.BackgroundTransparency, float.Parent = "Float", UDim2.fromScale(1, 1), 1, gui
	local row = Instance.new("Frame")
	row.Name, row.BackgroundTransparency = "Calls", 1
	row.Size, row.Parent = UDim2.fromOffset(#ORDER * (SIZE + GAP), SIZE), float
	local scale = Instance.new("UIScale")
	scale.Parent = row
	local function fit()
		local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
		local small = screen.Y < 500 -- a phone: pictures only, under the health
		scale.Scale = if small then 0.57 else Marker.scale(screen)
		for _, t in row:GetDescendants() do
			if t.Name == "Word" and t:IsA("TextLabel") then
				t.Visible = not small
			end
		end
		row.Position = if small then UDim2.fromOffset(10, 80) else UDim2.fromOffset(26, math.max(69, screen.Y * 0.115)) -- under the helmet's lit edge
	end

	local full = UDim2.fromScale(1, 1)
	local function text(parent: Instance, name: string, font: Font, size: number, at: UDim2, anchor: Vector2): TextLabel
		local t = Instance.new("TextLabel")
		t.Name, t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency = name, font, size, PALE, 1
		t.TextStrokeColor3, t.TextStrokeTransparency, t.ZIndex = DARK, 0.5, 5
		t.AutomaticSize, t.AnchorPoint, t.Position, t.Size, t.Parent = Enum.AutomaticSize.XY, anchor, at, UDim2.new(), parent
		return t
	end
	local updates: { () -> () } = {}
	for i, it in ORDER do
		local waits = it.wait or TurretRules.KINDS[it.kind].wait
		local button = Instance.new("TextButton")
		button.Name, button.Text, button.AutoButtonColor, button.BackgroundTransparency = it.kind, "", false, 1
		button.Size, button.Position, button.Parent = UDim2.fromOffset(SIZE, SIZE), UDim2.fromOffset((i - 1) * (SIZE + GAP), 0), row
		local back = HudIcons.new("plate", button, DARK, 0.45)
		local charge = HudIcons.new("plate", button, CYAN, 0.72) -- rises as it gets ready
		local hatch = HudIcons.new("hatch", button, MUTED, 0.8)
		local line = HudIcons.new("slot", button, CYAN, 0)
		for z, l in { back, charge, hatch, line } do
			l.Size, l.ZIndex = full, z
		end
		hatch.Size, hatch.Position = UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15)
		local rise = Instance.new("UIGradient")
		rise.Rotation, rise.Parent = 90, charge
		local picture = HudIcons.new(it.kind, button, PALE, 0)
		picture.AnchorPoint, picture.Position, picture.Size, picture.ZIndex = Vector2.one / 2, UDim2.fromScale(0.5, 0.43), UDim2.fromScale(0.74, 0.67), 4
		local word = text(button, "Word", BODY, 12, UDim2.new(0.5, 0, 1, -5), Vector2.new(0.5, 1))
		word.Text = it.word
		local number = text(button, "Wait", DISPLAY, 28, UDim2.fromScale(0.5, 0.45), Vector2.one / 2)
		local hint = text(button, "Key", BODY, 13, UDim2.new(1, -5, 0, 5), Vector2.new(1, 0))
		hint.TextColor3, hint.TextStrokeTransparency = DARK, 1
		hint.BackgroundColor3, hint.BackgroundTransparency = CYAN, 0
		local cap, room = Instance.new("UICorner"), Instance.new("UIPadding")
		cap.CornerRadius, cap.Parent = UDim.new(0, 3), hint
		room.PaddingLeft, room.PaddingRight, room.Parent = UDim.new(0, 4), UDim.new(0, 4), hint
		local bar, health = Instance.new("Frame"), Instance.new("Frame")
		bar.Name, bar.BorderSizePixel, bar.BackgroundColor3, bar.BackgroundTransparency, bar.ZIndex = "Health", 0, DARK, 0.3, 5
		bar.Position, bar.Size, bar.Parent = UDim2.new(0, 8, 1, 2), UDim2.new(1, -16, 0, 3), button
		health.BorderSizePixel, health.ZIndex, health.Size, health.Parent = 0, 6, full, bar
		local rounds: { Frame } = {}
		for n = 1, if it.kind == "Sam" then SamRules.TUBES else 0 do
			local r = Instance.new("Frame")
			r.BorderSizePixel, r.Size, r.Position, r.ZIndex, r.Parent = 0, UDim2.fromOffset(3, 7), UDim2.fromOffset(7, 20 + (n - 1) * 10), 5, button
			rounds[n] = r
		end
		H.shortcut(button, { key = it.key, gamepad = it.pad, hint = hint }, function()
			press(it.kind)
		end)

		local most, came = 1, 0 -- the longest wait seen since it began, and when it last became ready
		local was: number? = nil
		table.insert(updates, function()
			local wait = player:GetAttribute(waits)
			local left = if typeof(wait) == "number" then wait else nil
			local standing = if left == nil then mine(it.kind) else nil
			local gone = left == nil and standing == nil
			if left and left > 0 then
				most = math.max(if was and was > 0 then most else 1, left)
			elseif left == 0 and was and was > 0 then
				came = os.clock()
			end
			was = left
			local ready, cooling = left == 0, left ~= nil and left > 0
			local flare = if ready then math.max(0, 1 - (os.clock() - came) * 1.6) else 0 -- a wink when it is back
			local color = if ready then CYAN elseif cooling then AMBER elseif standing then CYAN else MUTED
			line.ImageColor3, line.ImageTransparency = color:Lerp(PALE, flare), if ready then 0 elseif standing then 0.35 else 0.55
			picture.ImageColor3, picture.ImageTransparency = if standing then CYAN else PALE, if ready then 0 elseif standing then 0.15 else 0.72
			back.ImageColor3 = DARK:Lerp(CYAN, 0.35 * flare)
			word.TextTransparency, hint.BackgroundTransparency = if ready or standing then 0 else 0.4, if ready then 0.1 else 0.7
			charge.Visible, number.Visible, hatch.Visible = cooling, cooling, gone
			if cooling and left then
				local at = math.clamp(left / most, 0.002, 0.997)
				charge.ImageColor3 = AMBER
				rise.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(at, 1), NumberSequenceKeypoint.new(at + 0.002, 0), NumberSequenceKeypoint.new(1, 0) })
				number.Text = tostring(math.ceil(left))
			end
			bar.Visible = standing ~= nil
			if standing then
				local share = math.clamp(((standing:GetAttribute("Health") or 0) :: number) / math.max(1, (standing:GetAttribute("MaxHealth") or 1) :: number), 0, 1)
				health.Size = UDim2.fromScale(share, 1)
				health.BackgroundColor3 = if share < 0.35 then RED elseif share < 0.65 then AMBER else CYAN
			end
			for n, r in rounds do
				local has = if standing then (standing:GetAttribute("Rounds") or SamRules.TUBES) :: number else 0
				r.Visible, r.BackgroundColor3, r.BackgroundTransparency = standing ~= nil, if n <= has then CYAN else MUTED, if n <= has then 0 else 0.7
			end
		end)
	end

	(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	RunService.Heartbeat:Connect(function()
		if row.Visible then
			for _, update in updates do
				update()
			end
		end
	end)
	return function(visible)
		row.Visible = visible
	end
end

return TurretSlots
