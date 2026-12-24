--!strict
-- The gun on your visor: a line drawing of the one in your hands that drains with the drum, the count, a row of rounds, and the three
-- you carry with their keys. GunClient tells it what to show; phones get it smaller, without the keys (TouchLayout places it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Arsenal = require(Shared:WaitForChild("Config"):WaitForChild("Arsenal"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local Marker = require(Shared:WaitForChild("Rules"):WaitForChild("Marker"))

local AmmoPanel = {}
local DISPLAY = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Bold)
local BODY = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.SemiBold)
local FRIENDLY, HEAT = Color3.fromRGB(70, 225, 255), Color3.fromRGB(255, 160, 60)
local DARK, PALE, MUTED = Color3.fromRGB(8, 17, 29), Color3.fromRGB(239, 245, 249), Color3.fromRGB(172, 195, 210)
local WIDE, TALL = 276, 142
local TICKS = 30

local function text(parent: Instance, name: string, font: Font, size: number, color: Color3, at: UDim2, anchor: Vector2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency = name, font, size, color, 1
	t.TextStrokeColor3, t.TextStrokeTransparency = DARK, 0.6 -- readable against snow and sun
	t.AutomaticSize, t.AnchorPoint, t.Position, t.Size, t.Parent = Enum.AutomaticSize.XY, anchor, at, UDim2.new(), parent
	return t
end

-- What is left shows bright, from the stock to the muzzle: a gradient, so it also works on a tilted plate.
local function drain(share: number): NumberSequence
	local at = math.clamp(1 - share, 0.002, 0.998)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(math.max(0.001, at - 0.001), 1), NumberSequenceKeypoint.new(at, 0), NumberSequenceKeypoint.new(1, 0) })
end

export type Panel = {
	frame: Frame,
	gun: (id: string) -> (),
	carry: (slots: { [string]: string }, held: string) -> (),
	count: (rounds: number, most: number, low: boolean) -> (),
	loading: (share: number) -> (),
}

