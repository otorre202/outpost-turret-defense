--!strict
-- What bursts out of the big ones: glowing pieces that fly to you. The server puts them in your haul the moment the enemy falls; the
-- pieces are how you see it (Outpost/Loot.client). Pure. All numbers are first guesses.
local LootRules = {}

export type Loot = { pieces: number, points: number, xenite: number } -- points: each piece
LootRules.OF = {
	Elite = { pieces = 6, points = 3, xenite = 0 }, -- on top of what the kill pays
	Gold = { pieces = 18, points = 8, xenite = 2 },
	Core = { pieces = 8, points = 5, xenite = 0 }, -- one of the crawler's reactors
	Boss = { pieces = 32, points = 10, xenite = 4 },
} :: { [string]: Loot }

-- The golden trooper doesn't fight, it runs. Mission seconds from one to the next.
LootRules.GOLD_FROM, LootRules.GOLD_EVERY, LootRules.GOLD_MORE = 150, 150, 120
LootRules.GOLD_SPEED, LootRules.GOLD_HEALTH = 15, 2.2 -- you run 24; times a trooper's health

function LootRules.gold(after: number, roll: number): number
	return after + LootRules.GOLD_EVERY + LootRules.GOLD_MORE * roll
end

-- times: 2 with the right power-up.
function LootRules.of(kind: string, times: number): Loot
	local l = LootRules.OF[kind]
	return { pieces = l.pieces, points = l.points * times, xenite = l.xenite * times }
end

-- ===== a piece's way, t seconds after it came out
LootRules.UP, LootRules.HOLD, LootRules.FLY = 0.55, 0.25, 0.45
-- Out and down to the ground, then to you, faster and faster. Returns where it is, and whether you have it.
function LootRules.path(from: Vector3, rest: Vector3, you: Vector3, t: number): (Vector3, boolean)
	if t < LootRules.UP then
		local u = t / LootRules.UP
		return from:Lerp(rest, u) + Vector3.new(0, 4 * 5 * u * (1 - u), 0), false
	end
	local u = math.clamp((t - LootRules.UP - LootRules.HOLD) / LootRules.FLY, 0, 1)
	return rest:Lerp(you, u * u) + Vector3.new(0, 3 * u * (1 - u), 0), u >= 1
end

return table.freeze(LootRules)
