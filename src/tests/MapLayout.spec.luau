--!strict
-- The beachhead's layout (tests/Tools/MapLayout), before anything is built from it.
return function(Shared: any)
	local L = require(game:GetService("ServerStorage").Tests.Tools.MapLayout:Clone()) :: any
	local RunRules = require(Shared.Rules.RunRules) :: any
	local function away(ax: number, az: number, bx: number, bz: number): number
		return Vector2.new(ax - bx, az - bz).Magnitude
	end
	return {
		["the landing spots are flat, dry and empty"] = function(t)
			for _, side in { -12, 12 } do
				for a = 0, 330, 30 do
					local x, z = side + math.cos(math.rad(a)) * 20, L.HOME.Z + math.sin(math.rad(a)) * 20
					t.near(L.height(x, z), 2, 0.05)
				end
				for _, p in L.PLACED do
					local size = L.PIECES[p[1]].size
					t.ok(away(p[2], p[3], side, L.HOME.Z) - size.X / 2 > L.CLEAR - 4, p[1] .. " is in the pod's way")
				end
			end
		end,
		["everything stands on dry land inside the walls, with room to walk between"] = function(t)
			for i, p in L.PLACED do
				t.ok(p[2] > L.PLAY.x0 and p[2] < L.PLAY.x1 and p[3] > L.PLAY.z0 and p[3] < L.PLAY.z1, p[1])
				t.ok(L.inland(p[2], p[3]) > (if p[1] == "Trap" then -4 else 6), `{p[1]} {p[2]},{p[3]} is in the sea`)
				t.ok(L.height(p[2], p[3], true) < 6, `{p[1]} {p[2]},{p[3]} is on a cliff`)
				for j = i + 1, #L.PLACED do
					local q = L.PLACED[j]
					local a, b = L.PIECES[p[1]].size, L.PIECES[q[1]].size
					t.ok(away(p[2], p[3], q[2], q[3]) - (a.X + b.X) / 2 > 5, `{p[1]} {p[2]},{p[3]} and {q[1]} {q[2]},{q[3]}`)
				end
			end
		end,
		["you can't see them arrive: the ridge hides every spawn from where you land"] = function(t)
			for _, s in L.SPAWNS do
				for _, side in { -12, 12 } do
					local hidden = false
					for k = 0, 1, 0.01 do
						local x, z = side + (s.X - side) * k, L.HOME.Z + (s.Z - L.HOME.Z) * k
						hidden = hidden or L.height(x, z) > 7 + 1.5 * k
					end
					t.ok(hidden, tostring(s))
				end
			end
		end,
		["they can walk in: every gap is low, and so is the ground they start on"] = function(t)
			for _, gap in L.GAPS do
				for z = -148, -108, 4 do
					t.ok(L.height(gap, z) < 5, `gap {gap} at {z}`)
				end
			end
			for _, s in L.SPAWNS do
				t.ok(L.height(s.X, s.Z) < 5 and L.inland(s.X, s.Z) > 10)
			end
		end,
		["there is dry, level room for the portal all round"] = function(t)
			local good = 0
			for a = 0, 355, 5 do
				local d = (RunRules.PORTAL_MIN_DIST + 10 + RunRules.PORTAL_MAX_DIST) / 2
				local x, z = math.cos(math.rad(a)) * d, L.HOME.Z + math.sin(math.rad(a)) * d
				good += if L.inland(x, z) > 14 and L.height(x, z) < 5 then 1 else 0
			end
			t.ok(good >= 30, `{good} of 72`)
		end,
	}
end
