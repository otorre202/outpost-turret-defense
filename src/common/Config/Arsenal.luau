--!strict
-- Every gun you can carry. One gun per slot; which one sits in the Primary slot is chosen in the Armory and saved.
-- Each is good at something and bad at something else, and has its own three upgrades (GunRules). All numbers are first guesses.
-- Places are studs in the gun's own space: its grip at the origin, muzzle along -Z, the side you see while holding it is -X.
local Arsenal = {}

export type Spread = { hip: number, aim: number, grow: number, most: number } -- degrees: from the hip, aimed, added by each shot, and the most it adds
export type Hold = {
	hip: Vector3, -- where the gun's grip is on your screen, from the usual place (GunView)
	sight: Vector3, -- the point you look through when you aim
	eye: number, -- how far that point is from your eye
	grip: Vector3, fore: Vector3, -- your right and left hand, moved from where they hold the TC-16
	grab: Vector3, -- the left hand on what it swaps in a reload
	pull: Vector3?, -- and on the bolt after it
	rack: Vector3?, -- or on the slide
	dot: boolean?, -- its sight has a lens with a dot of light in it
}
export type Gun = {
	also: string?, -- a second slot it may sit in instead
	melee: boolean?, -- the sword (SwordRules, Outpost/Blade): the trigger swings it, and what it does is there, not here
	label: string, name: string, slot: string, kit: string?, -- kit: its folder in ReplicatedStorage.Assets; nil: the TC-16's own model
	price: number?, -- points, once; nil: everybody has it
	damage: number, rate: number, mag: number, reload: number, auto: boolean, -- a hit's, shots a second, rounds, seconds
	carry: number?, -- a launcher: all the rockets you have, the one in the tube too
	move: number, -- how fast you walk with it in hand, 1 is the usual
	far: { near: number, away: number, least: number }?, -- full damage up to `near` studs, `least` of it from `away` on
	armor: number?, -- times the damage to a tank, for a gun that is made for it
	lines: { string }, up: { [string]: number }, -- its upgrades in the shop's order, and what one level adds
	speed: number, drop: number, blast: number?, -- the bolt's flight (studs a second, and its fall); blast: studs, for a round that bursts
	spread: Spread, zoom: number, -- zoom: the field of view aimed, as a share of the usual
	steady: number, -- how fast it comes up to your eye; heavier is slower
	shot: string, voice: number, -- the recordings of its shot (Outpost/GunSound), and their pitch
	flash: string, -- the kind of flash at its muzzle (Outpost/Muzzle)
	kick: number, -- how much the gun moves in your hands, 1 is the most any gun does
	hold: Hold?, muzzle: Vector3?,
	takes: string?, -- its other reloads (ReloadTakes)
	motion: { load: string, at: Vector3, out: Vector3, turn: Vector3, back: { [string]: number }, wheel: Vector3?, wheelStep: number?, spin: number? }?,
	chest: CFrame?, body: CFrame?, -- for the others: how it sits against the chest, and on the tool
}

