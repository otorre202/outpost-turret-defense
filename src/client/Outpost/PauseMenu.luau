--!strict
-- Your menu: resume, what you see and hear, and on a phone where the buttons are. Only yours: alone it stops the mission, with a
-- partner the fight goes on (RunRules.mayPause, owner 2026-12-24). Aboard the ship it is the settings.
-- The local attribute Menu says it is open; the gun, the turret slots and the visor go by that, the world by GameState.Paused.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudIcons = require(Shared:WaitForChild("Config"):WaitForChild("HudIcons"))
local Net = require(Shared:WaitForChild("Net"))
local PadRules = require(Shared:WaitForChild("Rules"):WaitForChild("PadRules"))
local RunRules = require(Shared:WaitForChild("Rules"):WaitForChild("RunRules"))
local H = require(ReplicatedStorage:WaitForChild("UIHelpers")) :: any
local Chunky = require(script.Parent:WaitForChild("Chunky"))
local UiSound = require(script.Parent:WaitForChild("UiSound"))

local PauseMenu = {}
local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
local WIDE, EDGE, ROW, GAP = 720, 20, 58, 8 -- two rows side by side
local OFF, AMBER = Color3.fromRGB(60, 78, 94), Color3.fromRGB(255, 175, 80)

-- Builds it. Returns what opens and closes it.
function PauseMenu.build(sheet: StyleSheet): () -> ()
	local scrimGui = H.screen("PauseScrim", 39, Enum.ScreenInsets.None, sheet)
	local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", { Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false })
	local gui = H.screen("PauseMenu", 40, Enum.ScreenInsets.DeviceSafeInsets, sheet)
	local panel = Chunky.plate(gui, "Panel")
	panel.AnchorPoint, panel.Position, panel.Visible = Vector2.one / 2, UDim2.fromScale(0.5, 0.5), false
	local dialog: any = nil
	local function close()
		dialog.close()
	end

	local title = Chunky.text(panel, "Title", "PAUSED", 32, Chunky.PALE)
	title.Position, title.Size = UDim2.fromOffset(EDGE, 14), UDim2.fromOffset(330, 36)
	local line = Chunky.text(panel, "Line", "", 17, Chunky.MUTED, true)
	line.Position, line.Size = UDim2.fromOffset(EDGE, 50), UDim2.fromOffset(350, 22)
	local x = Chunky.button(panel, "Close", { size = UDim2.fromOffset(52, 52), icon = "x", textSize = 18, onPress = close })
	x.AnchorPoint, x.Position = Vector2.new(1, 0), UDim2.new(1, -EDGE, 0, 18)

	local resume, _, resumeWord, resumeSign = Chunky.button(panel, "Resume", { size = UDim2.fromOffset(WIDE - 2 * EDGE, 70), color = Chunky.GOLD, ink = Chunky.INK, icon = "play-large", text = "RESUME", textSize = 28, onPress = function() end })
	resume.Position = UDim2.fromOffset(EDGE, 88)
	local cap = Chunky.text(resume, "Key", "", 16, Chunky.INK)
	cap.AnchorPoint, cap.Position, cap.Size = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, -2), UDim2.fromOffset(30, 30)
	cap.TextXAlignment, cap.BackgroundColor3, cap.BackgroundTransparency = Enum.TextXAlignment.Center, Color3.fromRGB(214, 146, 40), 0
	Chunky.round(cap, 8)
	H.shortcut(resume, { key = Enum.KeyCode.P, gamepad = PadRules.MENU, hint = cap }, close)

	-- ===== the rows =====
	local top, count, half = 88 + 70 + 14, 0, (WIDE - 2 * EDGE - GAP) / 2
	local function row(name: string, icon: string, words: string, onPress: () -> ()): Frame
		local b, face = Chunky.button(panel, name, { size = UDim2.fromOffset(half, ROW), color = Color3.fromRGB(27, 46, 66), onPress = onPress })
		b.Position = UDim2.fromOffset(EDGE + count % 2 * (half + GAP), top + count // 2 * (ROW + GAP))
		count += 1
		local sign = H.icon(icon, 32, face)
		sign.ImageColor3, sign.AnchorPoint, sign.Position = Chunky.CYAN, Vector2.new(0, 0.5), UDim2.new(0, 14, 0.5, 0)
		local word = Chunky.text(face, "Word", words, 19, Chunky.PALE)
		word.Position, word.Size = UDim2.fromOffset(58, 0), UDim2.new(1, -150, 1, 0)
		return face
	end
	local function keys(key: string): string
		return if UserInputService.KeyboardEnabled then ` ({key})` else ""
	end
	for _, look in { { "Third", "person", "Third person" .. keys("X") }, { "Left", "two-arrows-left-right", "Left shoulder" .. keys("Z") }, { "Close", "crosshairs", "Aim up close" }, { "Music", "play-large", "Music" }, { "Blur", "eye", "Background blur" }, { "Marks", "hit", "Visor scratches" } } do
		local key = look[1]
		local function on(): boolean
			return player:GetAttribute("Look" .. key) == true
		end
		local face = row(key, look[2], look[3], function()
			player:SetAttribute("Look" .. key, not on())
			Net.fire("SaveLook", key, on())
		end)
		local track, knob = Instance.new("Frame"), Instance.new("Frame")
		track.Name, track.BorderSizePixel, track.AnchorPoint, track.Position, track.Size, track.Parent = "Switch", 0, Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0), UDim2.fromOffset(66, 32), face
		Chunky.round(track, 16)
		knob.Name, knob.BorderSizePixel, knob.BackgroundColor3, knob.AnchorPoint, knob.Size, knob.Parent = "Knob", 0, Chunky.PALE, Vector2.new(0, 0.5), UDim2.fromOffset(26, 26), track
		Chunky.round(knob, 13)
		local word = Chunky.text(track, "Word", "", 13, Chunky.INK)
		word.TextXAlignment, word.Size = Enum.TextXAlignment.Center, UDim2.new(1, -30, 1, 0)
		local function show(quick: boolean?)
			local now = on()
			word.Text, word.Position, word.TextColor3 = if now then "ON" else "OFF", UDim2.fromOffset(if now then 2 else 28, 0), if now then Chunky.INK else Chunky.PALE
			TweenService:Create(track, TweenInfo.new(if quick then 0 else 0.15), { BackgroundColor3 = if now then Chunky.CYAN else OFF }):Play()
			TweenService:Create(knob, TweenInfo.new(if quick then 0 else 0.15), { Position = UDim2.new(0, if now then 37 else 3, 0.5, 0) }):Play()
		end
		player:GetAttributeChangedSignal("Look" .. key):Connect(show)
		show(true)
	end
	if UserInputService.TouchEnabled then
		local face = row("Buttons", "controller", "Buttons: size and place", function()
			player:SetAttribute("EditingTouch", true)
		end)
		local more = H.icon("chevron-large-right", 24, face)
		more.ImageColor3, more.AnchorPoint, more.Position = Chunky.MUTED, Vector2.new(1, 0.5), UDim2.new(1, -18, 0.5, 0)
	end
	local tall = top + math.ceil(count / 2) * (ROW + GAP) - GAP + EDGE
	panel.Size = UDim2.fromOffset(WIDE, tall)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fit()
		local room = gui.AbsoluteSize
		if room.X > 0 and room.Y > 0 then
			scale.Scale = math.min((room.X - 16) / WIDE, (room.Y - 16) / tall, math.max(1, room.Y / 850)) -- a phone: as big as it goes
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	-- ===== what it says and does =====
	local function aboard(): boolean
		return player:GetAttribute("Aboard") ~= false
	end
	local function tell()
		local alone, up = RunRules.mayPause(#Players:GetPlayers()), aboard()
		title.Text = if up then "SETTINGS" elseif alone then "PAUSED" else "MENU"
		line.Text = if up then "Set it up the way you like it." elseif alone then "The mission waits for you." else "The fight goes on! Enemies can still hit you."
		line.TextColor3 = if up or alone then Chunky.MUTED else AMBER;
		(resumeWord :: TextLabel).Text = if up then "DONE" else "RESUME";
		HudIcons.show(resumeSign :: ImageLabel, if up then "check" else "play-large")
	end
	local function sync() -- the world stands still exactly while you are alone in here
		local want = dialog.isOpen() and not aboard() and RunRules.mayPause(#Players:GetPlayers())
		if (state:GetAttribute("Paused") == true) ~= want then
			Net.fire("SetPaused", want)
		end
	end
	dialog = H.dialog(panel, {
		scrim = scrim, first = resume, freeze = true,
		onOpen = function() -- the first-person camera locks the mouse
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UiSound.play("Open")
			player:SetAttribute("Menu", true)
			fit()
			tell()
			sync()
		end,
		onClose = function()
			UiSound.play("Close")
			player:SetAttribute("Menu", nil)
			sync()
		end,
	})
	local function crew()
		task.defer(function() -- once they are in, or gone from, GetPlayers()
			tell()
			if dialog.isOpen() then
				sync()
			end
		end)
	end
	Players.PlayerAdded:Connect(crew)
	Players.PlayerRemoving:Connect(crew)
	state:GetAttributeChangedSignal("Paused"):Connect(sync)
	for _, name in { "Aboard", "Dropping" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if dialog.isOpen() then
				dialog.close()
			end
		end)
	end
	return function()
		dialog.toggle()
	end
end

return PauseMenu
