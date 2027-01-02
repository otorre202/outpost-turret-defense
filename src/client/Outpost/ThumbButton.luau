--!strict
-- A phone's round buttons: clear glass, a hairline rim and a picture, all in one color. Only the trigger is amber. Cyan: on, or ready.
-- The reload button is the ammo count too: its rim drains with the magazine, and a tap loads the next one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared.Config:WaitForChild("Look"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local ThumbButton = {}
local GLASS, RIM, INK = 0.76, 0.6, 0.1 -- how see-through at rest: the disc, its rim, and the picture
local PICTURE = 0.5 -- of the button

-- Paints one. clear: what the player chose on top (TouchRules.FADE). dim: it can't be used now.
function ThumbButton.paint(button: GuiObject, clear: number?, dim: boolean?)
	local more = clear or button:GetAttribute("Clear") or 0
	local faint = if dim == nil then button:GetAttribute("Dim") == true else dim
	button:SetAttribute("Clear", more)
	button:SetAttribute("Dim", faint)
	local main, on = button:GetAttribute("Main") == true, button:GetAttribute("On") == true
	local tint = if main then Look.AMBER elseif on then Look.CYAN else Look.IVORY
	local function through(own: number): number
		return 1 - (1 - own) * (1 - more) * (if faint then 0.45 else 1)
	end
	button.BackgroundTransparency = through(GLASS)
	local rim = button:FindFirstChildOfClass("UIStroke")
	if rim then
		rim.Color, rim.Transparency, rim.Thickness = tint, through(if main or on then 0.3 else RIM), if main then 1.5 else 1
	end
	for _, thing in button:GetChildren() do
		if thing:IsA("ImageLabel") and not button:FindFirstChild("Rounds") then -- that one looks after its own (ammo)
			thing.ImageColor3, thing.ImageTransparency = tint, through(INK)
		elseif thing:IsA("TextLabel") and thing.Name == "Count" then
			thing.TextColor3, thing.TextTransparency = tint, through(INK)
		end
	end
end

-- The look and the press of it, on any round frame or button.
function ThumbButton.skin(button: GuiObject, icon: string): ImageLabel
	button.BackgroundColor3, button.BorderSizePixel = Look.INK, 0
	local round, rim = Instance.new("UICorner"), Instance.new("UIStroke")
	round.CornerRadius, round.Parent = UDim.new(1, 0), button
	rim.ApplyStrokeMode, rim.Parent = Enum.ApplyStrokeMode.Border, button
	local picture = H.icon(icon, 24, button)
	picture.AnchorPoint, picture.Position, picture.Size = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(PICTURE, PICTURE)
	ThumbButton.paint(button)
	return picture
end

-- It lights up under your thumb: with so little of it there, you have to see that it took.
function ThumbButton.feel(button: GuiObject, face: GuiObject?)
	local lit = face or button
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			lit.BackgroundColor3, lit.BackgroundTransparency = Look.IVORY, 0.55
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			TweenService:Create(lit, TweenInfo.new(0.22), { BackgroundColor3 = Look.INK, BackgroundTransparency = 1 - (1 - GLASS) * (1 - ((lit:GetAttribute("Clear") :: number?) or 0)) }):Play()
		end
	end)
end

function ThumbButton.new(name: string, icon: string, parent: Instance, main: boolean?): TextButton
	local b = Instance.new("TextButton")
	b.Name, b.Text, b.AutoButtonColor, b.Size = name, "", false, UDim2.fromOffset(48, 48)
	b:SetAttribute("Main", main == true)
	ThumbButton.skin(b, icon)
	ThumbButton.feel(b)
	b.Parent = parent
	return b
end

-- A small number in its lower half; the picture moves up for it.
function ThumbButton.count(button: GuiObject): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.BackgroundTransparency, t.FontFace, t.TextScaled = "Count", 1, Fonts.display(), true
	t.AnchorPoint, t.Position, t.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.7, 0.24)
	t.Parent = button;
	(button:FindFirstChildOfClass("ImageLabel") :: ImageLabel).Position = UDim2.fromScale(0.5, 0.41)
	ThumbButton.paint(button)
	return t
end

export type Ammo = { count: (rounds: number, most: number, low: boolean) -> (), loading: (share: number) -> () }
function ThumbButton.ammo(button: GuiObject): Ammo
	local picture = button:FindFirstChildOfClass("ImageLabel") :: ImageLabel
	local number, ring, line, level = Instance.new("TextLabel"), Instance.new("Frame"), Instance.new("UIStroke"), Instance.new("UIGradient")
	number.Name, number.BackgroundTransparency, number.FontFace, number.TextScaled = "Rounds", 1, Fonts.display(), true
	number.AnchorPoint, number.Position, number.Size, number.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.72, 0.4), button
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(1, 0), ring
	ring.Name, ring.BackgroundTransparency, ring.Size, ring.Parent = "Level", 1, UDim2.fromScale(1, 1), button
	line.Thickness, line.Parent = 1.5, ring
	level.Rotation, level.Parent = 90, line
	local last = { 1, Look.IVORY, false } :: { any }
	local function show(share: number, color: Color3, loading: boolean)
		last = { share, color, loading }
		local clear, at = (button:GetAttribute("Clear") :: number?) or 0, math.clamp(1 - share, 0.002, 0.997)
		local lit = 1 - (1 - clear) * (if color == Look.AMBER then 0.9 else 0.6)
		level.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(at, 1), NumberSequenceKeypoint.new(at + 0.002, lit), NumberSequenceKeypoint.new(1, lit) })
		line.Color, number.TextColor3, number.TextTransparency, number.Visible = color, color, clear, not loading
		picture.ImageColor3, picture.ImageTransparency = color, 1 - (1 - clear) * (if loading or color == Look.AMBER then 0.95 else 0.5)
		picture.Position, picture.Size = UDim2.fromScale(0.5, if loading then 0.5 else 0.78), if loading then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(0.24, 0.24)
	end
	button:GetAttributeChangedSignal("Clear"):Connect(function()
		show(last[1], last[2], last[3])
	end)
	return {
		count = function(rounds, most, low)
			number.Text, picture.Rotation = tostring(rounds), 0
			show(rounds / math.max(1, most), if low then Look.AMBER else Look.IVORY, false)
		end,
		loading = function(share)
			picture.Rotation = share * 720
			show(share, Look.AMBER, true)
		end,
	}
end

return ThumbButton