local V = Vector3.new
Arsenal.SLOTS = { "Primary", "Secondary", "Launcher" }
Arsenal.GUNS = {
	TC16 = {
		label = "TC-16", name = "Heavy plasma gun", slot = "Primary",
		price = 1000, damage = 34, rate = 2.6, mag = 30, reload = 2.2, auto = true, speed = 550, drop = 6,
		move = 0.9, far = { near = 100, away = 220, least = 0.6 }, armor = 2,
		lines = { "Damage", "FireRate", "Reload" }, up = { Damage = 5, FireRate = 0.2, Reload = -0.16 },
		spread = { hip = 2, aim = 0.4, grow = 0.35, most = 1.6 }, zoom = 0.78, steady = 10, shot = "Heavy", voice = 1, flash = "Bloom", kick = 0.5,
	},
	AR01 = {
		label = "AR-01", name = "Riptide rifle", slot = "Primary", kit = "GunAR01",
		damage = 13, rate = 7, mag = 30, reload = 1.7, auto = true, speed = 620, drop = 5,
		move = 1, far = { near = 150, away = 280, least = 0.75 },
		lines = { "Damage", "Ammo", "Aim" }, up = { Damage = 2.5, Ammo = 4, Aim = -0.1 },
		spread = { hip = 1.5, aim = 0.18, grow = 0.2, most = 1.8 }, zoom = 0.7, steady = 14, shot = "Rifle", voice = 1.07, flash = "Needle", kick = 0.3,
		hold = { dot = true, hip = V(0, 0, 0), sight = V(0, 0.31, -0.3), eye = 0.75, grip = V(-0.02, 0.12, 0), fore = V(0, 0.02, 0), grab = V(0, -0.1, 0.7), pull = V(-0.22, 0.12, 0.42) },
		muzzle = V(0, 0.026, -1.95), takes = "AR01",
		motion = { load = "Mag", at = V(0, -0.43, -0.53), out = V(-0.1, -1, 0.12), turn = V(7, 0, -17), back = { Muzzle = 0.035, Bolt = 0.09 } },
	},
	LMG03 = {
		label = "LMG-03", name = "Undertow drum gun", slot = "Primary", kit = "GunLMG03",
		price = 700, damage = 11, rate = 9, mag = 100, reload = 3.2, auto = true, speed = 560, drop = 6,
		move = 0.85, far = { near = 80, away = 180, least = 0.5 },
		lines = { "Damage", "Reload", "Aim" }, up = { Damage = 2.5, Reload = -0.3, Aim = -0.1 },
		spread = { hip = 2.8, aim = 0.6, grow = 0.16, most = 2.2 }, zoom = 0.76, steady = 9, shot = "Rifle", voice = 0.88, flash = "Fork", kick = 0.4,
		hold = { hip = V(0, 0, 0), sight = V(0, 0.316, 0.1), eye = 0.75, grip = V(-0.02, 0.1, 0), fore = V(0, 0.02, -0.1), grab = V(-0.1, -0.15, 0.75), pull = V(-0.22, 0.12, 0.16) },
		muzzle = V(0, -0.025, -2.42), takes = "LMG03",
		motion = { load = "Drum", at = V(0, -0.26, -0.5), out = V(-0.55, -1, 0.05), turn = V(4, 4, -14), back = { Muzzle = 0.05, Bolt = 0.1 }, wheel = V(0, -0.258, -0.498), wheelStep = 22.5 },
	},
	P02 = {
		label = "P-02", name = "Skipper pistol", slot = "Secondary", kit = "GunP02",
		damage = 20, rate = 4, mag = 12, reload = 1.2, auto = false, speed = 480, drop = 7,
		move = 1.1, far = { near = 45, away = 120, least = 0.4 },
		lines = { "Damage", "Ammo", "Reload" }, up = { Damage = 3.5, Ammo = 2, Reload = -0.1 },
		spread = { hip = 1.3, aim = 0.3, grow = 0.5, most = 1.8 }, zoom = 0.85, steady = 18, shot = "Pistol", voice = 1.05, flash = "Short", kick = 0.6,
		hold = { hip = V(-0.12, 0.06, -0.1), sight = V(0, 0.262, 0.04), eye = 1.35, grip = V(-0.02, 0.2, -0.02), fore = V(-0.22, 0.06, 1.02), grab = V(-0.05, -0.35, 1.2), rack = V(-0.24, 0.36, 1.52) },
		muzzle = V(0, -0.017, -1.08), takes = "P02",
		motion = { load = "Mag", at = V(0, -0.41, 0.15), out = V(0, -0.9, 0.28), turn = V(16, 0, -12), back = { Slide = 0.13, Muzzle = 0.02 } },
		chest = CFrame.new(-0.12, 0.05, -0.55),
	},
	SWORD = {
		label = "SW-05", name = "Plasma sword", slot = "Primary", also = "Secondary", melee = true,
		damage = 60, rate = 3.3, mag = 1, reload = 1, auto = true, speed = 1, drop = 0, -- damage, rate and far are for the shop's bars
		move = 1.1, far = { near = 11, away = 13, least = 1 },
		lines = {}, up = {},
		spread = { hip = 1, aim = 0.2, grow = 0, most = 0 }, zoom = 1, steady = 14, shot = "Pistol", voice = 1, flash = "Short", kick = 0,
	},
	RL04 = {
		label = "RL-04", name = "Breaker launcher", slot = "Launcher", kit = "GunRL04",
		price = 500, damage = 110, rate = 2, mag = 1, reload = 2.9, carry = 4, auto = false, speed = 170, drop = 12, blast = 13,
		move = 0.82,
		lines = { "Damage", "Reload", "Carry" }, up = { Damage = 13, Reload = -0.25, Carry = 1 },
		spread = { hip = 1.4, aim = 0.1, grow = 0, most = 0 }, zoom = 0.62, steady = 7, shot = "Launcher", voice = 0.85, flash = "Rocket", kick = 1,
		hold = { hip = V(0.06, 0.12, 0.1), sight = V(-0.55, 0.44, -0.4), eye = 0.9, grip = V(0, 0.05, 0), fore = V(0, -0.04, 0.43), grab = V(-0.55, 0.55, 0.5) },
		muzzle = V(0, 0.105, -1.88), takes = "RL04",
		motion = { load = "Cell", at = V(-0.2, 0.13, -0.84), out = V(-0.9, -0.55, 0.15), turn = V(3, -9, 9), back = { Muzzle = 0.06 }, spin = 45 },
		chest = CFrame.new(0.05, 0.42, 0.25),
	},
} :: { [string]: Gun }
Arsenal.START = { Primary = "AR01", Secondary = "P02" } :: { [string]: string } -- free; there is no free launcher

function Arsenal.fits(gun: Gun, slot: string): boolean
	return gun.slot == slot or gun.also == slot
end

-- What sits in each slot; a slot can be empty. chosen: the save's Loadout, which may name guns that are gone. bought: its Purchases.
function Arsenal.loadout(chosen: any, bought: any): { [string]: string }
	local out = table.clone(Arsenal.START)
	for _, slot in Arsenal.SLOTS do
		local id = type(chosen) == "table" and chosen[slot]
		local gun = if type(id) == "string" then Arsenal.GUNS[id] else nil
		if gun and Arsenal.fits(gun, slot) and (slot == gun.slot or out[gun.slot] ~= id) and ( -- never in two slots at once
			gun.price == nil or type(bought) == "table" and bought[id] == true
		) then
			out[slot] = id
		end
	end
	return out
end

-- What a burst does this far from its middle: 40% of it at the edge, nothing past it.
function Arsenal.burst(damage: number, away: number, radius: number): number
	return if away > radius then 0 else damage * (1 - 0.6 * away / radius)
end

return Arsenal
