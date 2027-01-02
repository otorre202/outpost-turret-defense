--!strict
-- "Press this to do that", the same everywhere: the key (or the button of your own controller, or a sign to tap) in a lit cap, the word
-- beside it, a small line under it, and a bar that fills while you hold. Prompts.client puts them on things in the world, Takedown the knife's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(Shared:WaitForChild("Config"):WaitForChild("Look"))
local HudIcons = require(Shared.Config:WaitForChild("HudIcons"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Holo = require(script.Parent:WaitForChild("Holo"))

export type KeyTag = { frame: TextButton, say: (word: string, line: string, key: Enum.KeyCode, pad: Enum.KeyCode) -> (), fill: (share: number) -> () }

local PALE, MUTED, DARK = Look.IVORY, Look.MUTED, Look.INK
local CAP, GAP, SIDE, TALL = 40, 12, 12, 58

return function(parent: Instance, color: Color3): KeyTag
	local frame = Instance.new("TextButton")
	frame.Name, frame.Text, frame.AutoButtonColor, frame.BackgroundTransparency, frame.Selectable = "KeyTag", "", false, 1, false
	frame.AnchorPoint, frame.Position, frame.Size, frame.Parent = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(200, TALL), parent
	Holo.plate(frame, false, color)
	local cap = HudIcons.new("plate", frame, color, 0)
	cap.AnchorPoint, cap.Position, cap.Size = Vector2.new(0, 0.5), UDim2.new(0, SIDE, 0.5, 0), UDim2.fromOffset(CAP, CAP)
	-- the picture has a little room round the plate
	cap.ImageRectOffset, cap.ImageRectSize = cap.ImageRectOffset + Vector2.new(8, 8), Vector2.new(112, 112)
	local function text(name: string, font: Font, size: number, tint: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.Name, t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.TextStrokeColor3 = name, font, size, tint, 1, DARK
		t.TextXAlignment, t.TextStrokeTransparency, t.Parent = Enum.TextXAlignment.Left, 0.55, frame
		return t
	end
	local letter = text("Key", Fonts.display(Enum.FontWeight.Bold), 22, DARK)
	letter.TextXAlignment, letter.TextStrokeTransparency, letter.Size, letter.Parent = Enum.TextXAlignment.Center, 1, UDim2.fromScale(1, 1), cap
	local sign = H.icon("play-large", 26, cap) :: ImageLabel -- fingers have no key
	sign.ImageColor3, sign.AnchorPoint, sign.Position = DARK, Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
	local glyph: ImageLabel? = nil
	local button: Enum.KeyCode? = nil
	local word, line = text("Word", Fonts.display(), 21, PALE), text("Line", Fonts.body(), 17, MUTED)
	local bar = Instance.new("Frame")
	bar.Name, bar.BorderSizePixel, bar.BackgroundColor3, bar.AnchorPoint, bar.Position, bar.Size, bar.Parent = "Hold", 0, color, Vector2.new(0, 1), UDim2.new(0, 14, 1, -3), UDim2.new(), frame

	local function measure()
		local wide = math.max(word.TextBounds.X, if line.Text == "" then 0 else line.TextBounds.X)
		local scale = math.max(0.4, frame.AbsoluteSize.Y / TALL) -- the words are measured on the screen, after any UIScale
		frame.Size = UDim2.fromOffset(SIDE + CAP + GAP + wide / scale + SIDE + 6, TALL)
	end
	word:GetPropertyChangedSignal("TextBounds"):Connect(measure)
	line:GetPropertyChangedSignal("TextBounds"):Connect(measure)
	local function look()
		local mode = H.inputMode()
		letter.Visible, sign.Visible = mode == "KeyboardMouse", mode == "Touch"
		cap.ImageTransparency = if mode == "Gamepad" then 1 else 0
		if glyph then
			glyph.Visible = mode == "Gamepad"
		end
	end
	H.onInputChanged(look)
	return {
		frame = frame,
		say = function(what, small, key, pad)
			word.Text, line.Text, letter.Text = string.upper(what), small, key.Name
			line.Visible = small ~= ""
			word.Position, word.Size = UDim2.fromOffset(SIDE + CAP + GAP, if small ~= "" then 9 else 0), UDim2.new(1, 0, 0, if small ~= "" then 22 else 58)
			line.Position, line.Size = UDim2.fromOffset(SIDE + CAP + GAP, 31), UDim2.new(1, 0, 0, 18)
			if pad ~= button then
				button = pad
				if glyph then
					glyph:Destroy()
				end
				glyph = H.padGlyph(pad, CAP, cap)
			end
			look()
			measure()
		end,
		fill = function(share)
			bar.Size = UDim2.new(share, -28 * share, 0, 3)
		end,
	}
end
