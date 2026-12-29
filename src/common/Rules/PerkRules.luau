--!strict
-- Power-ups for one mission: each time the threat rises you pick one of three. Gone when you are home. Pure; what they do is in
-- server/Perks. Player attributes: Perks (the names you have, commas between), PerkOffer (the three to pick from), PerkEnd (RunTime when
-- the first of them is taken for you). All numbers are first guesses.
local PerkRules = {}

PerkRules.TIME = 20 -- mission seconds to pick
PerkRules.OFFER = 3

PerkRules.HEAD = { damage = 70, radius = 13 }
PerkRules.STRIKE = { every = 8, bombs = 3, damage = 90, radius = 11, far = 140 }
PerkRules.ARC = { chance = 0.3, share = 0.6, reach = 24, jumps = 2 }
PerkRules.HEAL = 10
PerkRules.OVER = 1.25
PerkRules.SLIDE = 3 -- seconds between two reloads by sliding
PerkRules.HOLD = 3 -- seconds more for a chain
PerkRules.LOOT = 2

export type Perk = { id: string, icon: string, word: string, line: string }
PerkRules.LIST = {
	{ id = "Head", icon = "crosshairs", word = "HOT HEADS", line = "Headshot kills explode" },
	{ id = "Strike", icon = "rocket", word = "AIR MAIL", line = `Every {PerkRules.STRIKE.every}th kill drops bombs` },
	{ id = "Slide", icon = "arrow-rotate-right", word = "SLICK HANDS", line = "Sliding reloads your gun" },
	{ id = "Arc", icon = "lightning-bolt", word = "LIVE WIRE", line = "Bullets can jump to more enemies" },
	{ id = "Heal", icon = "heart-pulse", word = "SECOND WIND", line = "Every kill heals you" },
	{ id = "Over", icon = "arrow-large-up", word = "OVERCHARGE", line = "Your guns hit 25% harder" },
	{ id = "Loot", icon = "cube", word = "DEEP POCKETS", line = "Double loot from big enemies" },
	{ id = "Hold", icon = "clock", word = "KEEP IT GOING", line = "Kill chains last longer" },
} :: { Perk }

local byId: { [string]: Perk } = {}
for _, perk in PerkRules.LIST do
	byId[perk.id] = perk
end
function PerkRules.get(id: string): Perk?
	return byId[id]
end

function PerkRules.split(list: any): { string }
	return if type(list) == "string" and list ~= "" then string.split(list, ",") else {}
end

function PerkRules.has(player: Instance, id: string): boolean
	return table.find(PerkRules.split(player:GetAttribute("Perks")), id) ~= nil
end

-- Some you don't have yet, never the same twice. roll: 0 up to 1.
function PerkRules.offer(owned: { string }, roll: () -> number): { string }
	local left = {}
	for _, perk in PerkRules.LIST do
		if not table.find(owned, perk.id) then
			table.insert(left, perk.id)
		end
	end
	local out = {}
	while #out < PerkRules.OFFER and #left > 0 do
		table.insert(out, table.remove(left, 1 + math.floor(roll() * #left)) :: string)
	end
	return out
end

return table.freeze(PerkRules)
