--!strict
return function(Shared: any)
	local K, D = require(Shared.Rules.KnifeRules) :: any, require(Shared.Rules.DropActor) :: any
	local V = Vector3.new
	return {
		["the knife takes the nearest enemy in front of you, never one behind, far off or on a ledge"] = function(t)
			local eye, look = V(0, 2, 0), V(0, -0.4, -1).Unit
			t.eq(K.choose(eye, look, { V(0, 2, -8), V(1, 2, -4), V(0, 2, 3) }), 2)
			t.eq(K.choose(eye, look, { V(0, 2, 3) }), nil)
			t.eq(K.choose(eye, look, { V(0, 2, -9.5) }), nil)
			t.eq(K.choose(eye, look, { V(0, 6, -4) }), nil)
			t.eq(K.choose(eye, look, { V(5, 2, -1) }), nil, "beside you")
			t.eq(K.choose(eye, look, {}), nil)
		end,
		["from behind is only from behind"] = function(t)
			t.eq(K.kind(V(0, 0, -1), V(0, 0, 1)), "Front")
			t.eq(K.kind(V(0, 0, -1), V(0.2, 0, -1)), "Back")
			t.eq(K.kind(V(0, 0, -1), V(1, 0, 0)), "Front")
		end,
		["each takedown is quick, ends where it began and keeps every joint in its range"] = function(t)
			for name, take in K.TAKES do
				t.ok(take.ends <= 1.8 and take.kill < take.ends and take.stabs[#take.stabs] <= take.kill, name)
				for s = 0, take.ends, 0.05 do
					for _, clip in { take.actor, take.victim } do
						for joint, v in clip(s) do
							t.ok((D.limit(joint, v) - v).Magnitude < 1e-3, name .. joint .. s)
						end
					end
				end
				for _, h in { take.right, take.left } do
					t.ok((K.hand(h, 0).Position - K.hand(h, take.ends).Position).Magnitude < 0.01, name)
				end
			end
		end,
		["the blade goes in when it says so: the hand is near his chest at every stab"] = function(t)
			for name, take in K.TAKES do
				for _, s in take.stabs do
					local at = K.hand(take.right, s).Position
					local chest = V(0, 0.5, -take.apart)
					t.ok((at - chest).Magnitude < 1.75, `{name} {s} {(at - chest).Magnitude}`)
				end
			end
		end,
	}
end
