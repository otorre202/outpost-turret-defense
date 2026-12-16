--!strict
-- Pause-aware waiting. Each caller passes its own cancel and pause checks,
-- so a wait is never cancelled by someone else's counter.
local Timing = {}

local STEP = 0.1

-- Waits `seconds` of unpaused time. Returns false as soon as cancelled().
-- Paused time does not count; after the time is up it also waits out a pause.
function Timing.activeWait(seconds: number, cancelled: () -> boolean, paused: () -> boolean, wait: ((number) -> any)?): boolean
	local w = wait or task.wait
	local left = seconds
	while left > 1e-9 do
		if cancelled() then
			return false
		end
		local step = math.min(STEP, left)
		local wasPaused = paused()
		w(step)
		if not wasPaused then
			left -= step
		end
	end
	while paused() and not cancelled() do
		w(STEP)
	end
	return not cancelled()
end

return Timing
