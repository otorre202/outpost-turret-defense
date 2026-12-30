--!strict
-- The second and third way each gun is reloaded (owner's spec, 2026-12-25); the first is GunMotion's own. Keys are { share of the reload, place,
-- turn in degrees }, in the gun's space, for a piece from where it sits in the gun. The new one is home at GunMotion.HOME in all of them,
-- and the ammunition and the time are the same: only the way there differs, and what you hear on it (BEATS).
local ReloadTakes = {}

export type Key = { any }
export type Take = {
	gun: { Key }, -- the gun, hands and all
	old: { Key }, -- the spent one, from when it comes loose to when it is out of sight
	new: { Key }, -- the fresh one, from when it comes into sight to when it is home
	away: { Key }?, -- the spent one after that, if it is still in your hand
	hand: { Key }, -- the left one: fore, old, new, away or pull (GunMotion's places), or a place of its own; then how it is turned, and moved from there
	bolt: { Key }?, -- 0 to 1: how far it, or the slide, is pulled back
}

local V = Vector3.new
local O = Vector3.zero

ReloadTakes.TAKES = {
	AR01 = {
		B = { -- empty: a flick of the wrist throws it out, a slap, and the palm lets the bolt go
			gun = { { 0, O, O }, { 0.1, V(-0.06, 0.09, 0.04), V(9, 0, -32) }, { 0.17, V(-0.08, 0.11, 0.04), V(11, 4, -46) }, { 0.23, V(-0.01, 0.06, 0.02), V(4, -5, -4) }, { 0.34, V(-0.06, 0.09, 0.03), V(9, 0, -22) }, { 0.63, V(-0.06, 0.09, 0.03), V(9, 0, -20) }, { 0.66, V(-0.06, 0.145, 0.03), V(12, 0, -18) }, { 0.71, V(-0.05, 0.08, 0.03), V(7, 0, -18) }, { 0.75, V(-0.03, 0.07, 0.06), V(6, 3, -13) }, { 0.8, V(-0.04, 0.06, 0.02), V(5, 0, -14) }, { 1, O, O } },
			old = { { 0.18, O, O }, { 0.22, V(-0.1, -0.35, 0), V(0, 0, -14) }, { 0.35, V(-1.3, -1.5, 0.1), V(30, 0, -170) } },
			new = { { 0.42, V(-0.35, -1.2, 0.5), V(-28, 0, 20) }, { 0.58, V(0, -0.24, 0.03), V(-6, 0, 0) }, { 0.65, O, O } },
			hand = { { 0, "fore" }, { 0.06, "fore" }, { 0.24, V(-0.2, -1.3, 1) }, { 0.42, "new" }, { 0.67, "new" }, { 0.74, "pull", V(0, 0, -40) }, { 0.78, "pull", V(0, 0, -40) }, { 0.95, "fore" } },
			bolt = { { 0, 0 }, { 0.04, 1 }, { 0.74, 1 }, { 0.76, 0 } },
		},
		C = { -- up to your face, both in one hand, and they change places
			gun = { { 0, O, O }, { 0.14, V(-0.12, 0.17, 0.2), V(17, 13, -14) }, { 0.63, V(-0.12, 0.17, 0.2), V(16, 12, -12) }, { 0.66, V(-0.12, 0.215, 0.2), V(19, 12, -11) }, { 0.73, V(-0.11, 0.16, 0.19), V(15, 11, -11) }, { 0.95, O, O }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.31, V(0, -0.62, 0.03), O }, { 0.44, V(0.26, -0.64, 0.03), V(0, 0, -6) }, { 0.6, V(0.26, -0.28, 0.03), V(0, 0, -6) }, { 0.65, V(0.26, -0.18, 0.03), V(0, 0, -6) } },
			new = { { 0.07, V(-0.3, -1.3, 0.5), V(-20, 0, 10) }, { 0.17, V(-0.26, -0.06, 0.03), V(0, 0, 6) }, { 0.31, V(-0.26, -0.66, 0.03), V(0, 0, 6) }, { 0.44, V(0, -0.62, 0.03), O }, { 0.6, V(0, -0.12, 0.02), O }, { 0.65, O, O } },
			away = { { 0.65, V(0.26, -0.18, 0.03), V(0, 0, -6) }, { 0.7, V(0.22, -0.3, 0.05), V(0, 0, -8) }, { 0.82, V(-0.1, -1.5, 0.6), V(-20, 0, 20) } },
			hand = { { 0, "fore" }, { 0.07, V(-0.3, -1.3, 1.2) }, { 0.12, "new" }, { 0.68, "new" }, { 0.71, "away" }, { 0.8, "away" }, { 0.96, "fore" } },
		},
	},
	LMG03 = {
		B = { -- empty: leaned over, the drum falls off, the next one is rolled in and turned until it catches; the bolt twice
			gun = { { 0, O, O }, { 0.13, V(-0.06, 0.2, 0.02), V(9, 8, -40) }, { 0.2, V(-0.06, 0.18, 0.02), V(9, 8, -46) }, { 0.62, V(-0.06, 0.19, 0.02), V(9, 8, -42) }, { 0.655, V(-0.02, 0.2, 0.02), V(10, 9, -39) }, { 0.76, V(-0.05, 0.11, 0.03), V(6, 4, -18) }, { 0.8, V(-0.05, 0.07, 0.07), V(6, 4, -18) }, { 0.83, V(-0.05, 0.08, 0.02), V(5, 4, -18) }, { 0.86, V(-0.05, 0.07, 0.07), V(6, 4, -16) }, { 0.89, V(-0.04, 0.05, 0.02), V(4, 2, -12) }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.23, V(-0.05, -0.45, 0), V(15, 0, 0) }, { 0.35, V(0.3, -1.6, 0.1), V(110, 0, 30) } },
			new = { { 0.42, V(-0.3, -1.4, 0.6), V(90, 0, 0) }, { 0.58, V(0, -0.2, 0.05), V(90, 0, 0) }, { 0.65, O, V(90, 0, 0) }, { 0.74, O, O } },
			hand = { { 0, "fore" }, { 0.06, "fore" }, { 0.24, V(-0.6, -1.2, 1.2) }, { 0.36, V(-0.3, -1.4, 1.2) }, { 0.42, "new" }, { 0.72, "new" }, { 0.775, "pull" }, { 0.88, "pull" }, { 0.98, "fore" } },
			bolt = { { 0.775, 0 }, { 0.8, 1 }, { 0.825, 0 }, { 0.835, 0 }, { 0.86, 1 }, { 0.88, 0 } },
		},
		C = { -- the stock under your arm, the muzzle up, and one hard slap
			gun = { { 0, O, O }, { 0.14, V(0.02, 0.02, 0.2), V(26, 9, -12) }, { 0.62, V(0.02, 0.02, 0.2), V(24, 9, -12) }, { 0.66, V(0.02, 0.05, 0.2), V(26, 9, -11) }, { 0.735, V(0.02, 0.02, 0.2), V(23, 9, -11) }, { 0.76, V(0.02, 0.1, 0.19), V(29, 9, -9) }, { 0.83, V(0.02, 0.03, 0.17), V(20, 7, -9) }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.23, V(-0.05, -0.32, 0.02), O }, { 0.35, V(-0.55, -1.2, 0.2), V(-20, 0, 25) } },
			new = { { 0.42, V(-0.5, -1.2, 0.3), V(-20, 0, 25) }, { 0.59, V(0, -0.2, 0.03), O }, { 0.65, O, O } },
			hand = { { 0, "fore" }, { 0.16, "old" }, { 0.34, "old" }, { 0.43, "new" }, { 0.66, "new" }, { 0.71, V(-0.15, -0.6, 0.8), V(-20, 0, 10) }, { 0.748, V(-0.1, -0.12, 0.75), V(-20, 0, 10) }, { 0.79, V(-0.1, -0.15, 0.75), V(-20, 0, 10) }, { 0.95, "fore" } },
		},
	},
	P02 = {
		B = { -- empty: a flick drops it, and the open slide is slapped shut
			gun = { { 0, O, O }, { 0.09, V(-0.06, 0.14, 0), V(16, -5, 22) }, { 0.17, V(-0.08, 0.2, 0), V(25, -8, 30) }, { 0.23, V(-0.16, 0.17, 0), V(8, 2, -26) }, { 0.36, V(-0.16, 0.21, 0.02), V(19, 4, -15) }, { 0.63, V(-0.16, 0.21, 0.02), V(19, 4, -15) }, { 0.66, V(-0.16, 0.25, 0.02), V(23, 4, -14) }, { 0.72, V(-0.12, 0.13, 0.03), V(12, 4, -8) }, { 0.752, V(-0.11, 0.08, -0.05), V(3, 2, -6) }, { 0.82, V(-0.08, 0.09, 0), V(6, 0, -5) }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.21, V(-0.12, -0.4, 0.1), V(0, 0, -20) }, { 0.35, V(-1.7, -0.9, -0.2), V(50, 0, -200) } },
			new = { { 0.42, V(-1, -0.8, 0.2), V(-10, 0, -30) }, { 0.5, V(-0.6, -0.3, 0.1), V(0, 0, -22) }, { 0.59, V(-0.03, -0.38, 0.1), O }, { 0.65, O, O } },
			hand = { { 0, "fore" }, { 0.05, "fore" }, { 0.24, V(-0.3, -1.2, 1.6) }, { 0.42, "new" }, { 0.66, "new" }, { 0.71, V(-0.3, 0.3, 1.65), V(40, -40, 0) }, { 0.752, "pull", V(40, -40, 0) }, { 0.79, "pull", V(40, -40, 0) }, { 0.95, "fore" } },
			bolt = { { 0, 0 }, { 0.04, 1 }, { 0.74, 1 }, { 0.755, 0 } },
		},
		C = { -- in to your chest, pressed home, and the slide racked by hand
			gun = { { 0, O, O }, { 0.14, V(-0.3, 0.2, 0.2), V(26, 22, -20) }, { 0.62, V(-0.3, 0.2, 0.2), V(26, 22, -20) }, { 0.66, V(-0.3, 0.24, 0.2), V(29, 22, -19) }, { 0.76, V(-0.26, 0.16, 0.15), V(14, 18, -10) }, { 0.83, V(-0.26, 0.16, 0.11), V(13, 18, -10) }, { 0.86, V(-0.25, 0.15, 0.17), V(16, 16, -9) }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.22, V(-0.03, -0.38, 0.1), O }, { 0.35, V(-1.3, -0.7, 0.2), V(-10, 0, -40) } },
			new = { { 0.42, V(-1, -0.7, 0.2), V(-10, 0, -30) }, { 0.5, V(-0.6, -0.2, 0.1), V(0, 0, -22) }, { 0.59, V(-0.03, -0.38, 0.1), O }, { 0.65, O, O } },
			hand = { { 0, "fore" }, { 0.16, "old" }, { 0.34, "old" }, { 0.43, "new" }, { 0.67, "new" }, { 0.755, "pull", V(40, -40, 0) }, { 0.85, "pull", V(40, -40, 0) }, { 0.97, "fore" } },
			bolt = { { 0.765, 0 }, { 0.82, 1 }, { 0.84, 1 }, { 0.86, 0 } },
		},
	},
	RL04 = {
		B = { -- the tube dips, the spent cell pops out by itself, and the palm pushes the next one in
			gun = { { 0, O, O }, { 0.13, V(0.04, 0, 0.02), V(-7, -13, 12) }, { 0.18, V(0.06, 0.03, 0.04), V(-4, -15, 9) }, { 0.26, V(0.04, 0.01, 0.02), V(-6, -13, 12) }, { 0.62, V(0.04, 0.01, 0.02), V(-3, -13, 12) }, { 0.66, V(0.08, 0.01, 0.02), V(-3, -16, 9) }, { 0.76, V(0.04, 0.01, 0.02), V(-1, -11, 9) }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.23, V(-0.4, 0.22, 0.05), V(20, 0, 60) }, { 0.35, V(-1.3, -1, 0.3), V(100, 0, 220) } },
			new = { { 0.42, V(-0.9, -1, 0.7), V(-30, 0, 20) }, { 0.57, V(-0.32, 0, 0), O }, { 0.65, O, O } },
			hand = { { 0, "fore" }, { 0.1, "fore" }, { 0.3, V(-0.7, -0.9, 1.2) }, { 0.42, "new" }, { 0.76, "new" }, { 0.95, "fore" } },
		},
		C = { -- back over your shoulder, in from above, and a twist to lock it
			gun = { { 0, O, O }, { 0.14, V(0.05, -0.03, 0.05), V(4, -16, 17) }, { 0.62, V(0.05, -0.03, 0.05), V(4, -16, 17) }, { 0.66, V(0.05, -0.06, 0.05), V(2, -16, 17) }, { 0.745, V(0.04, -0.03, 0.05), V(4, -14, 10) }, { 0.8, V(0.03, -0.02, 0.04), V(3, -11, 11) }, { 1, O, O } },
			old = { { 0.17, O, O }, { 0.23, V(-0.28, -0.02, 0.02), V(0, 0, 40) }, { 0.35, V(-0.7, -1.5, 0.3), V(60, 0, 160) } },
			new = { { 0.38, V(-1.5, 0.9, 1.3), V(35, 0, 90) }, { 0.57, V(-0.3, 0.14, 0.08), V(0, 0, 90) }, { 0.65, O, V(0, 0, 90) }, { 0.74, O, O } },
			hand = { { 0, "fore" }, { 0.05, "fore" }, { 0.24, V(-2.3, 0.9, 2.4), V(-10, -40, 0) }, { 0.31, V(-2.3, 1.3, 2.4), V(-25, -60, 0) }, { 0.39, "new", V(-25, -60, 0), V(0.24, 0.04, 0) }, { 0.5, "new", V(-20, -58, 0), V(0.24, 0, -0.04) }, { 0.66, "new", V(-5, -50, 0), V(0.16, -0.02, 0) }, { 0.74, "new", V(-5, -50, 50), V(0.1, -0.1, 0) }, { 0.77, "new", V(-5, -50, 50), V(0.1, -0.1, 0) }, { 0.95, "fore" } },
		},
	},
} :: { [string]: { [string]: Take } }

