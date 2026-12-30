--!strict
-- The six suits (owner's drawings, 2026-12-28), one for every rank: your level opens the next one, points and Xenite from the planet buy
-- it, and it takes more before you do. No Robux in it. In order: you own every one up to your best. Pure.
-- Player attributes: SuitTier (the best you own), SuitShown (the one you look like; 0: the best).
local ArmorRules = {}
local RGB = Color3.fromRGB

export type Suit = { id: string, word: string, line: string, level: number, points: number, xenite: number, armor: number, color: Color3, light: Color3 }
ArmorRules.LIST = table.freeze({
	{ id = "Recruit", word = "RECRUIT", line = "Standard issue. It gets you down there.", level = 1, points = 0, xenite = 0, armor = 25, color = RGB(196, 199, 205), light = RGB(255, 104, 16) },
	{ id = "Specialist", word = "SPECIALIST", line = "White plates and room for everything.", level = 4, points = 800, xenite = 0, armor = 40, color = RGB(214, 218, 224), light = RGB(80, 205, 255) },
	{ id = "Enforcer", word = "ENFORCER", line = "Heavy blue plate and a mask for the ash.", level = 8, points = 2000, xenite = 2, armor = 55, color = RGB(92, 112, 146), light = RGB(80, 215, 255) },
	{ id = "Commando", word = "COMMANDO", line = "They see the horns first.", level = 13, points = 4000, xenite = 6, armor = 70, color = RGB(74, 76, 82), light = RGB(255, 45, 40) },
	{ id = "Titan", word = "TITAN", line = "A walking bunker, trimmed in bronze.", level = 19, points = 7500, xenite = 14, armor = 90, color = RGB(82, 80, 80), light = RGB(255, 140, 24) },
	{ id = "Apex", word = "APEX", line = "Gold wings. There is nothing above it.", level = 26, points = 14000, xenite = 28, armor = 115, color = RGB(206, 152, 66), light = RGB(255, 112, 18) },
}) :: { Suit }

function ArmorRules.tier(n: any): number
	return if type(n) == "number" and n == n then math.clamp(math.floor(n), 1, #ArmorRules.LIST) else 1
end
function ArmorRules.of(player: Instance): Suit
	return ArmorRules.LIST[ArmorRules.tier(player:GetAttribute("SuitTier"))]
end
function ArmorRules.most(player: Instance): number
	return ArmorRules.of(player).armor
end
-- The one you look like.
function ArmorRules.shown(player: Instance): number
	local best, shown = ArmorRules.tier(player:GetAttribute("SuitTier")), player:GetAttribute("SuitShown")
	return if type(shown) == "number" and shown >= 1 and shown <= best then math.floor(shown) else best
end

-- May they buy the next one? The suit, or why not.
function ArmorRules.buy(tier: number, level: number, points: number, xenite: number): (Suit?, string?)
	local suit = ArmorRules.LIST[tier + 1]
	if not suit then
		return nil, "You have the best suit there is."
	elseif level < suit.level then
		return nil, `Reach level {suit.level} first.`
	elseif points < suit.points then
		return nil, "Not enough points."
	elseif xenite < suit.xenite then
		return nil, "Not enough Xenite. Elite enemies drop it."
	end
	return suit, nil
end

return table.freeze(ArmorRules)
