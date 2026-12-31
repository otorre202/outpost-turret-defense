--!strict
return function(Shared: any)
	local K = require(Shared.Rules.KnifeRules) :: any
	local V = Vector3.new
	-- Every part of a body, from the picture: the same skeleton as the game's.
	local function hand(b: any): CFrame -- the right one
		local at = K.chest(b.hips, b.joints[1], 1)
		at *= CFrame.new(1.407, 0.683, 0.112) * b.joints[9] * CFrame.new(0, -0.373, 0)
		at *= CFrame.new(0, -0.476, 0) * b.joints[10] * CFrame.new(0, -0.414, 0)
		return at * CFrame.new(0, -0.344, 0) * b.joints[11] * CFrame.new(0, -0.096, 0)
	end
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
		["from behind is only from behind, and there is another one each time"] = function(t)
			local ahead = V(0, 0, -1)
			t.eq(K.kinds(ahead, V(0, 0, 1))[1], "Breaker")
			t.eq(K.kinds(ahead, V(0, 0, 1), "Breaker")[1], "Widow")
			t.eq(K.kinds(ahead, V(0, 0, 1), "Widow")[1], "Breaker")
			t.eq(K.kinds(ahead, V(0.2, 0, -1))[1], "Ghost")
			t.eq(K.kinds(ahead, ahead, "Ghost")[1], "Vault")
			t.eq(K.kinds(ahead, ahead, "Vault")[1], "Ghost")
			t.eq(K.kinds(ahead, V(1, 0, 0))[1], "Breaker", "his back to your left hand")
			t.eq(K.kinds(ahead, V(-1, 0, 0), "Breaker")[1], "Throw")
			t.eq(K.kinds(V(1, 0, 0), ahead)[1], "Throw", "whichever way you come")
			for _, his in { V(0, 0, 1), ahead, V(1, 0, 0), V(-1, 0, 0) } do
				for _, kind in K.kinds(ahead, his) do
					t.ok(K.TAKES[kind], kind)
				end
			end
		end,
		["the ground they play it on is the slope that fits it, and a ledge doesn't"] = function(t)
			local hill = {}
			for _, p in { V(0, 0, 0), V(2, 0, -4), V(-1, 0, -8), V(1, 0, -2) } do
				table.insert(hill, V(p.X, 0.1 * p.X - 0.2 * p.Z, p.Z))
			end
			local slope, off = K.slope(hill)
			t.near(slope.Z, -0.2, 0.03)
			t.ok(off < 0.1, off)
			local _, ledge = K.slope({ V(0, 0, 0), V(0, 0, -4), V(0, 0, -5), V(0, -3, -6) })
			t.ok(ledge > K.ROUGH, ledge)
			t.near(K.world(CFrame.identity, slope, CFrame.new(0, 1, -5)).Y, 2, 0.15)
		end,
		["each takedown starts where he stands, goes in before it kills, and ends on its feet or a knee"] = function(t)
			for name, take in K.TAKES do
				t.ok(take.ends <= 6 and take.kill < take.ends, name)
				local first, last = K.at(name, 0), K.at(name, take.ends)
				t.near(first.his.hips.X, 0, 0.06, name)
				t.near(first.his.hips.Z, -take.apart, 0.06, name)
				t.near(first.mine.hips.X, 0, 0.12, name)
				t.near(first.mine.hips.Z, 0, 0.12, name)
				t.ok(last.mine.hips.UpVector.Y > 0.95, name .. " upright")
				t.ok((V(last.mine.hips.X, 0, last.mine.hips.Z) - V(take.mine.X, 0, take.mine.Z)).Magnitude < 0.05, name)
				t.ok(K.at(name, take.kill).his.hips.Y < 1, name .. ": he lies there when he dies")
				local before = 0
				for _, e in take.events do
					t.ok(e.t >= before and e.t <= take.ends, name)
					before = e.t
				end
			end
		end,
		["nothing jumps from one picture to the next, and nobody sinks into the ground"] = function(t)
			for name, take in K.TAKES do
				local was = K.at(name, 0)
				for f = 1, take.frames - 1 do
					local now = K.at(name, f / 30)
					for _, who in { "mine", "his" } do
						t.ok((now[who].hips.Position - was[who].hips.Position).Magnitude < 1.4, `{name} {who} {f}`)
						t.ok(now[who].hips.Y > 0.5, `{name} {who} {f}`)
					end
					was = now
				end
			end
		end,
		["every blow can be seen: the picture stands still after it, and the camera never jumps"] = function(t)
			for name, take in K.TAKES do
				for _, e in take.events do
					if e.kind == "stab" or e.kind == "kick" or e.kind == "slam" then
						local a, b = K.at(name, e.t + 0.1), K.at(name, e.t + 0.22)
						t.ok((hand(a.mine).Position - hand(b.mine).Position).Magnitude < 0.6, `{name} {e.kind} {e.t}`)
					end
				end
				local was = K.at(name, 0)
				for f = 1, take.frames - 1 do
					local now = K.at(name, f / 30)
					t.ok((now.eye - was.eye).Magnitude < 0.6, `{name} {f} {(now.eye - was.eye).Magnitude}`)
					was = now
				end
			end
		end,
		["every blow is heard coming, and the breath before it ends on it"] = function(t)
			for name, take in K.TAKES do
				local cues, was = K.cues(take), 0
				local function at(kind: string, when: number): boolean
					for _, c in cues do
						if c.kind == kind and math.abs(c.t - when) < 0.011 then
							return true
						end
					end
					return false
				end
				local built = 0
				for _, c in cues do
					t.ok(c.t >= was and c.t < take.ends, `{name} {c.kind} {c.t}`)
					was = c.t
					built += if c.kind == "suck" then 1 else 0
				end
				t.ok(built >= 1, name .. ": one blow is waited for")
				for _, e in take.events do
					if e.kind == "stab" then
						t.ok(at("stab", e.t) and at("arm", e.t - K.WHOOSH), `{name} {e.t}`)
					end
				end
				for _, w in take.slow do
					t.ok(w.Max - w.Min < 0.6, name)
					t.near(K.slow(take, (w.Min + w.Max) / 2), 1, 0.01, name)
				end
				t.near(K.slow(take, take.ends), 0, 0.01, name)
			end
		end,
		["the blade goes in when it says so"] = function(t)
			for name, take in K.TAKES do
				local stabs = 0
				for _, e in take.events do
					if e.kind == "stab" then
						stabs += 1
						local mine = K.at(name, e.t + 0.03).mine
						local knife = hand(mine) * mine.held
						local tip = knife * V(0, 1.45, 0)
						local along = (e.at - knife.Position):Dot(knife.UpVector)
						t.ok((e.at - knife.Position - knife.UpVector * along).Magnitude < 0.6, `{name} {e.t} beside it`)
						t.ok((tip - e.at).Magnitude < 1.6, `{name} {e.t} {(tip - e.at).Magnitude}`)
					end
				end
				t.ok(stabs > 0, name)
			end
		end,
		["a joint puts the hips of a big one and of a small one where they belong"] = function(t)
			local root, hips = CFrame.new(3, 5, 1) * CFrame.Angles(0, 1, 0), CFrame.new(1, 2, -4) * CFrame.Angles(0.4, 0.2, 0)
			for _, size in { 1, 1.3 } do
				local got = root * CFrame.new(0, -size, 0) * K.root(root, hips, size) * CFrame.new(0, -0.03 * size, 0)
				t.ok((got.Position - hips.Position).Magnitude < 1e-3)
			end
			local one = K.chest(K.hips(CFrame.identity, Vector3.zero, CFrame.new(0, 1.92, 0), 1), CFrame.identity, 1)
			local big = K.chest(K.hips(CFrame.identity, Vector3.zero, CFrame.new(0, 1.92, 0), 1.3), CFrame.identity, 1.3)
			t.near(big.Y, one.Y, 0.1, "his neck is where your knife goes")
		end,
	}
end