-- The TC-16's motion is baked (GunView), so its other two play it at another pace and hold the gun another way. pace: { share of the reload,
-- how far into the motion }, back a little where it goes wrong. gun: as above, on top of the motion, hands and all.
ReloadTakes.BAKED = {
	B = { -- the drum does not catch: out again a hand's width, and a second, harder slap
		pace = { { 0, 0 }, { 0.2, 0.21 }, { 0.58, 0.6 }, { 0.65, 0.648 }, { 0.7, 0.59 }, { 0.755, 0.655 }, { 0.84, 0.78 }, { 1, 1 } },
		gun = { { 0, O, O }, { 0.13, V(-0.03, 0.05, 0.03), V(3, 4, -13) }, { 0.64, V(-0.03, 0.05, 0.03), V(3, 4, -13) }, { 0.665, V(-0.03, 0.07, 0.03), V(5, 4, -12) }, { 0.71, V(-0.05, 0.02, 0.05), V(0, 6, -17) }, { 0.77, V(-0.02, 0.11, 0.02), V(8, 3, -9) }, { 0.86, V(-0.01, 0.03, 0.01), V(2, 1, -4) }, { 1, O, O } },
	},
	C = { -- muzzle to the sky, the drum ripped off, and the new one turned home
		pace = { { 0, 0 }, { 0.15, 0.21 }, { 0.32, 0.42 }, { 0.56, 0.59 }, { 0.65, 0.65 }, { 0.78, 0.7 }, { 1, 1 } },
		gun = { { 0, O, O }, { 0.13, V(0.02, 0.04, 0.12), V(17, 7, 9) }, { 0.18, V(0.02, 0, 0.14), V(13, 7, 11) }, { 0.26, V(0.02, 0.04, 0.12), V(17, 7, 9) }, { 0.64, V(0.02, 0.04, 0.12), V(16, 7, 9) }, { 0.67, V(0.02, 0.08, 0.12), V(19, 7, 8) }, { 0.76, V(0.02, 0.04, 0.1), V(14, 6, 1) }, { 0.86, V(0, 0.02, 0.05), V(6, 2, -2) }, { 1, O, O } },
	},
}

