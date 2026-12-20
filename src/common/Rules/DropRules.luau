--!strict
-- Capsule drop rules (spec: docs/superpowers/specs/2026-12-16-capsule-drop-intro-design.md).
-- Pure: no services, so the server, the client and the tests share one source of truth.
local DropRules = {}

export type Kind = "full" | "short"
export type Reason = "join" | "restart"

-- Seconds from drop start to landing. Full follows the user's 12 s shot list.
DropRules.DURATION = table.freeze({ full = 12, short = 3 })
-- Hard limit: control comes back by then, whatever fails on the client.
DropRules.MAX_WAIT = 15

-- First drop ever is always full. After that, joining mid-wave or "Play again" is short.
function DropRules.kind(seenIntro: boolean, reason: Reason, phase: string): Kind
	if not seenIntro then
		return "full"
	end
	if reason == "restart" or phase == "Wave" then
		return "short"
	end
	return "full"
end

-- Only the very first drop must be watched.
function DropRules.canSkip(seenIntro: boolean): boolean
	return seenIntro
end

-- Lowest free landing spot; wraps to 1 when every spot is taken (or none exist).
function DropRules.landingIndex(taken: { [number]: boolean }, count: number): number
	for i = 1, count do
		if not taken[i] then
			return i
		end
	end
	return 1
end

return table.freeze(DropRules)
