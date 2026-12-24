--!strict
-- Every gun you can carry. One gun per slot; which one sits in the Primary slot is chosen at the Gun Locker and saved.
-- Numbers are shares of the TC-16's (GunneryConfig), so the upgrades bought at the gunsmith count for every gun. All first guesses.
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
}
export type Gun = {
	label: string, name: string, slot: string, kit: string?, -- kit: its folder in ReplicatedStorage.Assets; nil: the TC-16's own model
	power: number, pace: number, mag: number, reload: number, auto: boolean, -- damage, seconds between shots, rounds, seconds to reload
	speed: number, drop: number, blast: number?, -- the bolt's flight (studs a second, and its fall); blast: studs, for a round that bursts
	spread: Spread, zoom: number, -- zoom: the field of view aimed, as a share of the usual
	steady: number, -- how fast it comes up to your eye; heavier is slower
	voice: number, -- the pitch of its shot
	kick: number, -- how much the gun moves in your hands, 1 is the most any gun does
	hold: Hold?, muzzle: Vector3?,
	motion: { load: string, out: Vector3, turn: Vector3, back: { [string]: number }, wheel: Vector3?, wheelStep: number?, spin: number? }?,
	carry: CFrame?, body: CFrame?, -- for the others: how it sits against the chest, and on the tool
}

local V = Vector3.new
Arsenal.SLOTS = { "Primary", "Secondary", "Launcher" }
Arsenal.GUNS = {
	TC16 = {
		label = "TC-16", name = "Heavy plasma gun", slot = "Primary",
		power = 1, pace = 1, mag = 1, reload = 1, auto = true, speed = 550, drop = 6,
		spread = { hip = 1.6, aim = 0.35, grow = 0.35, most = 1.6 }, zoom = 0.78, steady = 10, voice = 1, kick = 0.5,
	},
	AR01 = {
		label = "AR-01", name = "Riptide rifle", slot = "Primary", kit = "GunAR01",
		power = 0.5, pace = 0.44, mag = 0.75, reload = 0.95, auto = true, speed = 620, drop = 5,
		spread = { hip = 1.9, aim = 0.22, grow = 0.2, most = 1.8 }, zoom = 0.7, steady = 14, voice = 1.18, kick = 0.3,
		hold = { hip = V(0, 0, 0), sight = V(0, 0.31, -0.3), eye = 0.75, grip = V(-0.02, 0.12, 0), fore = V(0, 0.02, 0), grab = V(0, -0.1, 0.7), pull = V(-0.22, 0.12, 0.42) },
		muzzle = V(0, 0.026, -1.95),
		motion = { load = "Mag", out = V(-0.1, -1, 0.12), turn = V(7, 0, -17), back = { Muzzle = 0.035, Bolt = 0.09 } },
	},
	LMG03 = {
		label = "LMG-03", name = "Undertow drum gun", slot = "Primary", kit = "GunLMG03",
		power = 0.52, pace = 0.4, mag = 1.5, reload = 1.75, auto = true, speed = 560, drop = 6,
		spread = { hip = 2.8, aim = 0.6, grow = 0.16, most = 2.2 }, zoom = 0.76, steady = 9, voice = 0.9, kick = 0.4,
		hold = { hip = V(0, 0, 0), sight = V(0, 0.355, 0.1), eye = 0.75, grip = V(-0.02, 0.1, 0), fore = V(0, 0.02, -0.1), grab = V(-0.1, -0.15, 0.75), pull = V(-0.22, 0.12, 0.16) },
		muzzle = V(0, -0.025, -2.42),
		motion = { load = "Drum", out = V(-0.55, -1, 0.05), turn = V(4, 4, -14), back = { Muzzle = 0.05, Bolt = 0.1 }, wheel = V(0, -0.258, -0.498), wheelStep = 22.5 },
	},
	P02 = {
		label = "P-02", name = "Skipper pistol", slot = "Secondary", kit = "GunP02",
		power = 1.1, pace = 0.8, mag = 0.35, reload = 0.72, auto = false, speed = 480, drop = 7,
		spread = { hip = 1.3, aim = 0.3, grow = 0.5, most = 1.8 }, zoom = 0.85, steady = 18, voice = 1.4, kick = 0.6,
		hold = { hip = V(-0.12, 0.06, -0.1), sight = V(0, 0.262, 0.04), eye = 1.35, grip = V(-0.02, 0.2, -0.02), fore = V(-0.22, 0.06, 1.02), grab = V(-0.05, -0.35, 1.2) },
		muzzle = V(0, -0.017, -1.08),
		motion = { load = "Mag", out = V(0, -0.9, 0.28), turn = V(16, 0, -12), back = { Slide = 0.13, Muzzle = 0.02 } },
		carry = CFrame.new(-0.12, 0.05, -0.55),
	},
	RL04 = {
		label = "RL-04", name = "Breaker launcher", slot = "Launcher", kit = "GunRL04",
		power = 9, pace = 1.4, mag = 0, reload = 1.6, auto = false, speed = 170, drop = 12, blast = 13, -- mag 0: always one
		spread = { hip = 1.4, aim = 0.1, grow = 0, most = 0 }, zoom = 0.62, steady = 7, voice = 0.55, kick = 1,
		hold = { hip = V(0.06, 0.12, 0.1), sight = V(-0.55, 0.44, -0.4), eye = 0.9, grip = V(0, 0.05, 0), fore = V(0, -0.04, 0.43), grab = V(-0.55, 0.55, 0.5) },
		muzzle = V(0, 0.105, -1.88),
		motion = { load = "Cell", out = V(-0.9, -0.55, 0.15), turn = V(3, -9, 9), back = { Muzzle = 0.06 }, spin = 45 },
		carry = CFrame.new(0.05, 0.42, 0.25),
	},
} :: { [string]: Gun }
Arsenal.START = { Primary = "TC16", Secondary = "P02", Launcher = "RL04" }

-- What sits in each slot. chosen: the save's Loadout, which may name guns that are gone.
function Arsenal.loadout(chosen: any): { [string]: string }
	local out = table.clone(Arsenal.START)
	for _, slot in Arsenal.SLOTS do
		local id = type(chosen) == "table" and chosen[slot]
		local gun = if type(id) == "string" then Arsenal.GUNS[id] else nil
		if gun and gun.slot == slot then
			out[slot] = id
		end
	end
	return out
end

function Arsenal.rounds(id: string, base: number): number
	return math.max(1, math.floor(base * Arsenal.GUNS[id].mag + 0.5))
end

-- What a burst does this far from its middle: 40% of it at the edge, nothing past it.
function Arsenal.burst(damage: number, away: number, radius: number): number
	return if away > radius then 0 else damage * (1 - 0.6 * away / radius)
end

return Arsenal
