--!strict
-- Layered one-shot sounds, played through ReplicatedStorage.GameAudio (its mixer and buses).
-- A recipe is a list of layers; each layer is a Sound template built here, so the ids live in
-- code (Rojo), not in a Studio folder. GameAudio.play accepts a Sound instance as the template.
-- Licences: every id below is from Pro Sound Effects' Roblox library ("Courtesy of Pro Sound
-- Effects", free for Roblox experiences), checked 2026-12-19.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameAudio = require(ReplicatedStorage:WaitForChild("GameAudio", 10)) :: any

type Layer = { id: number, volume: number, pitch: number, delay: number? }

local RECIPES: { [string]: { Layer } } = {
	CapsuleRumble = { { id = 9114344096, volume = 1.2, pitch = 0.7 } }, -- Energy Presence 6: rumble pass-by
	CapsuleReentry = { { id = 9114428742, volume = 1.6, pitch = 0.75 } }, -- Fireball Burning Whoosh By 1
	CapsuleBurn = { { id = 9114431677, volume = 1.8, pitch = 0.9 } }, -- Fire Burst 2: rumbling air release
	CapsuleImpact = {
		{ id = 9126233944, volume = 2.2, pitch = 0.7 }, -- Whoosh Slam (doppler)
		{ id = 9120730275, volume = 3, pitch = 0.5, delay = 0.04 }, -- Whoosh Impact 1, pitched down for weight
	},
	SteamHiss = {
		{ id = 9118883081, volume = 1, pitch = 0.75 }, -- Searing Bursts 15: hissing, airy
		{ id = 9120561607, volume = 0.35, pitch = 1.3, delay = 0.25 }, -- Water Hose Gun 3: high-pressure hiss
	},
	DoorBlast = {
		{ id = 9120730275, volume = 2.4, pitch = 1.35 }, -- Whoosh Impact 1, pitched up: the bolts firing
		{ id = 9118883081, volume = 1.2, pitch = 1.1, delay = 0.05 }, -- gas venting from the frame
	},
}

local MAX_LIVE = 3 -- per layer id; extra copies are skipped
local LIFETIME = 7 -- seconds a one-shot counts as live (all clips are under 7 s)

local templates: { [number]: Sound } = {}
local live: { [number]: number } = {}

local function template(id: number): Sound
	local s = templates[id]
	if not s then
		s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		templates[id] = s
	end
	return s
end

local function playLayer(layer: Layer, at: Vector3 | Instance)
	local n = live[layer.id] or 0
	if n >= MAX_LIVE then
		return
	end
	live[layer.id] = n + 1
	task.delay(LIFETIME, function()
		live[layer.id] = math.max(0, (live[layer.id] or 1) - 1)
	end)
	GameAudio.play(template(layer.id), { at = at, volume = layer.volume, pitch = layer.pitch, cooldown = 0 })
end

local SoundRecipes = {}

function SoundRecipes.play(name: string, at: Vector3 | Instance)
	local recipe = RECIPES[name]
	if not recipe then
		warn(`SoundRecipes: no recipe "{name}"`)
		return
	end
	for _, layer in recipe do
		if layer.delay then
			task.delay(layer.delay, playLayer, layer, at)
		else
			playLayer(layer, at)
		end
	end
end

-- Sound templates to preload (ContentProvider).
function SoundRecipes.templates(): { Instance }
	local list = {}
	for _, recipe in RECIPES do
		for _, layer in recipe do
			table.insert(list, template(layer.id))
		end
	end
	return list
end

return SoundRecipes
