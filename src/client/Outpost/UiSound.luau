--!strict
-- What the menus sound like: one small family of clicks and chirps, quiet, on the mixer's UI bus. Every button in the game's menus and
-- cards gets its tick and its click here, by itself; whoever opens, closes, sells or refuses says so with play().
-- All from Pro Sound Effects' Roblox library, like SoundRecipes. Volumes from an AudioAnalyzer on
-- the UI bus: a tick peaks near 0.05, a click 0.13, a sale 0.15; at volume 1 the clips themselves give 0.81, 0.28, 0.10 and 0.24.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio", 10)) :: any

local KEY, SWITCH, CHIRP, BEEP = 9113145639, 9120094547, 9125539780, 9113399918 -- Apple Keyboard 73, Toggle Switch 14, Electronic Tinkles 2, Beeps Simple 4
type Note = { id: number, volume: number, pitch: number, delay: number? }
local SOUNDS: { [string]: { Note } } = {
	Hover = { { id = KEY, volume = 0.06, pitch = 1.55 } },
	Press = { { id = SWITCH, volume = 0.48, pitch = 1.1 } },
	Open = { { id = SWITCH, volume = 0.3, pitch = 0.9 }, { id = CHIRP, volume = 1.2, pitch = 1.05, delay = 0.03 } },
	Close = { { id = SWITCH, volume = 0.26, pitch = 0.75 }, { id = CHIRP, volume = 0.95, pitch = 0.72, delay = 0.03 } },
	Buy = { { id = SWITCH, volume = 0.38, pitch = 0.9 }, { id = BEEP, volume = 0.45, pitch = 1, delay = 0.05 }, { id = BEEP, volume = 0.45, pitch = 1.26, delay = 0.13 }, { id = BEEP, volume = 0.6, pitch = 1.5, delay = 0.21 } }, -- up a chord
	Deny = { { id = BEEP, volume = 0.5, pitch = 0.6 }, { id = BEEP, volume = 0.5, pitch = 0.5, delay = 0.12 } },
}
local SILENT = { TouchGui = true, GunnerHUD = true } -- the buttons you fight with have sounds of their own
local QUIET = 0.06 -- seconds: a click gives way to what it caused

local UiSound = {}
local templates: { [number]: Sound } = {}
local last = 0 -- when something other than a tick was heard

function UiSound.play(name: string)
	if name ~= "Hover" then
		last = os.clock()
	end
	for _, note in SOUNDS[name] do
		local function go()
			GameAudio.play(templates[note.id], { bus = "UI", volume = note.volume, pitch = note.pitch, cooldown = 0 })
		end
		if note.delay then
			task.delay(note.delay, go)
		else
			go()
		end
	end
end

local function button(b: Instance)
	if not b:IsA("GuiButton") or b.Name == "Scrim" then
		return
	end
	local gui = b:FindFirstAncestorOfClass("ScreenGui")
	if not gui or SILENT[gui.Name] then
		return
	end
	b.MouseEnter:Connect(function()
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and b.Active and b.Interactable then
			UiSound.play("Hover")
		end
	end)
	b.SelectionGained:Connect(function()
		if os.clock() - last > 0.15 then -- not the one that is chosen for you when a menu opens
			UiSound.play("Hover")
		end
	end)
	b.Activated:Connect(function()
		task.defer(function() -- its own job first: it may open, close or refuse something
			if os.clock() - last > QUIET then
				UiSound.play(if b:GetAttribute("Ready") == false then "Deny" else "Press")
			end
		end)
	end)
end

local list = {}
for _, sound in SOUNDS do
	for _, note in sound do
		if not templates[note.id] then
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://" .. note.id
			templates[note.id] = s
			table.insert(list, s)
		end
	end
end
task.spawn(function()
	ContentProvider:PreloadAsync(list)
end)
local screens = Players.LocalPlayer:WaitForChild("PlayerGui")
screens.DescendantAdded:Connect(button)
for _, d in screens:GetDescendants() do
	button(d)
end

return UiSound
