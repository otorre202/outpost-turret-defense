--!strict
return function(Shared: any)
	local Timing = require(Shared.Rules.Timing) :: any
	-- A fake clock: wait(dt) advances `now`, runs a per-step hook and, like
	-- task.wait, returns the time that really passed (dt * overrun).
	local function fake(onStep: ((number) -> ())?, overrun: number?)
		local clock = { now = 0 }
		function clock.wait(dt: number): number
			local real = dt * (overrun or 1)
			clock.now += real
			if onStep then
				onStep(clock.now)
			end
			return real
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
		["activeWait stays on real time when every wait runs long"] = function(t)
			local c = fake(nil, 1.5)
			local ok, waited = Timing.activeWait(15, function() return false end, function() return false end, c.wait)
			t.eq(ok, true)
			t.near(c.now, 15, 0.16, "real seconds") -- at most one long step late
			t.near(waited, c.now, 1e-6, "reports the real time waited")
		end,
		["activeWait reports only unpaused time"] = function(t)
			local c = fake()
			local _, waited = Timing.activeWait(0.5, function() return false end, function() return c.now < 0.95 end, c.wait)
			t.near(waited, 0.5, 1e-6)
		end,
	}
end
