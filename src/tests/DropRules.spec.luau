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
		["durations match the spec and stay under the 15 s control limit"] = function(t)
			t.eq(DropRules.DURATION.full, 12)
			t.eq(DropRules.DURATION.short, 3)
			t.eq(DropRules.MAX_WAIT, 15)
			t.ok(DropRules.DURATION.full < DropRules.MAX_WAIT, "full drop ends before the hard limit")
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
	}
end
