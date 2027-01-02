--!strict
-- Big soft buttons with a thick lower edge that goes down when you press it, and the dark plate they stand on. For the pause menu and
-- the phone's button editor; the shops have their own (ShopFrame).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fonts"))
local Look = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Look"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any

local Chunky = {}
local RGB = Color3.fromRGB
Chunky.PLATE, Chunky.KEY, Chunky.DEEP = Look.PANEL, Look.KEY, Look.DEEP
Chunky.CYAN, Chunky.GOLD, Chunky.PALE, Chunky.MUTED, Chunky.INK = Look.CYAN, Look.AMBER, Look.IVORY, Look.MUTED, RGB(30, 21, 12)
local LIP = 5 -- pixels of the thick edge

export type Look = { size: UDim2, color: Color3?, ink: Color3?, icon: string?, text: string?, textSize: number?, order: number?, onPress: () -> () }

function Chunky.round(thing: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(0, radius), thing
end

function Chunky.text(parent: Instance, name: string, words: string, size: number, color: Color3, small: boolean?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.Text, t.TextSize, t.TextColor3, t.BackgroundTransparency = name, words, size, color, 1
	t.FontFace = if small then Fonts.body() else Fonts.display()
	t.TextXAlignment, t.Parent = Enum.TextXAlignment.Left, parent
	return t
end

-- The dark plate a menu stands on, with a line of light round it.
function Chunky.plate(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name, f.BorderSizePixel, f.BackgroundColor3, f.BackgroundTransparency = name, 0, Chunky.PALE, 0.03
	Chunky.round(f, 16)
	local shade = Instance.new("UIGradient") -- lighter at the top, as if the light came from there
	shade.Rotation, shade.Color, shade.Parent = 90, ColorSequence.new(Look.RAISED, Chunky.PLATE), f
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.Transparency, rim.Parent = Look.EDGE, 1.5, 0.3, f
	f.Parent = parent
	return f
end

-- Returns the button, its face (what you put things on), its word and its sign.
function Chunky.button(parent: Instance, name: string, o: Look): (TextButton, Frame, TextLabel?, ImageLabel?)
	local color, ink = o.color or Chunky.KEY, o.ink or Chunky.PALE
	local b = Instance.new("TextButton")
	b.Name, b.Text, b.AutoButtonColor, b.BorderSizePixel, b.Size, b.LayoutOrder = name, "", false, 0, o.size, o.order or 0
	b.BackgroundColor3 = color:Lerp(Color3.new(), 0.45) -- the thick edge
	Chunky.round(b, 12)
	local face = Instance.new("Frame")
	face.Name, face.BorderSizePixel, face.BackgroundColor3, face.Size, face.Parent = "Face", 0, color, UDim2.new(1, 0, 1, -LIP), b
	Chunky.round(face, 12)
	local shine = Instance.new("UIGradient")
	shine.Rotation, shine.Color, shine.Parent = 90, ColorSequence.new(Color3.new(1, 1, 1), RGB(205, 214, 226)), face
	local inside = Instance.new("Frame")
	inside.Name, inside.BackgroundTransparency, inside.Size, inside.Parent = "Inside", 1, UDim2.fromScale(1, 1), face
	H.list(inside, true, 10).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local size = o.textSize or 18
	local sign: ImageLabel? = nil
	if o.icon then
		local i = H.icon(o.icon, math.round(size * 1.5), inside)
		i.ImageColor3, i.LayoutOrder, sign = ink, 1, i
	end
	local word: TextLabel? = nil
	if o.text then
		local w = Chunky.text(inside, "Word", o.text, size, ink)
		w.AutomaticSize, w.LayoutOrder, word = Enum.AutomaticSize.XY, 2, w
	end
	local function sink(down: boolean)
		TweenService:Create(face, TweenInfo.new(0.07), { Position = UDim2.fromOffset(0, if down then LIP - 1 else 0) }):Play()
	end
	local function light(on: boolean)
		face.BackgroundColor3 = if on then color:Lerp(Color3.new(1, 1, 1), 0.16) else color
	end
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			sink(true)
		end
	end)
	b.InputEnded:Connect(function()
		sink(false)
	end)
	b.MouseEnter:Connect(function() light(true) end)
	b.MouseLeave:Connect(function() light(false) end)
	b.SelectionGained:Connect(function() light(true) end)
	b.SelectionLost:Connect(function() light(false) end)
	b.Activated:Connect(o.onPress)
	b.Parent = parent
	return b, face, word, sign
end

return Chunky
