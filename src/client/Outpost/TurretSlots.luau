--!strict
-- What you can call down, on one card in the visor's upper left: a slot for each turret with its drawing and key. Bright: ready. Filling from
-- below with a number: seconds until you can call it again. Standing: a bar with its health, the pane sinking with
-- its power, the last seconds as a number, and for the SAM its missiles. Very faint:
-- the only one of this run is gone, or it is not yours yet. Aboard the ship: none lit. Placing.client decides what a press does.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local TurretRules = require(Shared:WaitForChild("Rules"):WaitForChild("TurretRules"))
local ClassRules = require(Shared.Rules:WaitForChild("ClassRules"))
local PadRules = require(Shared.Rules:WaitForChild("PadRules"))
local ShopRules = require(Shared.Rules:WaitForChild("ShopRules"))
local StrikeRules = require(Shared.Rules:WaitForChild("StrikeRules"))
local SamRules = require(Shared.Rules:WaitForChild("SamRules"))
local Marker = require(Shared.Rules:WaitForChild("Marker"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local UiSound = require(script.Parent:WaitForChild("UiSound"))
local Holo = require(script.Parent:WaitForChild("Holo"))
local Helmet = require(script.Parent:WaitForChild("Helmet"))

local TurretSlots = {}
local player = Players.LocalPlayer
local SIZE, GAP, EDGE = 70, 6, 8 -- EDGE: from the card's line to the slots
local BETWEEN = 12 -- more room between the turrets and the aircraft
local NAMES = 8 -- seconds their names stay once you are down there
local CYAN, AMBER, RED = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 90, 70)
local DARK, PALE, MUTED = Color3.fromRGB(8, 17, 29), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 195, 210)
local DISPLAY = Fonts.display()
local BODY = Fonts.body(Enum.FontWeight.Bold)
local ORDER = {
	{ kind = "MG", word = "TWIN MG", key = Enum.KeyCode.T, pad = Enum.KeyCode.DPadLeft },
	{ kind = "Mortar", word = "MORTAR", key = Enum.KeyCode.Y, pad = Enum.KeyCode.DPadUp },
	{ kind = "Shield", word = "SHIELD", key = Enum.KeyCode.B, pad = Enum.KeyCode.DPadRight },
	{ kind = "Sam", word = "SAM", key = Enum.KeyCode.H, pad = Enum.KeyCode.DPadDown },
	{ kind = "Air", word = "GUARDIAN", key = Enum.KeyCode.J, pad = Enum.KeyCode.DPadLeft, wait = "AirWait", hold = true }, -- not a turret: it flies in by itself
	{ kind = "Strafe", word = "STRAFE", key = Enum.KeyCode.K, pad = Enum.KeyCode.DPadUp, wait = "StrafeWait", hold = true },
	{ kind = "Bomb", word = "BOMBS", key = Enum.KeyCode.L, pad = Enum.KeyCode.DPadRight, wait = "BombWait", hold = true },
	{ kind = "Gadget", word = "", key = Enum.KeyCode.Q, pad = Enum.KeyCode.ButtonL1, wait = "GadgetWait" }, -- your class's own (ClassRules)
} :: { { kind: string, word: string, key: Enum.KeyCode, pad: Enum.KeyCode, wait: string?, hold: boolean? } } -- hold: on a controller you hold the button; a tap is the turret that shares it

TurretSlots.KEYS, TurretSlots.PADS = {} :: { [string]: Enum.KeyCode }, {} :: { [string]: Enum.KeyCode } -- for whoever tells you about them
local shared: { [Enum.KeyCode]: boolean } = {}
for _, it in ORDER do
	shared[it.pad] = shared[it.pad] or it.hold == true
	TurretSlots.KEYS[it.kind], TurretSlots.PADS[it.kind] = it.key, it.pad
end

local function mine(kind: string): Instance?
	if kind == "Air" then
		local air = Workspace:FindFirstChild("FriendlyAir")
		for _, craft in if air then air:GetChildren() else {} do
			if craft.Name == "Guardian" and craft:GetAttribute("Owner") == player.UserId and not craft:GetAttribute("Down") then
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

