--!strict
-- The four classes (owner, 2026-12-24: like Battlefield's, made for this game; bonuses only, a class never locks a gun or a turret away).
-- Each is better with one gun, has one strength, and one gadget (Q). You pick one aboard; the player attribute Class says which. Pure.
-- All numbers are first guesses.
local ClassRules = {}

export type Class = {
	gun: string, perk: { [string]: number }, -- the gun it is good with (Arsenal), and what its stats are times (GunRules)
	gadget: string,
	armor: number?, -- suit armor a kill gives back
	power: number?, -- times how long its turrets run
	lifts: number?, wakes: number?, -- times as fast at getting a partner up, and the health they get up with, as a share
	calls: number?, -- times the wait for the Guardian and the air strikes
}
ClassRules.START = "Raider"
ClassRules.CLASSES = table.freeze({
	Raider = table.freeze({ gun = "AR01", perk = { Reload = 0.75 }, gadget = "Stim", armor = 5 }),
	Engineer = table.freeze({ gun = "TC16", perk = { Ammo = 1.4 }, gadget = "Repair", power = 1.5 }),
	Corpsman = table.freeze({ gun = "LMG03", perk = { Aim = 0.7 }, gadget = "Aid", lifts = 2, wakes = 0.8 }),
	Scout = table.freeze({ gun = "P02", perk = { Damage = 1.3 }, gadget = "Sensor", calls = 0.75 }),
}) :: { [string]: Class }

-- every: seconds until you can use it again. lasts: seconds it works.
ClassRules.GADGETS = table.freeze({
	Stim = { every = 60, lasts = 10, heals = 60, over = 5, legs = 1.2 }, -- health over the first `over` seconds, all the armor at once, and faster legs
	Repair = { every = 45, lasts = 2, reach = 16, health = 0.5, power = 30 }, -- studs; a share of its full health; seconds on its power cell
	Aid = { every = 75, lasts = 15, reach = 14, heals = 8 }, -- studs round the box; health a second
	Sensor = { every = 45, lasts = 12, reach = 130 }, -- studs round where you used it
}) :: { [string]: { every: number, lasts: number, reach: number?, heals: number?, over: number?, legs: number?, health: number?, power: number? } }

function ClassRules.of(player: Instance): Class
	return ClassRules.CLASSES[(player:GetAttribute("Class") :: string?) or ""] or ClassRules.CLASSES[ClassRules.START]
end

-- What this class makes of one stat of one gun: times this.
function ClassRules.gun(player: Instance, id: string, stat: string): number
	local class = ClassRules.of(player)
	return if class.gun == id then class.perk[stat] or 1 else 1
end

return table.freeze(ClassRules)
