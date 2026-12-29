--!strict
-- What a soldier's level opens: looks only, never strength. Colors for the suit and the gun's light, what an enemy goes up in, and a
-- title before your name. What you wear is saved (Worn) and mirrored as the player attributes WornSuit, WornGun, WornKill and WornTitle.
-- Pure. "" is the look everybody starts with. No purple: that is nobody's color here (vault: Art direction).
local UnlockRules = {}
local RGB = Color3.fromRGB

export type Look = { kind: string, id: string, level: number, word: string, color: Color3, light: Color3? } -- light: a suit's lamps
UnlockRules.KINDS = { "Suit", "Gun", "Kill", "Title" }
UnlockRules.WORDS = { Suit = "SUIT", Gun = "GUN LIGHT", Kill = "KILL EFFECT", Title = "TITLE" } :: { [string]: string }
UnlockRules.LIST = {
	{ kind = "Gun", id = "Amber", level = 2, word = "Amber gun light", color = RGB(255, 170, 60) },
	{ kind = "Suit", id = "Rust", level = 3, word = "Rust suit", color = RGB(168, 92, 58) },
	{ kind = "Kill", id = "Sparks", level = 4, word = "Golden sparks", color = RGB(255, 200, 80) },
	{ kind = "Title", id = "Veteran", level = 5, word = "Title: Veteran", color = RGB(239, 245, 249) },
	{ kind = "Gun", id = "Acid", level = 6, word = "Acid gun light", color = RGB(150, 255, 70) },
	{ kind = "Suit", id = "Olive", level = 7, word = "Olive suit", color = RGB(112, 122, 72) },
	{ kind = "Kill", id = "Shock", level = 8, word = "Shock burst", color = RGB(110, 225, 255) },
	{ kind = "Title", id = "Ace", level = 9, word = "Title: Ace", color = RGB(120, 230, 165) },
	{ kind = "Suit", id = "Basalt", level = 10, word = "Basalt suit", color = RGB(52, 54, 60), light = RGB(255, 150, 50) },
	{ kind = "Gun", id = "Ice", level = 12, word = "White-hot gun light", color = RGB(235, 250, 255) },
	{ kind = "Kill", id = "Inferno", level = 14, word = "Inferno", color = RGB(255, 110, 40) },
	{ kind = "Title", id = "Legend", level = 16, word = "Title: Legend", color = RGB(255, 190, 72) },
	{ kind = "Suit", id = "Gold", level = 18, word = "Golden suit", color = RGB(226, 170, 62), light = RGB(255, 226, 150) },
	{ kind = "Gun", id = "Gold", level = 20, word = "Golden gun light", color = RGB(255, 205, 70) },
} :: { Look }

function UnlockRules.get(kind: string, id: any): Look?
	for _, look in UnlockRules.LIST do
		if look.kind == kind and look.id == id then
			return look
		end
	end
	return nil
end

function UnlockRules.may(kind: any, id: any, level: number): boolean
	local look = UnlockRules.get(kind, id)
	return if look then level >= look.level else id == "" and table.find(UnlockRules.KINDS, kind) ~= nil
end

-- The next one to look forward to.
function UnlockRules.next(level: number): Look?
	for _, look in UnlockRules.LIST do
		if look.level > level then
			return look
		end
	end
	return nil
end

-- What you got on the way from one level to another.
function UnlockRules.between(from: number, to: number): { Look }
	local out = {}
	for _, look in UnlockRules.LIST do
		if look.level > from and look.level <= to then
			table.insert(out, look)
		end
	end
	return out
end

-- What this player wears of a kind, nil for the look everybody has.
function UnlockRules.worn(player: Instance, kind: string): Look?
	return UnlockRules.get(kind, player:GetAttribute("Worn" .. kind))
end

return table.freeze(UnlockRules)
