--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.SamRules) :: any
	local Ship = require(Shared.Rules.DropshipRules) :: any
	local at = Vector3.new(-20, 4, 30)
	return {
		["a full load brings down any dropship, and never one missile"] = function(t)
			for _, threat in { 1, 4, 5, 12 } do
				t.ok(Rules.WORTH * Rules.TUBES >= Ship.health(threat), `threat {threat}`)
				t.ok(Rules.WORTH < Ship.health(threat))
			end
			t.ok(Rules.WORTH * 3 >= Ship.health(1), "three early on")
		end,
		["it takes a share of the ships, never all of them"] = function(t)
			for _, threat in { 1, 5, 10 } do
				local each = Rules.RELOAD * math.ceil(Ship.health(threat) / Rules.WORTH) -- seconds of loading a ship costs it
				t.ok(each >= 1.5 * Ship.CARRIES and each <= 3 * Ship.CARRIES, `threat {threat}: {each}`)
			end
		end,
		["a missile meets a ship on the move"] = function(t)
			for _, now in { 2.5, 4, 6, 11 } do
				local spot, time = Rules.meet(at, function(ahead)
					return Ship.at(now + ahead).Position
				end)
				t.ok((spot - Ship.at(now + time).Position).Magnitude < 1e-3)
				t.ok(time >= 0.8 and time < 4, `{time}`)
			end
		end,
		["four missiles are home before it has landed"] = function(t)
			local seen = 0
			while (Ship.at(seen).Position * Vector3.new(1, 0, 1)).Magnitude > Rules.RANGE do
				seen += 0.1
			end
			local last = seen + Rules.LOCK + 3 * Rules.EVERY
			local _, time = Rules.meet(at, function(ahead)
				return Ship.at(last + ahead).Position
			end)
			t.ok(last + time < Ship.LANDED, `{last + time}`)
		end,
		["its way starts at the tube and ends on the ship"] = function(t)
			local to, out = Vector3.new(80, 60, -20), Vector3.new(0, 0.5, -1).Unit
			t.ok((Rules.flight(at, out, to, 0, 1) - at).Magnitude < 1e-3)
			t.ok((Rules.flight(at, out, to, 1, 1) - to).Magnitude < 1e-3)
			t.ok((Rules.flight(at, out, to, 0.04, 1) - at).Unit:Dot(out) > 0.7, "out of the tube first")
		end,
	}
end
