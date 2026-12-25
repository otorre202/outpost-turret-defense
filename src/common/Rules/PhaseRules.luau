--!strict
-- Pure rules for the mission flow; PhaseService does the side effects.
-- Phase: "Ship" (nobody is down there), "Deploying" (pods falling), "OnPlanet", "Extracting" (the craft home is called).
local PhaseRules = {}

PhaseRules.BOARDING = 20 -- seconds the others have to board once somebody is in a pod; then it goes without them

-- True when at least one player is present and every present player is ready.
-- Ready flags of players who left are ignored.
function PhaseRules.allReady(ready: { [number]: boolean }, userIds: { number }): boolean
	if #userIds == 0 then
		return false
	end
	for _, id in userIds do
		if not ready[id] then
			return false
		end
	end
	return true
end

-- What pressing Deploy does. Aboard together, players ready up and drop together. With a partner already down there you
-- drop to them at once, but only if you haven't been down in this mission (owner, 2026-12-21: no second payout).
function PhaseRules.deploy(phase: string, beenDown: boolean): "ready" | "join" | "wait"
	if phase == "Ship" then
		return "ready"
	end
	return if beenDown then "wait" else "join"
end

return PhaseRules