-- press: what a slot does. Returns show(visible, stowed). stowed: you are aboard, there is nothing to call them down on.
function TurretSlots.new(gui: ScreenGui, press: (kind: string) -> ()): (visible: boolean, stowed: boolean?) -> ()
	local float = Instance.new("Frame")
	float.Name, float.Size, float.BackgroundTransparency, float.Parent = "Float", UDim2.fromScale(1, 1), 1, gui
	local row = Instance.new("Frame")
	row.Name, row.BackgroundTransparency = "Calls", 1
	row.Parent = float
	local card = Instance.new("Frame")
	card.Name, card.BackgroundTransparency, card.Position, card.ZIndex, card.Parent = "Card", 1, UDim2.fromOffset(-EDGE, -EDGE), -5, row
	Holo.plate(card)
	local scale = Instance.new("UIScale")
	scale.Parent = row
	local stowed, landed = false, 0
	local function locked(kind: string): boolean
		local strike, turret = StrikeRules.KINDS[kind], TurretRules.KINDS[kind]
		if turret then -- training lends you one you don't own
			return player:GetAttribute("Owns" .. kind) ~= true and player:GetAttribute(turret.wait) == nil and mine(kind) == nil
		end
		return strike ~= nil and player:GetAttribute(kind .. "Run") ~= true
	end
	local function fit()
		local screen = (Workspace.CurrentCamera :: Camera).ViewportSize
		local small = screen.Y < 500 -- a phone: pictures only, under the health
		scale.Scale = if small then 0.6 else Marker.scale(screen)
		local x, y = 0, 0
		for _, it in ORDER do -- on a phone the aircraft get a row of their own
			local button = (row :: any)[it.kind]
			if it.kind == "Air" then
				x, y = if small then 0 elseif x > 0 then x + BETWEEN else 0, if small then SIZE + GAP else 0
			elseif it.kind == "Gadget" and not small and x > 0 then
				x += BETWEEN
			end
			button.Position = UDim2.fromOffset(x, y)
			button.Visible = stowed or not locked(it.kind) -- what you can't have yet is only shown aboard
			button.Word.Visible = not small
			if button.Visible then
				x += SIZE + GAP
			end
		end
		row.Size = UDim2.fromOffset(if small then 4 * (SIZE + GAP) else math.max(SIZE, x - GAP), if small then 2 * SIZE + GAP else SIZE)
		card.Visible, card.Size = not small and x > 0, row.Size + UDim2.fromOffset(2 * EDGE, 2 * EDGE) -- on a phone the slots alone
		-- under the helmet's lit edge; a phone's player may have put them somewhere else, and bigger (TouchLayout)
		local size, k = Vector2.new(row.Size.X.Offset, row.Size.Y.Offset), scale.Scale
		local home = if small then Vector2.new(10, 80) else Vector2.new(Helmet.INSET.X * Helmet.scale(screen) + EDGE * k, math.max(66, screen.Y * 0.08) + EDGE * k)
		row:SetAttribute("HomeScale", k)
		row:SetAttribute("HomeSize", size * k)
		row:SetAttribute("HomeAt", home + size * k / 2)
		local moved = row:GetAttribute("Moved")
		if typeof(moved) == "Vector3" and not stowed then
			row.AnchorPoint, row.Position, scale.Scale = Vector2.one / 2, UDim2.fromOffset(moved.X, moved.Y), k * moved.Z
		else
			row.AnchorPoint, row.Position = Vector2.zero, UDim2.fromOffset(home.X, if small and stowed then 128 else home.Y)
		end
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
		button.Size, button.Position, button.Parent = UDim2.fromOffset(SIZE, SIZE), UDim2.new(), row -- fit() puts it in its place
		local ground, back, charge = Instance.new("Frame"), Instance.new("Frame"), Instance.new("Frame") -- charge: rises as it gets ready
		for z, f in { ground, back, charge } do
			local round = Instance.new("UICorner")
			round.CornerRadius, round.Parent = UDim.new(0, 7), f
			f.BorderSizePixel, f.BackgroundColor3, f.Size, f.ZIndex, f.Parent = 0, if z == 1 then DARK else CYAN, full, z - 1, button
		end
		ground.BackgroundTransparency = 0.45
		local line = Instance.new("UIStroke")
		line.Thickness, line.Parent = 1.5, back
		local rise = Instance.new("UIGradient")
		rise.Rotation, rise.Parent = 90, charge
		local word = text(button, "Word", BODY, 12, UDim2.new(0.5, 0, 1, -4), Vector2.new(0.5, 1))
		word.Text = it.word
		local picture: GuiObject
		local ink: (color: Color3, clear: number) -> ()
		if it.kind == "Gadget" then
			local sign = H.icon("eye", 40, button)
			picture = sign
			ink = function(color, clear)
				sign.ImageColor3, sign.ImageTransparency = color, clear
			end
			local function mineNow()
				local gadget = ShopRules.GADGETS[ClassRules.of(player).gadget]
				HudIcons.show(sign, gadget.icon)
				word.Text = gadget.word
			end
			player:GetAttributeChangedSignal("Class"):Connect(mineNow)
			mineNow()
		else
			local drawing = HudIcons.new(it.kind, button, PALE, 0)
			picture, drawing.Size = drawing, UDim2.fromScale(0.8, 0.68)
			HudIcons.light(drawing, it.kind, 0.3)
			ink = function(color, clear)
				drawing.ImageColor3, drawing.ImageTransparency = color, clear
			end
		end
		picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.one / 2, UDim2.fromScale(0.5, 0.43), 4
		local number = text(button, "Wait", DISPLAY, 28, UDim2.fromScale(0.5, 0.45), Vector2.one / 2)
		Holo.glow(number, AMBER, 0.4)
		local hint = text(button, "Key", BODY, 13, UDim2.new(1, -3, 0, 3), Vector2.new(1, 0))
		hint.TextColor3, hint.BackgroundColor3, hint.BackgroundTransparency = PALE, CYAN, 0.75
		local cap, room = Instance.new("UICorner"), Instance.new("UIPadding")
		cap.CornerRadius, cap.Parent = UDim.new(0, 3), hint
		room.PaddingLeft, room.PaddingRight, room.Parent = UDim.new(0, 4), UDim.new(0, 4), hint
		local bar, health = Instance.new("Frame"), Instance.new("Frame")
		bar.Name, bar.BorderSizePixel, bar.BackgroundColor3, bar.BackgroundTransparency, bar.ZIndex = "Health", 0, DARK, 0.3, 5
		bar.Position, bar.Size, bar.Parent = UDim2.new(0, 7, 1, -6), UDim2.new(1, -14, 0, 3), button
		health.BorderSizePixel, health.ZIndex, health.Size, health.Parent = 0, 6, full, bar
		local rounds: { Frame } = {}
		for n = 1, if it.kind == "Sam" then SamRules.TUBES else 0 do
			local r = Instance.new("Frame")
			r.BorderSizePixel, r.Size, r.Position, r.ZIndex, r.Parent = 0, UDim2.fromOffset(3, 7), UDim2.fromOffset(7, 20 + (n - 1) * 10), 5, button
			rounds[n] = r
		end
		H.shortcut(button, { key = it.key, gamepad = it.pad, hint = hint }, function()
			if H.inputMode() == "Gamepad" and player:GetAttribute("PerkOffer") and it.pad ~= Enum.KeyCode.DPadDown and it.kind ~= "Gadget" then
				return -- it picks a power-up now (Perks.client)
			end
			if H.inputMode() == "Gamepad" and (shared[it.pad] or it.kind == "Gadget") then -- a tap or a hold? The gadget's button aims the EMP when held (Grenades.client)
				local from, down = os.clock(), true
				local up = UserInputService.InputEnded:Connect(function(input)
					down = down and input.KeyCode ~= it.pad
				end)
				while down and os.clock() - from < (if it.kind == "Gadget" then PadRules.TAP else PadRules.HOLD) do
					task.wait()
				end
				up:Disconnect()
				if down ~= (it.hold == true) then
					return
				end
			end
			if not TurretRules.KINDS[it.kind] then -- it comes by itself: you call it now, or it says no (Placing.client has the others)
				UiSound.play(if player:GetAttribute(waits) ~= 0 then "Deny" elseif it.kind == "Gadget" then "Press" else "Call")
			end
			press(it.kind)
		end)

		local most, came = 1, 0 -- the longest wait seen since it began, and when it last became ready
		local was: number? = nil
		table.insert(updates, function()
			local wait = player:GetAttribute(waits)
			local left = if typeof(wait) == "number" then wait else nil
			local standing = if left == nil then mine(it.kind) else nil
			local gone = if stowed then locked(it.kind) else left == nil and standing == nil
			button.Interactable = not stowed -- its key does nothing either
			if left and left > 0 then
				most = math.max(if was and was > 0 then most else 1, left)
			elseif left == 0 and was and was > 0 then
				came = os.clock()
				UiSound.play("Ready")
			end
			was = left
			local ready, cooling = left == 0, left ~= nil and left > 0
			local flare = if ready then math.max(0, 1 - (os.clock() - came) * 1.6) else 0 -- a wink when it is back
			local color = if ready then CYAN elseif cooling then AMBER elseif standing then CYAN else MUTED
			line.Color, line.Transparency = color:Lerp(PALE, flare), if ready then 0 elseif gone then 0.85 elseif standing then 0.35 else 0.6
			ink(if standing then CYAN else PALE, if ready then 0 elseif standing then 0.15 elseif gone then 0.8 elseif stowed then 0.35 else 0.72)
			back.BackgroundColor3, back.BackgroundTransparency = color, if ready then 0.8 - 0.7 * flare elseif standing then 0.86 else 0.94
			word.TextColor3 = if gone then MUTED else PALE
			local held = it.hold and H.inputMode() == "Gamepad" and not stowed -- shares its button, so that has to stay readable
			word.Text = if held then "HOLD" elseif it.hold then it.word else word.Text
			local faded = if stowed or held then 0 else math.clamp(os.clock() - landed - NAMES, 0, 1) -- by then you know them: the drawing and its key are enough
			word.TextTransparency = math.max(faded, if gone then 0.45 else 0)
			word.TextStrokeTransparency = math.max(faded, 0.5)
			hint.TextTransparency, hint.BackgroundTransparency = if ready then 0 else 0.5, if ready then 0.7 else 0.9
			local power = if standing then standing:GetAttribute("Left") else nil -- seconds; a Guardian has none
			local last = typeof(power) == "number" and power <= 10
			charge.Visible, number.Visible = cooling or typeof(power) == "number", cooling or last
			if charge.Visible then
				local empty = if left then left / most else 1 - (power :: number) / (standing :: Instance):GetAttribute("Life") :: number
				local at = math.clamp(empty, 0.002, 0.997)
				charge.BackgroundColor3, charge.BackgroundTransparency = if cooling or last then AMBER else CYAN, if cooling then 0.55 else 0.75
				rise.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(at, 1), NumberSequenceKeypoint.new(at + 0.002, 0), NumberSequenceKeypoint.new(1, 0) })
				number.Text = tostring(math.ceil(left or power :: number))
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
	row:GetAttributeChangedSignal("Moved"):Connect(fit)
	fit()
	local shut = ""
	RunService.Heartbeat:Connect(function()
		if row.Visible then
			local now = ""
			for _, it in ORDER do
				now ..= if locked(it.kind) then "1" else "0"
			end
			if now ~= shut then
				shut = now
				fit()
			end
			for _, update in updates do
				update()
			end
		end
	end)
	return function(visible, aboard)
		if stowed and not aboard then
			landed = math.huge -- not seen yet
		end
		stowed = aboard == true
		if visible and not stowed and landed == math.huge then
			landed = os.clock()
		end
		row.Visible = visible
		fit()
	end
end

return TurretSlots
