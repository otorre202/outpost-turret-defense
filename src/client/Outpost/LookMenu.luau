--!strict
-- What you wear (UnlockRules): a row each for the suit, the gun's light, the kill effect and the title. What your level hasn't opened yet
-- stands there with the level it takes, so there is always something to look forward to. The server decides (Wear).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fonts = require(Shared:WaitForChild("Config"):WaitForChild("Fonts"))
local Net = require(Shared:WaitForChild("Net"))
local Rules = require(Shared:WaitForChild("Rules"):WaitForChild("UnlockRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Holo = require(script.Parent:WaitForChild("Holo"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local LookMenu = {}
local player = Players.LocalPlayer
local PALE, MUTED, GOLD, GREEN, DEEP = Color3.fromRGB(239, 245, 249), Color3.fromRGB(150, 178, 194), Color3.fromRGB(255, 190, 72), Color3.fromRGB(120, 230, 165), Color3.fromRGB(9, 19, 31)
local PLAIN = { Suit = Color3.fromRGB(118, 121, 128), Gun = Holo.CYAN, Kill = Color3.fromRGB(60, 78, 94), Title = Color3.fromRGB(60, 78, 94) }
local WIDE, TALL, CELL, ROW = 720, 470, 112, 92

local function text(on: Instance, font: Font, size: number, color: Color3, x: number, y: number, w: number, words: string): TextLabel
	local t = Instance.new("TextLabel")
	t.FontFace, t.TextSize, t.TextColor3, t.BackgroundTransparency, t.Text = font, size, color, 1, words
	t.Position, t.Size, t.Parent = UDim2.fromOffset(x, y), UDim2.fromOffset(w, size * 1.3), on
	return t
end

function LookMenu.build(sheet: StyleSheet, aboard: () -> boolean): () -> ()
	local scrimGui = H.screen("LooksScrim", 35, Enum.ScreenInsets.None, sheet)
	local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", { Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false })
	local gui = H.screen("LooksMenu", 36, Enum.ScreenInsets.DeviceSafeInsets, sheet)
	local root = H.new("Frame", "Root", gui, "Layout", { Size = UDim2.fromScale(1, 1) })
	local panel = H.new("Frame", "Panel", root, "Layout", { AnchorPoint = Vector2.one / 2, Position = UDim2.fromScale(0.5, 0.5), Visible = false })
	local inner, scale = Instance.new("Frame"), Instance.new("UIScale")
	inner.Size, inner.BackgroundColor3, inner.BackgroundTransparency, inner.BorderSizePixel, inner.Parent = UDim2.fromOffset(WIDE, TALL), DEEP, 0.12, 0, panel
	scale.Parent = inner
	Holo.plate(inner)
	local title = text(inner, Fonts.display(), 26, Holo.CYAN, 24, 14, 300, "YOUR LOOK")
	title.TextXAlignment = Enum.TextXAlignment.Left
	local rank = text(inner, Fonts.display(), 18, GOLD, 300, 20, 290, "")
	rank.TextXAlignment = Enum.TextXAlignment.Right

	local dialog: any
	local close = H.button(inner, "Close", { icon = "x", tag = "QuietButton", height = 44, key = Enum.KeyCode.O, gamepad = Enum.KeyCode.ButtonB, onPress = function()
		dialog.close()
	end })
	close.AnchorPoint, close.Position = Vector2.new(1, 0), UDim2.fromOffset(WIDE - 14, 10)

	local cells = {}
	for r, kind in Rules.KINDS do
		local y = 66 + (r - 1) * (ROW + 6)
		local name = text(inner, Fonts.display(), 15, MUTED, 24, y + 36, 110, Rules.WORDS[kind])
		name.TextXAlignment = Enum.TextXAlignment.Left
		local looks: { any } = { { kind = kind, id = "", level = 1, word = "", color = PLAIN[kind] } }
		for _, look in Rules.LIST do
			if look.kind == kind then
				table.insert(looks, look)
			end
		end
		for i, look in looks do
			local cell = Instance.new("TextButton")
			cell.Name, cell.Text, cell.AutoButtonColor, cell.BackgroundColor3, cell.BackgroundTransparency, cell.BorderSizePixel = kind .. i, "", true, Color3.fromRGB(27, 46, 66), 0.35, 0
			cell.Position, cell.Size, cell.Parent = UDim2.fromOffset(138 + (i - 1) * CELL, y), UDim2.fromOffset(CELL - 8, ROW), inner
			local corner, line = Instance.new("UICorner"), Instance.new("UIStroke")
			corner.CornerRadius, corner.Parent = UDim.new(0, 8), cell
			line.Thickness, line.Color, line.ApplyStrokeMode, line.Parent = 2, GREEN, Enum.ApplyStrokeMode.Border, cell
			local dot, round = Instance.new("Frame"), Instance.new("UICorner")
			dot.AnchorPoint, dot.Position, dot.Size, dot.BorderSizePixel, dot.BackgroundColor3, dot.Parent = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), UDim2.fromOffset(36, 36), 0, look.color, cell
			round.CornerRadius, round.Parent = UDim.new(1, 0), dot
			local words = if look.id == "" then (if kind == "Suit" or kind == "Gun" then "STANDARD" else "NONE") elseif kind == "Gun" and look.id == "Ice" then "WHITE-HOT" else string.upper(look.id)
			local word = text(cell, Fonts.display(), 13, PALE, 0, 54, CELL - 8, words)
			local note = text(cell, Fonts.body(), 14, GOLD, 0, 71, CELL - 8, "")
			cell.Activated:Connect(function()
				if (player:GetAttribute("Level") or 1) :: number >= look.level then
					Net.fire("Wear", kind, look.id)
				else
					UiSound.play("Deny")
				end
			end)
			table.insert(cells, { cell = cell, line = line, dot = dot, word = word, note = note, look = look, kind = kind })
		end
	end

	local function refresh()
		local level = (player:GetAttribute("Level") or 1) :: number
		local next = Rules.next(level)
		rank.Text = `LEVEL {level}`
		for _, c in cells do
			local open, on = level >= c.look.level, (player:GetAttribute("Worn" .. c.kind) or "") == c.look.id
			c.cell:SetAttribute("Ready", open)
			c.line.Enabled = on or c.look == next
			c.line.Color = if on then GREEN else GOLD
			c.dot.BackgroundTransparency, c.word.TextColor3 = if open then 0 else 0.65, if open then PALE else MUTED
			c.note.Text, c.note.TextColor3 = if on then "ON" elseif open then "" else `LEVEL {c.look.level}`, if on then GREEN elseif c.look == next then GOLD else MUTED
		end
	end
	for _, name in { "Level", "WornSuit", "WornGun", "WornKill", "WornTitle" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
	local function fit()
		local room = root.AbsoluteSize
		if room.Y > 0 then
			local k = math.min(1.35, (room.X - 24) / WIDE, (room.Y - 16) / TALL)
			scale.Scale = k
			panel.Size = UDim2.fromOffset(WIDE * k, TALL * k)
		end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	dialog = H.dialog(panel, { scrim = scrim, first = close, freeze = true })
	for _, name in { "Aboard", "Dropping" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dialog.isOpen() then
				dialog.close()
			end
		end)
	end
	return function()
		if dialog.isOpen() then
			dialog.close()
		elseif aboard() and not player:GetAttribute("Dropping") then
			fit()
			dialog.open()
			UiSound.play("Open")
		end
	end
end

return LookMenu
