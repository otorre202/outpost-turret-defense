--!strict
-- Run rules (spec: docs/superpowers/specs/2026-12-19-ship-extraction-loop-design.md, stakes + planet sections;
-- plan: Obsidian "First playable extraction mission", acceptance checks).
return function(Shared: any)
	local RunRules = require(Shared.Rules.RunRules) :: any

	local function run(haul: number, xenite: number, xp: number)
		local r = RunRules.newRun()
		r.haul, r.xenite, r.xp = haul, xenite, xp
		return r
	end

	return {
		["threat starts at 1, rises every 120 s and caps at 10"] = function(t)
			t.eq(RunRules.threatAt(0), 1)
			t.eq(RunRules.threatAt(119.9), 1)
			t.eq(RunRules.threatAt(120), 2)
			t.eq(RunRules.threatAt(1079.9), 9)
			t.eq(RunRules.threatAt(1080), 10)
			t.eq(RunRules.threatAt(99999), 10)
		end,
		["the portal can't be called at 179 s and can at 180 s"] = function(t)
			t.eq(RunRules.canCallPortal(179, nil), false)
			t.eq(RunRules.canCallPortal(180, nil), true)
		end,
		["a player left outside can call a new portal 60 s after the last one closed"] = function(t)
			t.eq(RunRules.canCallPortal(400, 341), false)
			t.eq(RunRules.canCallPortal(401, 341), true)
		end,
		["revive works up to 20 s after going down, not after"] = function(t)
			t.eq(RunRules.canRevive(100, 120), true)
			t.eq(RunRules.canRevive(100, 120.1), false)
			t.eq(RunRules.REVIVE_HOLD, 3)
		end,
		["extraction at threat 2, streak 1.0: 110 points, all Xenite and XP, streak 1.1"] = function(t)
			local res = RunRules.settle(run(100, 4, 100), "extracted", 2, 1.0)
			t.eq(res.points, 110)
			t.eq(res.xenite, 4)
			t.eq(res.xp, 100)
			t.eq(res.streak, 1.1)
		end,
		["going down for good (or leaving mid-run): 25 points, no Xenite, 75 XP, streak back to 1.0"] = function(t)
			local res = RunRules.settle(run(100, 4, 100), "lost", 2, 1.3)
			t.eq(res.points, 25)
			t.eq(res.xenite, 0)
			t.eq(res.xp, 75)
			t.eq(res.streak, 1.0)
		end,
		["the streak multiplies the banked haul and stops at 1.5"] = function(t)
			local res = RunRules.settle(run(100, 0, 0), "extracted", 1, 1.5)
			t.eq(res.points, 157) -- 100 * 1.05 * 1.5 = 157.5, rounded down
			t.eq(res.streak, 1.5)
		end,
		["payouts round down and never go negative"] = function(t)
			local res = RunRules.settle(run(3, 0, 3), "lost", 1, 1.0)
			t.eq(res.points, 0)
			t.eq(res.xp, 2)
			res = RunRules.settle(run(-50, -2, -10), "extracted", 1, 1.0)
			t.eq(res.points, 0)
			t.eq(res.xenite, 0)
			t.eq(res.xp, 0)
		end,
		["a run pays out once: a second outcome returns nil"] = function(t)
			local r = run(100, 4, 100)
			t.ok(RunRules.settle(r, "extracted", 2, 1.0), "first outcome pays")
			t.eq(RunRules.settle(r, "lost", 2, 1.0), nil)
			t.eq(RunRules.settle(r, "extracted", 2, 1.0), nil)
		end,
		["unknown outcomes and odd threat or streak values are rejected or clamped"] = function(t)
			t.eq(RunRules.settle(run(100, 0, 0), "won", 2, 1.0), nil)
			t.eq(RunRules.settle(run(100, 0, 0), "extracted", 99, 1.0).points, 150) -- threat clamped to 10
			t.eq(RunRules.settle(run(100, 0, 0), "extracted", 1, 9).streak, 1.5)
			t.eq(RunRules.settle(run(100, 0, 0), "extracted", 1, 0).points, 105) -- streak clamped to 1.0
		end,
	}
end
