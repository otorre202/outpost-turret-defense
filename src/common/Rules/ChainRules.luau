--!strict
-- Kills in quick succession: every one within WINDOW seconds of the last makes the chain longer, and each link pays a little more into
-- the haul. Pure. All numbers are first guesses.
local ChainRules = {}

ChainRules.WINDOW = 5 -- seconds; the ships bring them in groups, so a group is a chain
ChainRules.LINK, ChainRules.MOST = 2, 20 -- points more a link, and the most one kill can add
ChainRules.TIERS = {
	{ at = 2, word = "DOUBLE KILL" }, { at = 3, word = "TRIPLE KILL" }, { at = 5, word = "KILLING SPREE" },
	{ at = 8, word = "RAMPAGE" }, { at = 12, word = "UNSTOPPABLE" }, { at = 20, word = "ONE-SOLDIER ARMY" },
}
local SCALE = { 0, 2, 4, 7, 9 } -- half tones: five notes that always sound good after each other

-- count: how long the chain was. since: seconds since its last kill.
function ChainRules.add(count: number, since: number, window: number): number
	return if since <= window then count + 1 else 1
end

function ChainRules.bonus(count: number): number
	return math.clamp((count - 1) * ChainRules.LINK, 0, ChainRules.MOST)
end

-- What this kill is called, only when it reaches the name.
function ChainRules.named(count: number): string?
	for _, tier in ChainRules.TIERS do
		if tier.at == count then
			return tier.word
		end
	end
	return nil
end

-- How hot it runs, 0 to 1: the size and the color of the counter.
function ChainRules.heat(count: number): number
	return math.clamp((count - 1) / 11, 0, 1)
end

-- Its note, a step higher each time, two octaves at most.
function ChainRules.pitch(count: number): number
	local step = math.clamp(count - 1, 0, 10)
	return 2 ^ ((SCALE[step % #SCALE + 1] + 12 * (step // #SCALE)) / 12)
end

return table.freeze(ChainRules)
