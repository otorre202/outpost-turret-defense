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
		["the core comes before the first gunship or after the first tank, the assault last"] = function(t)
			for i = 0, 20 do
				local plan, E = RunRules.plan(i / 20, 1 - i / 20), RunRules.EVENTS
				if plan.Core < 200 then
					t.ok(plan.Core >= 30 and plan.Core + E.Core.seconds <= RunRules.THREAT_STEP, "clear of the gunship")
				else
					t.ok(plan.Core >= 2 * RunRules.THREAT_STEP + E.Armor.seconds and plan.Core + E.Core.seconds <= plan.Assault, "between tank and assault")
				end
				t.ok(plan.Assault > plan.Core)
			end
			local worth = 0
			for _, name in { "Core", "Gunship", "Armor", "Assault" } do
				t.ok(RunRules.EVENTS[name].points > worth, "the later, the richer")
				worth = RunRules.EVENTS[name].points
			end
		end,
		["marked kills pay once before expiry and only on extraction"] = function(t)
			local r = run(0,0,0)
			t.eq(RunRules.claim(r, "Gunship", 12, 13, 34, 35), false)
			t.eq(RunRules.claim(r, "Gunship", 12, 12, 35, 35), false)
			t.eq(RunRules.claim(r, "Gunship", 12, 12, 34, 35), true)
			t.eq(RunRules.claim(r, "Gunship", 14, 14, 40, 55), false)
			t.eq(RunRules.claim(r, "Armor", 15, 15, 69, 70), true)
			t.eq(RunRules.preview(r, 4, 1.5), 200)
			local p = RunRules.settle(r,"extracted",4,1.5)
			t.eq(p.points, 200)
			t.eq(p.xenite, 3)
			t.eq(RunRules.settle(r,"lost",4,1), nil)
		end,
		["falling forfeits intercept cargo and settlement closes credit"] = function(t)
			local r = run(100,0,100)
			RunRules.claim(r, "Armor", 15, 15, 69, 70)
			local p = RunRules.settle(r,"lost",4,1)
			t.eq(p.points, 25)
			t.eq(p.xenite, 0)
			t.eq(RunRules.claim(r, "Gunship", 1, 1, 5, 10), false)
		end,
		["orders count only once and preview equals the bank"] = function(t)
			local r = run(100, 0, 100)
			for i = 1, 3 do RunRules.credit(r, "Trooper") end
			t.eq(RunRules.preview(r, 2, 1), 140)
			RunRules.credit(r, "Dropship")
			RunRules.credit(r, "Dropship")
			RunRules.credit(r, "Tank")
			RunRules.credit(r, "Tank")
			t.eq(RunRules.preview(r, 2, 1), 260)
			local p = RunRules.settle(r, "extracted", 2, 1)
			t.eq(p.points, 260)
			t.eq(p.xenite, 1)
			t.eq(p.xp, 100)
			t.eq(RunRules.settle(r, "extracted", 2, 1), nil)
		end,
		["early intercept replaces infantry task and a loss forfeits orders"] = function(t)
			local r = run(100, 0, 100)
			RunRules.credit(r, "Dropship")
			for i = 1, 8 do RunRules.credit(r, "Trooper") end
			t.eq(RunRules.preview(r, 1, 1), 195)
			RunRules.credit(r, "Tank")
			local p = RunRules.settle(r, "lost", 3, 1)
			t.eq(p.points, 25)
			t.eq(p.xenite, 0)
		end,
		["small jobs start after the first orders, take turns and pay as bounty"] = function(t)
			local r = run(0, 0, 0)
			t.eq(RunRules.task(r), nil)
			RunRules.credit(r, "Dropship")
			for _ = 1, 9 do t.eq(RunRules.credit(r, "Trooper"), nil) end
			t.eq(RunRules.credit(r, "Dropship"), nil)
			t.eq(RunRules.credit(r, "Trooper"), 25)
			t.eq(r.count, 0)
			t.eq(RunRules.credit(r, "Trooper"), nil)
			t.eq(RunRules.credit(r, "Dropship"), 40)
			t.eq(r.bounty, 65)
			t.eq((RunRules.task(r) :: any).kind, "Trooper")
		end,
		["suit armor absorbs once and passes through only excess damage"] = function(t)
			local remaining, damage = RunRules.absorb(RunRules.SUIT_ARMOR, 9)
			t.eq(remaining, 16)
			t.eq(damage, 0)
			remaining, damage = RunRules.absorb(remaining, 20)
			t.eq(remaining, 0)
			t.eq(damage, 4)
			t.eq(select(2, RunRules.absorb(0, 15)), 15)
			t.eq(select(2, RunRules.absorb(10, 10)), 0)
		end,
		["the first level is gentle: fewer, slower and one at a time, and the second is not a wall"] = function(t)
			local one, two = RunRules.director(1, 1, false), RunRules.director(2, 1, false)
			t.eq(one.shooters, 1)
			t.ok(one.cap <= 5 and one.every >= 1.35 * two.every and one.damage <= 0.6 * two.damage)
			t.ok(two.health < 1.5 * one.health and two.speed < 1.25 * one.speed)
		end,
		["a pause stops the world only for somebody alone"] = function(t)
			t.eq(RunRules.mayPause(1), true)
			t.eq(RunRules.mayPause(2), false)
		end,
		["threat starts at 1, rises every 120 s and caps at 10"] = function(t)
			t.eq(RunRules.threatAt(0), 1)
			t.eq(RunRules.threatAt(119.9), 1)
			t.eq(RunRules.threatAt(120), 2)
			t.eq(RunRules.threatAt(1079.9), 9)
			t.eq(RunRules.threatAt(1080), 10)
			t.eq(RunRules.threatAt(99999), 10)
		end,
		["the ride home can't be called at 179 s and can at 180 s"] = function(t)
			t.eq(RunRules.canCallPickup(179, nil), false)
			t.eq(RunRules.canCallPickup(180, nil), true)
		end,
		["one left behind can call again 60 s after the last one left"] = function(t)
			t.eq(RunRules.canCallPickup(400, 341), false)
			t.eq(RunRules.canCallPickup(401, 341), true)
		end,
		["nobody comes: out after 20 s on the ground"] = function(t)
			local d = RunRules.newDown()
			for _ = 1, 99 do
				t.eq(RunRules.tickDown(d, 0.2, false), "down")
			end
			t.eq(RunRules.tickDown(d, 0.21, false), "out")
		end,
		["a partner holding for 3 s gets you up, and the countdown waits meanwhile"] = function(t)
			local d = RunRules.newDown()
			RunRules.tickDown(d, 19.5, false)
			for _ = 1, 5 do
				t.eq(RunRules.tickDown(d, 0.5, true), "down")
			end
			t.eq(d.left, 0.5)
			t.eq(RunRules.tickDown(d, 0.5, true), "up")
		end,
		["letting go loses the hold, not the time that was left"] = function(t)
			local d = RunRules.newDown()
			RunRules.tickDown(d, 2.5, true)
			t.eq(RunRules.tickDown(d, 1, false), "down")
			t.eq(d.held, 0)
			t.eq(d.left, 19)
			t.eq(RunRules.tickDown(d, 2.5, true), "down")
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
		["the countdown to the ride home: from minute 3, then a minute after the last one left"] = function(t)
			t.eq(RunRules.pickupWait(0, nil), 180)
			t.eq(RunRules.pickupWait(200, nil), 0)
			t.eq(RunRules.pickupWait(361, 341), 40)
		end,
		["the planet only gets harder, and stays inside the robot budget"] = function(t)
			local last = RunRules.director(1, 1, false)
			t.eq(last.eliteChance, 0)
			for threat = 2, 10 do
				local d = RunRules.director(threat, 1, false)
				t.ok(d.every < last.every and d.cap >= last.cap and d.health > last.health and d.damage > last.damage and d.speed > last.speed and d.shooters >= last.shooters, `threat {threat}`)
				last = d
			end
			t.ok(RunRules.director(3, 1, false).eliteChance > 0, "elites from 3")
			t.ok(RunRules.director(1, 2, false).every < RunRules.director(1, 1, false).every, "two players, more robots")
			t.ok(RunRules.director(1, 1, true).every < RunRules.director(1, 1, false).every, "they surge while it comes")
			t.eq(RunRules.director(10, 2, true).cap, RunRules.MAX_ALIVE)
		end,
		["the low health warning: silent above a third, louder toward the end, silent when dead or just revived"] = function(t)
			t.eq(RunRules.danger(1), 0)
			t.eq(RunRules.danger(RunRules.REVIVE_HEALTH), 0)
			t.eq(RunRules.danger(0), 0)
			t.ok(RunRules.danger(0.3) > 0, "at 30%")
			t.ok(RunRules.danger(0.1) > RunRules.danger(0.3), "worse at 10%")
			t.ok(RunRules.danger(0.001) <= 1, "never over 1")
		end,
		["kills fill the run: more at higher threat, elites triple and with Xenite"] = function(t)
			local r = RunRules.newRun()
			t.eq(RunRules.addKill(r, 10, 1, false), 10)
			t.eq(RunRules.addKill(r, 10, 6, false), 15)
			t.eq(RunRules.addKill(r, 10, 3, true), 36)
			t.eq(r.haul, 61)
			t.eq(r.xp, 61)
			t.eq(r.xenite, 1)
			RunRules.addKill(r, 10, 6, true)
			t.eq(r.xenite, 3)
		end,
		["banking adds to the save, levels up and keeps the best time"] = function(t)
			local d = { Points = 5, Score = 7, Xenite = 1, Level = 1, XP = 90, Streak = 1.2, BestTime = 400 }
			RunRules.bank(d, { points = 110, xenite = 4, xp = 20, streak = 1.3 }, 250.9)
			t.eq(d.Points, 115)
			t.eq(d.Score, 117)
			t.eq(d.Xenite, 5)
			t.eq(d.Level, 2)
			t.eq(d.XP, 10)
			t.eq(d.Streak, 1.3)
			t.eq(d.BestTime, 400)
		end,
	}
end
