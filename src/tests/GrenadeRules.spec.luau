--!strict
return function(Shared: any)
	local G = require(Shared.Rules.GrenadeRules) :: any
	local T = require(Shared.Rules.TurretRules) :: any
	local V = Vector3.new
	local function floor(y: number)
		return function(a: Vector3, way: Vector3): (Vector3?, Vector3?)
			if way.Y < 0 and a.Y >= y and a.Y + way.Y <= y then
				return a + way * ((y - a.Y) / way.Y), Vector3.yAxis
			end
			return nil, nil
		end
	end
	local eye = CFrame.lookAlong(V(3, 5, -7), V(1, 0, -1).Unit)
	return {
		["it lands where the line says, however far apart the two walk it"] = function(t)
			local from, speed = G.launch(eye)
			local at, normal, time = G.path(from, speed, floor(0))
			t.near(at.Y, 0, 0.01)
			t.eq(normal, Vector3.yAxis)
			t.ok((G.at(from, speed, time) - at).Magnitude < 0.2, "the time fits the place")
			local again = G.path(from, speed, floor(0))
			t.eq(again, at)
		end,
		["looking level it goes a fair way, looking up it goes further, and never behind you"] = function(t)
			local function far(pitch: number): number
				local cf = eye * CFrame.Angles(math.rad(pitch), 0, 0)
				local from, speed = G.launch(cf)
				local at = G.path(from, speed, floor(0))
				return (at - eye.Position):Dot(V(1, 0, -1).Unit)
			end
			t.ok(far(0) > 28 and far(0) < 60, far(0))
			t.ok(far(30) > far(0), "higher is further")
			t.ok(far(89) > 0, "straight up comes down in front")
			t.ok(far(-60) > 1 and far(-60) < 12, far(-60))
		end,
		["the curve that is drawn is the way it flies"] = function(t)
			local from, speed = G.launch(eye)
			local at, _, time = G.path(from, speed, floor(0))
			local pull, last, back = G.bend(speed, time)
			local a, b, c, d = from, from + speed.Unit * pull, at - last.Unit * back, at
			for u = 0.1, 0.9, 0.2 do
				local on = a * (1 - u) ^ 3 + b * 3 * u * (1 - u) ^ 2 + c * 3 * u ^ 2 * (1 - u) + d * u ^ 3
				t.ok((on - G.at(from, speed, u * time)).Magnitude < 0.25, u)
			end
		end,
		["the Armory sells what a grenade has, and every level is better"] = function(t)
			for kind, info in G.KINDS do
				t.ok(T.SHOP[kind], kind)
				for stat in info.stats do
					t.eq(T.stat(stat, 2, kind), G.stat(kind, stat, 2))
					t.ok(G.stat(kind, stat, 1) > G.stat(kind, stat, 0), kind .. stat)
				end
			end
			t.eq(G.stat("Emp", "Strength", 0), 3.5)
		end,
	}
end
