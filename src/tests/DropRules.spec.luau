--!strict
return function(Shared: any)
	local DropRules = require(Shared.Rules.DropRules) :: any
	return {
		["first drop ever is the full drop, even when joining mid-wave"] = function(t)
			t.eq(DropRules.kind(false, "join", "Wave"), "full")
			t.eq(DropRules.kind(false, "join", "Intermission"), "full")
		end,
		["returning players: full between waves, short mid-wave and after Play again"] = function(t)
			t.eq(DropRules.kind(true, "join", "Intermission"), "full")
			t.eq(DropRules.kind(true, "join", "Tutorial"), "full")
			t.eq(DropRules.kind(true, "join", "Wave"), "short")
			t.eq(DropRules.kind(true, "restart", "Intermission"), "short")
		end,
		["a restart before the intro was ever seen still plays the full drop"] = function(t)
			t.eq(DropRules.kind(false, "restart", "Defeat"), "full")
		end,
		["only the first drop is unskippable"] = function(t)
			t.eq(DropRules.canSkip(false), false)
			t.eq(DropRules.canSkip(true), true)
		end,
		["leaving mid-drop keeps the next join unskippable and full"] = function(t)
			-- "seen" is saved only on landing, so a player who left mid-drop rejoins with seenIntro == false
			local seenIntro = false
			t.eq(DropRules.kind(seenIntro, "join", "Intermission"), "full")
			t.eq(DropRules.canSkip(seenIntro), false)
		end,
		["durations match the spec and stay under the control limit"] = function(t)
			t.eq(DropRules.DURATION.full, 22.5)
			t.eq(DropRules.DURATION.short, 3)
			t.eq(DropRules.MAX_WAIT, 28)
			t.ok(DropRules.DURATION.full < DropRules.MAX_WAIT, "full drop ends before the hard limit")
		end,
		["slow motion: story time 9.8 (the slam) lands on IMPACT, and the shots end inside the drop"] = function(t)
			t.eq(DropRules.storyTime("full", 0), -6.5)
			t.eq(DropRules.storyTime("full", 6.5), 0)
			t.near(DropRules.IMPACT.full, 16.3, 0.001, "boarding does not steal flight time")
			t.ok(math.abs(DropRules.storyTime("full", DropRules.IMPACT.full) - 9.8) < 0.01, "slam at story 9.8")
			t.ok(math.abs(DropRules.storySpeed("full", DropRules.IMPACT.full - 0.05) - 1) < 0.01, "the pod comes in at full speed")
			t.ok(math.abs(DropRules.storySpeed("full", DropRules.IMPACT.full + 0.05) - 0.35) < 0.01, "slow motion starts on contact")
			t.ok(math.abs(DropRules.storySpeed("full", 18.7) - 0.5) < 0.01, "hatch eject plays at 0.5x")
			t.ok(math.abs(DropRules.storySpeed("full", 3) - 1) < 0.01, "the fall is real time")
			local last = -7
			for i = 0, 225 do
				local s = DropRules.storyTime("full", i / 10)
				t.ok(s >= last, "story time never runs backwards")
				last = s
			end
			t.ok(math.abs(DropRules.storyTime("full", DropRules.DURATION.full) - 14.76) < 0.01, "story ends at 14.76")
			t.eq(DropRules.storyTime("short", 2), 2)
			t.eq(DropRules.IMPACT.short, 0.5)
		end,
		["slow motion eases: only the hit itself changes speed at once"] = function(t)
			local dt = 1 / 240
			for i = 1, math.floor(DropRules.DURATION.full / dt) - 1 do
				local at = i * dt
				local a, b = DropRules.storySpeed("full", at - dt), DropRules.storySpeed("full", at)
				if math.abs(at - DropRules.IMPACT.full) > 2 * dt then
					t.ok(math.abs(a - b) < 0.02, `speed jumps {a} to {b} at {at}`)
				end
				t.near(DropRules.storyTime("full", at) - DropRules.storyTime("full", at - dt), (a + b) / 2 * dt, 2e-3, `the clock agrees with its speed at {at}`)
			end
		end,
		["crater: a 1.5-stud dish and a dirt ring with an open front for the soldier and the camera"] = function(t)
			local c, front = Vector3.new(10, 2, -4), Vector3.new(0, 0, -1)
			local edits = DropRules.crater(c, front)
			local dish = edits[#edits]
			t.eq(dish.fill, false)
			t.ok(math.abs((dish.pos.Y - dish.radius) - (c.Y - 1.5)) < 0.01, "dish bottom 1.5 below ground")
			local berms = 0
			for i = 1, #edits - 1 do
				local e = edits[i]
				t.eq(e.fill, true)
				berms += 1
				for _, p in { c + front * 6, c + front * 9.6 + Vector3.new(0, 0.45, 0) } do
					t.ok((p - e.pos).Magnitude > e.radius, "landing spot and ground camera stay clear of the dirt")
				end
			end
			t.ok(berms >= 8, "a full ring of dirt piles")
		end,
		["landing spot is the lowest free index"] = function(t)
			t.eq(DropRules.landingIndex({}, 2), 1)
			t.eq(DropRules.landingIndex({ [1] = true }, 2), 2)
			t.eq(DropRules.landingIndex({ [2] = true }, 2), 1)
		end,
		["landing spot wraps to 1 when every spot is taken"] = function(t)
			t.eq(DropRules.landingIndex({ [1] = true, [2] = true }, 2), 1)
			t.eq(DropRules.landingIndex({}, 0), 1)
		end,
		["pods launch one after another, never together (owner, 2026-12-21)"] = function(t)
			t.eq(DropRules.launchDelay(1, 0.5), 0)
			t.near(DropRules.launchDelay(2, 0), 1.2)
			t.near(DropRules.launchDelay(2, 1), 2)
			t.ok(DropRules.DURATION.full + DropRules.launchDelay(2, 1) < DropRules.MAX_WAIT, "the late pod still lands inside the limit")
		end,
		["each pod falls its own way: same seed same path, another seed another path"] = function(t)
			local a, again, b = DropRules.variation(1000.25), DropRules.variation(1000.25), DropRules.variation(1001.6)
			t.eq(a.side, again.side)
			t.eq(a.roll, again.roll)
			t.ok(a.side ~= b.side and a.roll ~= b.roll and a.phase ~= b.phase, "different pods differ")
			for i = 1, 50 do
				local v = DropRules.variation(1000 + i * 1.37)
				t.ok(math.abs(v.side) >= 40 and math.abs(v.side) <= 90, "comes in clearly off the other pod's line")
				t.ok(math.abs(v.roll) >= 0.6 and math.abs(v.roll) <= 1.6, "visible roll, no spinning top")
			end
		end,
	}
end