function AmmoPanel.new(parent: Instance): Panel
	local frame = Instance.new("Frame")
	frame.Name, frame.Size, frame.BackgroundTransparency = "Weapon", UDim2.fromOffset(WIDE, TALL), 1
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local shade = Instance.new("Frame") -- a darker patch of glass: the gun's stock passes behind the numbers
	shade.Size, shade.BackgroundColor3, shade.BorderSizePixel, shade.ZIndex, shade.Parent = UDim2.fromScale(1, 1), DARK, 0, 0, frame
	local fade = Instance.new("UIGradient")
	fade.Transparency, fade.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.42), NumberSequenceKeypoint.new(1, 0.25) }), shade
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 18), shade

	local drawing = Instance.new("Frame")
	drawing.Name, drawing.BackgroundTransparency, drawing.Position, drawing.Size, drawing.Parent = "Gun", 1, UDim2.fromOffset(14, 2), UDim2.fromOffset(168, 55), frame
	local dim, bright = HudIcons.new("TC16", drawing, FRIENDLY, 0.68), HudIcons.new("TC16", drawing, FRIENDLY, 0.05)
	dim.Size, bright.Size = UDim2.fromScale(1, 1), UDim2.fromScale(1, 1)
	local left = Instance.new("UIGradient")
	left.Parent = bright

	local label = text(frame, "Label", DISPLAY, 15, PALE, UDim2.fromOffset(20, 57), Vector2.zero)
	local name = text(frame, "Name", BODY, 13, MUTED, UDim2.fromOffset(20, 75), Vector2.zero)
	local number = text(frame, "Ammo", DISPLAY, 46, PALE, UDim2.fromOffset(WIDE - 18, 22), Vector2.new(1, 0))
	local most = text(frame, "Max", BODY, 16, MUTED, UDim2.fromOffset(WIDE - 19, 70), Vector2.new(1, 0))

	local ticks: { Frame } = {}
	for i = 1, TICKS do
		local tick = Instance.new("Frame")
		tick.BorderSizePixel, tick.Size, tick.Position, tick.Parent = 0, UDim2.fromOffset(5, 9), UDim2.fromOffset(20 + (i - 1) * (WIDE - 38) / TICKS, 94), frame
		ticks[i] = tick
	end
	local function fill(share: number, color: Color3)
		for i, tick in ticks do
			local lit = i > TICKS - math.ceil(share * TICKS - 1e-3) -- the row empties from the left, as the drawing does
			tick.BackgroundColor3, tick.BackgroundTransparency = if lit then color else MUTED, if lit then 0.1 else 0.8
		end
	end

	-- what you carry
	type Mini = { box: Frame, picture: ImageLabel, key: TextLabel, line: Frame }
	local minis: { [string]: Mini } = {}
	local belt = Instance.new("Frame")
	belt.Name, belt.BackgroundTransparency, belt.Position, belt.Size, belt.Parent = "Belt", 1, UDim2.fromOffset(20, 110), UDim2.fromOffset(WIDE - 38, 28), frame
	for i, slot in Arsenal.SLOTS do
		local box = Instance.new("Frame")
		box.Name, box.BackgroundTransparency, box.Size, box.Position, box.Parent = slot, 1, UDim2.new(1 / 3, -6, 1, 0), UDim2.fromScale((i - 1) / 3, 0), belt
		local key = text(box, "Key", BODY, 13, MUTED, UDim2.new(0, 0, 0.5, 0), Vector2.new(0, 0.5))
		key.Text = tostring(i)
		local picture = HudIcons.new("TC16", box, FRIENDLY, 0.5)
		picture.Position, picture.Size = UDim2.fromOffset(12, 3), UDim2.fromOffset(60, 20)
		local line = Instance.new("Frame")
		line.BorderSizePixel, line.BackgroundColor3, line.Position, line.Size, line.Parent = 0, FRIENDLY, UDim2.new(0, 12, 1, -3), UDim2.fromOffset(60, 2), box
		minis[slot] = { box = box, picture = picture, key = key, line = line }
	end

	local function fit()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		scale.Scale = Marker.scale((Workspace.CurrentCamera :: Camera).ViewportSize) * (if touch then 0.62 else 1)
		if not touch then -- upper right, across from the turrets
			frame.AnchorPoint, frame.Position = Vector2.new(1, 0), UDim2.new(1, -26, 0, math.max(69, (Workspace.CurrentCamera :: Camera).ViewportSize.Y * 0.115))
		end
		name.Visible = not touch
		for _, it in minis do
			it.key.Visible = not touch
		end
	end
	(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
	fit()

	return {
		frame = frame,
		gun = function(id)
			HudIcons.show(dim, id)
			HudIcons.show(bright, id)
			label.Text, name.Text = Arsenal.GUNS[id].label, string.upper(Arsenal.GUNS[id].name)
		end,
		carry = function(slots, held)
			for slot, it in minis do
				local id = slots[slot]
				local mine = id == held
				HudIcons.show(it.picture, id)
				it.picture.ImageTransparency, it.picture.ImageColor3 = if mine then 0 else 0.35, if mine then FRIENDLY else MUTED
				it.key.TextColor3, it.line.Visible = if mine then PALE else MUTED, mine
			end
		end,
		count = function(rounds, all, low)
			local share, color = math.clamp(rounds / math.max(1, all), 0, 1), if low then HEAT else FRIENDLY
			number.Text, number.TextColor3 = tostring(rounds), if low then HEAT else PALE
			most.Text = if low then (if UserInputService.TouchEnabled then "RELOAD" else "RELOAD  R") else "/ " .. all
			most.TextColor3 = if low then HEAT else MUTED
			dim.ImageColor3, bright.ImageColor3, left.Transparency = color, color, drain(share)
			fill(share, color)
		end,
		loading = function(share)
			most.Text, most.TextColor3 = "RELOADING", HEAT
			dim.ImageColor3, bright.ImageColor3, left.Transparency = HEAT, HEAT, drain(share)
			fill(share, HEAT)
		end,
	}
end

return AmmoPanel