-- What you hear and when, as shares of the reload like the keys above. The names go with the gun's: ReloadAR01Seat (SoundRecipes).
export type Beat = { any }
local USUAL: { Beat } = { { 0.17, "Catch" }, { 0.21, "Out" }, { 0.3, "Reach" }, { 0.59, "Guide" }, { 0.65, "Seat" }, { 0.745, "Lock" } }
ReloadTakes.BEATS = {
	TC16 = {
		A = USUAL,
		B = { { 0.17, "Catch" }, { 0.2, "Out" }, { 0.3, "Reach" }, { 0.585, "Guide" }, { 0.65, "Tap" }, { 0.755, "Seat" }, { 0.81, "Lock" } },
		C = { { 0.12, "Catch" }, { 0.15, "Out" }, { 0.25, "Reach" }, { 0.565, "Guide" }, { 0.65, "Seat" }, { 0.71, "Turn" }, { 0.8, "Lock" } },
	},
	AR01 = {
		A = { { 0.17, "Catch" }, { 0.21, "Out" }, { 0.3, "Reach" }, { 0.59, "Guide" }, { 0.65, "Seat" }, { 0.785, "Pull" }, { 0.855, "Slam" } },
		B = { { 0.13, "Catch" }, { 0.185, "Out" }, { 0.3, "Reach" }, { 0.585, "Guide" }, { 0.65, "Seat" }, { 0.75, "Slam" } },
		C = { { 0.05, "Reach" }, { 0.17, "Catch" }, { 0.2, "Out" }, { 0.43, "Tap" }, { 0.6, "Guide" }, { 0.65, "Seat" }, { 0.76, "Reach" } },
	},
	LMG03 = {
		A = { { 0.17, "Catch" }, { 0.21, "Out" }, { 0.3, "Reach" }, { 0.59, "Guide" }, { 0.65, "Seat" }, { 0.785, "Pull" }, { 0.855, "Slam" } },
		B = { { 0.15, "Catch" }, { 0.19, "Out" }, { 0.32, "Reach" }, { 0.585, "Guide" }, { 0.65, "Seat" }, { 0.7, "Turn" }, { 0.788, "Pull" }, { 0.82, "Slam" }, { 0.848, "Pull" }, { 0.875, "Slam" } },
		C = { { 0.17, "Catch" }, { 0.2, "Out" }, { 0.34, "Reach" }, { 0.595, "Guide" }, { 0.65, "Tap" }, { 0.748, "Seat" } },
	},
	P02 = {
		A = { { 0.17, "Catch" }, { 0.2, "Out" }, { 0.3, "Reach" }, { 0.59, "Guide" }, { 0.65, "Seat" }, { 0.835, "Slam" } },
		B = { { 0.14, "Catch" }, { 0.18, "Out" }, { 0.3, "Reach" }, { 0.6, "Guide" }, { 0.65, "Seat" }, { 0.752, "Slam" } },
		C = { { 0.17, "Catch" }, { 0.2, "Out" }, { 0.34, "Reach" }, { 0.6, "Guide" }, { 0.65, "Seat" }, { 0.78, "Pull" }, { 0.855, "Slam" } },
	},
	RL04 = {
		A = { { 0.17, "Catch" }, { 0.21, "Out" }, { 0.3, "Reach" }, { 0.59, "Guide" }, { 0.65, "Seat" }, { 0.745, "Lock" } },
		B = { { 0.16, "Vent" }, { 0.19, "Out" }, { 0.32, "Reach" }, { 0.575, "Guide" }, { 0.65, "Seat" }, { 0.745, "Lock" } },
		C = { { 0.16, "Catch" }, { 0.19, "Out" }, { 0.28, "Reach" }, { 0.575, "Guide" }, { 0.65, "Tap" }, { 0.7, "Turn" }, { 0.742, "Seat" }, { 0.77, "Lock" } },
	},
} :: { [string]: { [string]: { Beat } } }

function ReloadTakes.beats(gun: string, take: any): { Beat }
	local own = ReloadTakes.BEATS[gun]
	return if own then own[take] or own.A else USUAL
end

local RARE = 0.25 -- of the reloads with rounds left

-- Which one it is. left: rounds in the gun. single: it holds only one, so there is nothing to go by and it takes them in turn. roll: 0 to 1.
function ReloadTakes.pick(left: number, single: boolean, last: string?, roll: number): string
	if single then
		return if last == "A" then "B" elseif last == "B" then "C" else "A"
	elseif left <= 0 then
		return "B"
	end
	return if roll < RARE and last ~= "C" then "C" else "A"
end

return table.freeze(ReloadTakes)
