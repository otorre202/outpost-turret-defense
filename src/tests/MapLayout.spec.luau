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
		["the landing film's beach camera has open, level ground"] = function(t)
			local film = require(Shared.Rules.DropFilm) :: any
			for _, side in { -12, 12 } do
				local x, z = side + film.BEACH.X, L.HOME.Z + film.BEACH.Z
				t.near(L.height(x, z), 2, 1.5)
				for _, p in L.PLACED do
					t.ok(away(p[2], p[3], x, z) - L.PIECES[p[1]].size.X / 2 > 8, `{p[1]} {p[2]},{p[3]} is in the shot`)
				end
			end
		end,
		["everything stands on dry land inside the walls, with room to walk between"] = function(t)
			for i, p in L.PLACED do
				t.ok(p[2] > L.PLAY.x0 and p[2] < L.PLAY.x1 and p[3] > L.PLAY.z0 and p[3] < L.PLAY.z1, p[1])
				t.ok(L.inland(p[2], p[3]) > (if p[1] == "Trap" then -4 else 6), `{p[1]} {p[2]},{p[3]} is in the sea`)
				t.ok(L.height(p[2], p[3], true) < 10, `{p[1]} {p[2]},{p[3]} is on a cliff`)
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
				for z = -144, -112, 4 do
					t.ok(L.height(gap, z) < 5, `gap {gap} at {z}`)
				end
			end
			for _, s in L.SPAWNS do
				t.ok(L.height(s.X, s.Z) < 5 and L.inland(s.X, s.Z) > 10)
			end
		end,
		["every portal is a run away, dry, level, and clear all round"] = function(t)
			for _, at in L.PORTALS do
				local far = away(at.X, at.Z, L.HOME.X, L.HOME.Z)
				t.ok(far >= RunRules.PORTAL_MIN_DIST and far <= RunRules.PORTAL_MAX_DIST, `{at} is {far} away`)
				for a = 0, 330, 30 do
					local x, z = at.X + math.cos(math.rad(a)) * 10, at.Z + math.sin(math.rad(a)) * 10
					t.ok(L.inland(x, z) > 0 and math.abs(L.height(x, z) - L.height(at.X, at.Z)) < 3, `{at} at {a}`)
				end
				for _, p in L.PLACED do
					t.ok(away(at.X, at.Z, p[2], p[3]) - L.PIECES[p[1]].size.X / 2 > 10, `{p[1]} {p[2]},{p[3]} stands in {at}`)
				end
			end
		end,
		["three lanes: from the middle of one you can't see into the next"] = function(t)
			local order = { L.LANES.Beach, L.LANES.Crash, L.LANES.Gully }
			for i = 1, 2 do
				local a, b, top = order[i], order[i + 1], 0
				for k = 0, 1, 0.02 do
					top = math.max(top, L.height(a.X + (b.X - a.X) * k, a.Z + (b.Z - a.Z) * k))
				end
				t.ok(top > 7, `between {a} and {b}: {top}`)
			end
			for _, places in { order, L.SPAWNS, L.PORTALS, { L.HOME } } do -- and the ways between them are only that
				for _, at in places do
					t.ok(not L.shortcut(at.X, at.Z), `{at} is on a shortcut`)
				end
			end
			for _, cut in L.SHORTCUTS do
				t.ok(L.shortcut(cut[1].X, cut[1].Z))
			end
		end,
		["each spawn has its own way in"] = function(t)
			local doors = { (L.PLAY.x0 + L.GAPS[1]) / 2 - 20, L.GAPS[1], L.GAPS[2] } -- the beach, the two gaps
			for i, s in L.SPAWNS do
				local best = 1
				for j, x in doors do
					best = if math.abs(x - s.X) < math.abs(doors[best] - s.X) then j else best
				end
				t.eq(best, i)
			end
		end,
	}
end
