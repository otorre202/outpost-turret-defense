--!strict
return function(Shared: any)
	local R = require(Shared.Rules.TrainingRules) :: any
	local function play(s: any, events: { string })
		for _, e in events do
			R.event(s, e)
		end
	end
	return {
		["mixed squad loan follows the trainee and resets after an early flight home"] = function(t)
			local s = R.new()
			t.eq(R.loan(R.name(s)), nil)
			t.eq(R.loan(nil), nil)
			play(s, {"start", "landed"})
			t.eq(R.loan(R.name(s)), "MG")
			play(s, {"placed", "kill", "kill", "kill"})
			t.eq(R.name(s), "hold")
			play(s, {"home"})
			t.eq(R.name(s), "deploy")
			t.eq(s.placed, false)
		end,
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
		["coming back without the craft means one more drop, never the ship part again"] = function(t)
			local s = R.new()
			play(s, { "start", "upgraded", "back" })
			t.eq(R.name(s), "turret", "walking about aboard changes nothing")
			play(s, { "landed", "placed", "kill", "back" })
			t.eq(R.name(s), "deploy")
			play(s, { "landed", "kill", "kill", "kill" })
			t.eq(R.name(s), "place", "the old turret is gone")
		end,
		["quiet while they place it, busiest in the push; the ride home only after it"] = function(t)
			local s = R.new()
			play(s, { "start", "landed" })
			t.eq(R.cap({ s }), 2)
			t.eq(R.pickupOpen({ s }), false)
			play(s, { "kill", "kill", "kill" })
			t.eq(R.cap({ s }), 0)
			R.event(s, "placed")
			t.eq(R.cap({ s, R.new() }), 5)
			t.eq(R.pickupOpen({ s }), false)
			play(s, { "kill", "kill", "kill", "kill", "kill", "kill" })
			t.eq(R.pickupOpen({ R.new(), s }), true)
			t.eq(R.cap({}), 0)
		end,
	}
end
