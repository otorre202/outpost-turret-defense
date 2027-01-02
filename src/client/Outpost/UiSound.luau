--!strict
-- What the menus sound like: one small family of clicks and chirps, quiet, on the mixer's UI bus. Every button in the game's menus and
-- cards gets its tick and its click here, by itself; whoever opens, closes, sells or refuses says so with play().
-- All from Pro Sound Effects' Roblox library, like SoundRecipes. Volumes from an AudioAnalyzer on
-- the UI bus: a tick peaks near 0.05, a click 0.13, a sale 0.15; at volume 1 the clips themselves give 0.81, 0.28, 0.10 and 0.24.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio", 10)) :: any
local Takes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Takes"))

local KEY, SWITCH, CHIRP, BEEP = 9113145639, 9120094547, 9125539780, 9113399918 -- Apple Keyboard 73, Toggle Switch 14, Electronic Tinkles 2, Beeps Simple 4
-- The radio key: Radio Squelches 27, 8, 33 and 32
local KEYED = Takes.new({ { id = 9118021734, from = 0.52, loud = 0.114 }, { id = 9118025991, from = 0.53, loud = 0.115 }, { id = 9118022189, from = 0.57, loud = 0.115 }, { id = 9118021986, from = 0.67, loud = 0.119 } })
local DING, WON = 9126073001, 120558599391303 -- Synth Sparkle Tone High Pitch Bell Tone Ding; Wings of Destiny (Sting 1), APM Music: a chord that stands at once and is gone in 3.5 s
local FROM = { [DING] = 0.1 } -- seconds of nothing before it
local HOLO = Takes.new({ { id = 9125518093, from = 0.1, loud = 0.067 }, { id = 9125518078, from = 0.14, loud = 0.074 } }) -- Electric Whoosh Bys Singles, two
type Note = { id: number | Takes.Set, volume: number, pitch: number, delay: number? }
local SOUNDS: { [string]: { Note } } = {
	Hover = { { id = KEY, volume = 0.06, pitch = 1.55 } },
	Press = { { id = SWITCH, volume = 0.48, pitch = 1.1 } },
	Open = { { id = SWITCH, volume = 0.3, pitch = 0.9 }, { id = CHIRP, volume = 1.2, pitch = 1.05, delay = 0.03 } },
	Close = { { id = SWITCH, volume = 0.26, pitch = 0.75 }, { id = CHIRP, volume = 0.95, pitch = 0.72, delay = 0.03 } },
	Buy = { { id = SWITCH, volume = 0.38, pitch = 0.9 }, { id = BEEP, volume = 0.45, pitch = 1, delay = 0.05 }, { id = BEEP, volume = 0.45, pitch = 1.26, delay = 0.13 }, { id = BEEP, volume = 0.6, pitch = 1.5, delay = 0.21 } }, -- up a chord
	-- support: what you call down (TurretSlots, Placing.client), and the radio line that answers (OutpostUI)
	Call = { { id = KEYED, volume = 0.75, pitch = 1 }, { id = BEEP, volume = 0.45, pitch = 1.12, delay = 0.14 }, { id = BEEP, volume = 0.5, pitch = 1.5, delay = 0.22 }, { id = KEYED, volume = 0.5, pitch = 1.12, delay = 0.42 } },
	Radio = { { id = KEYED, volume = 0.45, pitch = 0.92 } },
	RadioOut = { { id = KEYED, volume = 0.26, pitch = 1.18 } }, -- they let go of the key
	Ready = { { id = BEEP, volume = 0.35, pitch = 1.5 }, { id = BEEP, volume = 0.4, pitch = 2, delay = 0.09 } }, -- you can call it again
	Holo = { { id = SWITCH, volume = 0.3, pitch = 1.2 }, { id = HOLO, volume = 0.6, pitch = 1.3 } },
	Turn = { { id = SWITCH, volume = 0.3, pitch = 1.5 } },
	-- a kill that joins the chain (Chain.client), its name, and a piece of loot in your hands: pitched by whoever plays them
	Chain = { { id = BEEP, volume = 0.42, pitch = 0.8 } },
	Coin = { { id = CHIRP, volume = 0.7, pitch = 1.1 }, { id = BEEP, volume = 0.14, pitch = 1.2 } },
	Tier = { { id = BEEP, volume = 0.4, pitch = 1 }, { id = BEEP, volume = 0.4, pitch = 1.26, delay = 0.07 }, { id = BEEP, volume = 0.5, pitch = 1.5, delay = 0.14 }, { id = BEEP, volume = 0.5, pitch = 2, delay = 0.21 } },
	-- home again (ResultCard): the chord, one ding for every step the points count up, a brighter one for a crystal, and the sum
	Won = { { id = WON, volume = 0.9, pitch = 1 } },
	Ding = { { id = DING, volume = 1.5, pitch = 1 } },
	Gem = { { id = DING, volume = 1.6, pitch = 1.5 }, { id = DING, volume = 0.8, pitch = 2.25, delay = 0.05 } },
	Sum = { { id = DING, volume = 1.6, pitch = 1 }, { id = DING, volume = 1.4, pitch = 1.26, delay = 0.05 }, { id = DING, volume = 1.4, pitch = 1.5, delay = 0.1 }, { id = DING, volume = 1.7, pitch = 2, delay = 0.17 } },
	-- our own four notes, for your level (ResultCard): sol re mi la. A new suit gets them fuller, and brought home to do
	Level = { { id = DING, volume = 1.5, pitch = 0.75 }, { id = DING, volume = 1.5, pitch = 9 / 8, delay = 0.11 }, { id = DING, volume = 1.5, pitch = 5 / 4, delay = 0.22 }, { id = DING, volume = 1.9, pitch = 5 / 3, delay = 0.4 } },
	Suit = {
		{ id = DING, volume = 1.5, pitch = 0.5 }, { id = DING, volume = 1.5, pitch = 0.75 }, { id = DING, volume = 1.6, pitch = 9 / 8, delay = 0.14 }, { id = DING, volume = 1.6, pitch = 5 / 4, delay = 0.28 },
		{ id = DING, volume = 1.8, pitch = 5 / 3, delay = 0.5 }, { id = DING, volume = 2, pitch = 2, delay = 0.78 }, { id = DING, volume = 1.2, pitch = 5 / 2, delay = 0.81 }, { id = DING, volume = 1.2, pitch = 3, delay = 0.84 }, { id = DING, volume = 1.5, pitch = 0.5, delay = 0.78 },
	},
	Deny = { { id = BEEP, volume = 0.5, pitch = 0.6 }, { id = BEEP, volume = 0.5, pitch = 0.5, delay = 0.12 } },
}
local SILENT = { TouchGui = true, GunnerHUD = true } -- the buttons you fight with have sounds of their own
local QUIET = 0.06 -- seconds: a click gives way to what it caused

local UiSound = {}
local templates: { [number]: Sound } = {}
local last = 0 -- when something other than a tick was heard

-- pitch: times its own.
function UiSound.play(name: string, pitch: number?)
	if name ~= "Hover" then
		last = os.clock()
	end
	for _, note in SOUNDS[name] do
		local function go()
			local id = note.id
			if type(id) == "table" then
				Takes.play(id, { bus = "UI", volume = note.volume, pitch = note.pitch * (pitch or 1) })
				return
			end
			GameAudio.play(templates[id], { bus = "UI", volume = note.volume, pitch = note.pitch * (pitch or 1), cooldown = 0 })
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
		local id = note.id
		if type(id) == "number" and not templates[id] then
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://" .. id
			s:SetAttribute("StartMs", (FROM[id] or 0) * 1000)
			templates[id] = s
			table.insert(list, s)
		end
	end
end
Takes.hold(list)
Takes.hold(KEYED.clips)
Takes.hold(HOLO.clips)
local screens = Players.LocalPlayer:WaitForChild("PlayerGui")
screens.DescendantAdded:Connect(button)
for _, d in screens:GetDescendants() do
	button(d)
end

return UiSound
