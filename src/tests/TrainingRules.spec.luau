--!strict
return function(Shared: any)
	local R = require(Shared.Rules.TrainingRules) :: any
	local function play(s: any, events: { string })
		for _, e in events do
			R.event(s, e)
		end
	end
	return {
		["the whole training, in order, ends once"] = function(t)
			local s = R.new()
			t.eq(R.name(s), "offer")
			play(s, { "start", "upgraded", "workshop", "landed" })
			t.eq(R.name(s), "shoot")
			play(s, { "kill", "kill" })
			t.eq(s.left, 1)
			play(s, { "kill", "placed" })
			t.eq(R.name(s), "hold")
			play(s, { "kill", "kill", "kill", "kill", "kill", "kill", "portal" })
			t.eq(R.name(s), "extract")
			t.ok(not R.done(s))
			R.event(s, "home")
			t.ok(R.done(s))
			t.eq(R.event(s, "home"), false, "nothing more to pay")
		end,
		["nothing counts before they have said yes, or out of turn"] = function(t)
			local s = R.new()
			play(s, { "kill", "landed", "home", "upgraded" })
			t.eq(R.name(s), "offer")
			play(s, { "start", "workshop", "kill" })
			t.eq(R.name(s), "gun")
		end,
		["deploying early skips the rest of the ship"] = function(t)
			local s = R.new()
			play(s, { "start", "landed" })
			t.eq(R.name(s), "shoot")
		end,
		["a turret placed early counts"] = function(t)
			local s = R.new()
			play(s, { "start", "landed", "placed", "kill", "kill", "kill" })
			t.eq(R.name(s), "hold")
		end,
		["coming back without the portal means one more drop, never the ship part again"] = function(t)
			local s = R.new()
			play(s, { "start", "upgraded", "back" })
			t.eq(R.name(s), "turret", "walking about aboard changes nothing")
			play(s, { "landed", "placed", "kill", "back" })
			t.eq(R.name(s), "deploy")
			play(s, { "landed", "kill", "kill", "kill" })
			t.eq(R.name(s), "place", "the old turret is gone")
		end,
		["quiet while they place it, busiest in the push; the portal only opens after it"] = function(t)
			local s = R.new()
			play(s, { "start", "landed" })
			t.eq(R.cap({ s }), 2)
			t.eq(R.portalOpen({ s }), false)
			play(s, { "kill", "kill", "kill" })
			t.eq(R.cap({ s }), 0)
			R.event(s, "placed")
			t.eq(R.cap({ s, R.new() }), 5)
			t.eq(R.portalOpen({ s }), false)
			play(s, { "kill", "kill", "kill", "kill", "kill", "kill" })
			t.eq(R.portalOpen({ R.new(), s }), true)
			t.eq(R.cap({}), 0)
		end,
	}
end
