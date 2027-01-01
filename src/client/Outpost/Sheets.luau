--!strict
-- The pictures our effects are made of (simulated in Blender: Assets/VFX), and the two ways to show them.
-- Roblox serves a sheet at one or two thousand pixels, whatever its size, so what you see up close is a film: 31 big pictures over two
-- sheets of 4x4, instead of 64 small ones on one of 8x8.
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")

local Sheets = {
	FIREBALL = { "rbxassetid://132901308466450", "rbxassetid://114604757406151" }, -- fire, then soot that tears apart. Its foot is on the picture's lower edge
	PLASMA = { "rbxassetid://140110940122047", "rbxassetid://121294788313855" }, -- the same for our plasma, that ends as thin vapour
	SMOKE = "rbxassetid://100276185853808", -- 8x8, grey, lit by the sky: tint it, never darker than SOOT or the folds go black
	SMOKE_GLOW = "rbxassetid://79802821031640", -- the light of a fire inside that same smoke
	SCORCH = "rbxassetid://120309331522712",
	SCORCH_GLOW = "rbxassetid://115310167794481",
	SPLAT = "rbxassetid://124090943850377", -- 2x2, white: four splashes with drops round them. Tint it
	FLASH_JET = { "rbxassetid://120555602127306", "rbxassetid://103072143720303", "rbxassetid://81601073734399", "rbxassetid://96311345499923" }, -- gas out of a muzzle, from the side: two slim, two fat (FX_FlashJet_v01)
	FLASH_BURST = "rbxassetid://101924670321597", -- 2x2: the same from the front
	SLASH_BITS = "rbxassetid://137730057093182", -- 2x2, flat and white: a glint, a needle, a crescent, a broken ring (Arc)
	SPARK = "rbxasset://textures/particles/sparkles_main.dds",
	SOOT = Color3.fromRGB(116, 110, 106),
}

local ONCE = { [Sheets.SMOKE] = true, [Sheets.SMOKE_GLOW] = true }
local PICTURES = 31 -- of a film: 0 to 15 on its first sheet, 16 to 30 and then 15 again on the second

-- Silent until you Emit or set its Rate.
function Sheets.emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate = texture, 0
	if ONCE[texture] then
		e.FlipbookLayout, e.FlipbookMode, e.FlipbookBlendFrames = Enum.ParticleFlipbookLayout.Grid8x8, Enum.ParticleFlipbookMode.OneShot, true
	end
	if texture == Sheets.SPLAT or texture == Sheets.FLASH_BURST then -- one of the four, and it stays that one
		e.FlipbookLayout, e.FlipbookMode, e.FlipbookStartRandom, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Loop, true, NumberRange.new(0)
	end
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- { time, value, time, value, ... }
function Sheets.curve(points: { number }): NumberSequence
	local keys = {}
	for i = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[i], points[i + 1]))
	end
	return NumberSequence.new(keys)
end

-- Plays a film once, over `life` seconds (at least 1.04: a flipbook runs at 30 pictures a second at most). Both sheets run all the time in
-- the same place; at picture 15 one goes out and the other comes on. Nothing in props may be random, or they come apart.
-- thin: how see-through it is. gone: the share of its life at which it has faded away (after the change-over).
function Sheets.film(parent: Instance, film: { string }, life: number, props: { [string]: any }, thin: number, gone: number)
	local change = 15 / PICTURES
	for i, texture in film do
		local e = Sheets.emitter(parent, texture, props)
		e.FlipbookLayout, e.FlipbookMode, e.FlipbookBlendFrames, e.FlipbookFramerate = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.Loop, true, NumberRange.new(PICTURES / life)
		e.Lifetime = NumberRange.new(life)
		e.Transparency = Sheets.curve(if i == 1 then { 0, thin, change, thin, change + 0.001, 1, 1, 1 } else { 0, 1, change, 1, change + 0.001, thin, math.max(change + 0.002, gone - 0.18), thin, gone, 1, 1, 1 })
		e:Emit(1)
	end
end

-- Roblox gets a particle's picture ready the first time it is drawn, and what was emitted before that never shows: the first blast had no
-- fire in it. It also goes back to a blurry one when it hasn't been on screen for a while. So each is drawn now and then in front of the
-- camera, one at a time and far too faint to see.
local FAINT, AWAY, WIDE = 0.99, 14, 11 -- transparency, studs in front of you, studs across: about half your screen
task.spawn(function()
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = "Sheets", Vector3.one, 1, true, false, false, false, false
	part.Parent = Workspace
	local all: { ParticleEmitter } = {}
	for _, texture in { Sheets.FIREBALL[1], Sheets.FIREBALL[2], Sheets.SMOKE, Sheets.SMOKE_GLOW, Sheets.PLASMA[1], Sheets.PLASMA[2], Sheets.SCORCH, Sheets.SCORCH_GLOW, Sheets.SPLAT, Sheets.SLASH_BITS, Sheets.FLASH_BURST, Sheets.FLASH_JET[1], Sheets.FLASH_JET[2], Sheets.FLASH_JET[3], Sheets.FLASH_JET[4] } do
		local e = Sheets.emitter(part, texture, {
			Lifetime = NumberRange.new(1), Speed = NumberRange.new(0), Size = NumberSequence.new(WIDE), Transparency = NumberSequence.new(FAINT), LightInfluence = 0,
		})
		table.insert(all, e)
	end
	ContentProvider:PreloadAsync(all)
	local round = 1
	while true do
		for _, e in all do
			local camera = Workspace.CurrentCamera
			if camera then
				part.CFrame = camera.CFrame * CFrame.new(0, 0, -AWAY)
				e:Emit(1)
			end
			task.wait(if round <= 2 then 0.3 else 1) -- quickly at first
		end
		round += 1
	end
end)

return Sheets
