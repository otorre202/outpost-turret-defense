--!strict
return function(Shared: any)
	local Timing = require(Shared.Rules.Timing) :: any
	-- A fake clock: wait(dt) advances `now` and runs a per-step hook.
	local function fake(onStep: ((number) -> ())?)
		local clock = { now = 0 }
		function clock.wait(dt: number)
			clock.now += dt
			if onStep then
				onStep(clock.now)
			end
		end
		return clock
	end
	return {
		["activeWait returns true after the full unpaused time"] = function(t)
			local c = fake()
			t.eq(Timing.activeWait(1.3, function() return false end, function() return false end, c.wait), true)
			t.near(c.now, 1.3, 1e-6)
		end,
		["activeWait returns false as soon as it is cancelled"] = function(t)
			local cancelled = false
			local c = fake(function(now) if now >= 0.5 then cancelled = true end end)
			t.eq(Timing.activeWait(2, function() return cancelled end, function() return false end, c.wait), false)
			t.ok(c.now < 1, "stopped early")
		end,
		["activeWait does not count paused time"] = function(t)
			local c = fake()
			local function paused() return c.now < 1 end -- paused for the first second
			t.eq(Timing.activeWait(0.5, function() return false end, paused, c.wait), true)
			t.ok(c.now >= 1.5 - 1e-6, "waited through the pause")
		end,
	}
end
