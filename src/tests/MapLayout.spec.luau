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
				for z = L.RIDGE - 18, L.RIDGE + 18, 4 do
					t.ok(L.height(gap, z) < 5, `gap {gap} at {z}`)
				end
			end
			for _, s in L.SPAWNS do
				t.ok(L.height(s.X, s.Z) < 5 and L.inland(s.X, s.Z) > 10)
			end
		end,
		["every pickup zone is a run away, dry, level, and clear all round"] = function(t)
			for _, at in L.PORTALS do
				local far = away(at.X, at.Z, L.HOME.X, L.HOME.Z)
				t.ok(far >= RunRules.PICKUP_MIN_DIST and far <= RunRules.PICKUP_MAX_DIST, `{at} is {far} away`)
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
		["a dropship has a field in every lane: level, dry and empty"] = function(t)
			t.eq(#L.FIELDS, 3)
			for _, f in L.FIELDS do
				local low, high = math.huge, -math.huge
				for a = 0, 330, 30 do -- the ship is 55 studs long and 28 wide, and has to come in over it
					local x, z = f.X + math.cos(math.rad(a)) * 20, f.Z + math.sin(math.rad(a)) * 30
					low, high = math.min(low, L.height(x, z)), math.max(high, L.height(x, z))
					t.ok(L.inland(x, z) > 6, `{f} at {a} is wet`)
				end
				t.ok(high - low < 3, `{f}: {low} to {high}`)
				for _, p in L.PLACED do
					t.ok(away(f.X, f.Z, p[2], p[3]) - L.PIECES[p[1]].size.X / 2 > 28, `{p[1]} {p[2]},{p[3]} stands in {f}`)
				end
			end
		end,
		["the two landing places at your side and your back are dry, empty and well away from you"] = function(t)
			for _, flank in L.FLANKS do
				local f, turn = flank[1], CFrame.Angles(0, math.rad(flank[2]), 0)
				t.ok((f - L.HOME).Magnitude > 100)
				t.ok(turn.ZVector:Dot(((L.HOME - f) * Vector3.new(1, 0, 1)).Unit) > 0.95, `{flank[3]} looks home`)
				for a = 0, 330, 30 do
					local at = CFrame.new(f) * turn * Vector3.new(math.cos(math.rad(a)) * 16, 0, math.sin(math.rad(a)) * 29)
					t.ok(L.inland(at.X, at.Z) > (if a % 180 == 0 then 2 else -6), `{flank[3]} at {a} is wet`) -- its nose may hang over the surf, its ramps not
					for _, p in L.PLACED do
						t.ok(away(at.X, at.Z, p[2], p[3]) > L.PIECES[p[1]].size.X / 2, `{p[1]} {p[2]},{p[3]} stands in {flank[3]}`)
					end
				end
			end
		end,
		["a tank can drive from every spawn to the beachhead, and turn on the way"] = function(t)
			for _, road in L.ROADS do
				for i = 1, #road - 1 do
					for k = 0, 1, 0.1 do
						local at = road[i]:Lerp(road[i + 1], k)
						t.ok(L.height(at.X, at.Z) < 5.5, `{at} is too high`)
						for _, p in L.PLACED do
							t.ok(away(at.X, at.Z, p[2], p[3]) - L.PIECES[p[1]].size.X / 2 > 12, `{p[1]} {p[2]},{p[3]} is in the road`)
						end
					end
				end
			end
		end,
		["shells and the dead keep clear of where people land, leave and hide"] = function(t)
			t.ok(#L.CRATERS >= 20 and #L.FALLEN >= 14)
			for _, c in L.CRATERS do
				t.ok(away(c[1], c[2], L.HOME.X, L.HOME.Z) - c[3] / 2 > 40, `hole at {c[1]},{c[2]}`)
				for _, at in L.PORTALS do
					t.ok(away(c[1], c[2], at.X, at.Z) - c[3] / 2 > 11)
				end
			end
			for _, f in L.FALLEN do
				t.ok(away(f[2], f[3], L.HOME.X, L.HOME.Z) > 40 and L.inland(f[2], f[3]) > 6)
				for _, p in L.PLACED do
					t.ok(away(f[2], f[3], p[2], p[3]) - L.PIECES[p[1]].size.X / 2 > 1.5, `{f[1]} {f[2]},{f[3]} lies in {p[1]}`)
				end
			end
		end,
		["the wrecked carrier is out of reach, on its own sand, and has a sea between"] = function(t)
			for _, w in L.WRECK do
				t.ok(w[2].X < L.PLAY.x0 - 100, w[1])
				t.ok(L.shoal(w[2].X, w[2].Z) > 2, `{w[1]} is afloat`)
			end
			t.near(L.shoal(L.SHOAL.x1 - 2, -200), L.SEA_BED, 0.6)
		end,
		["no ship of theirs or ours flies through the land"] = function(t)
			local Ship, Ferry = require(Shared.Rules.DropshipRules) :: any, require(Shared.Rules.FerryRules) :: any
			local function clear(at: CFrame, what: string)
				for _, c in { { 0, 0 }, { 12, 0 }, { -12, 0 }, { 0, 24 }, { 0, -24 } } do
					local p = at * Vector3.new(c[1], 0, c[2])
					local arch = if math.abs(p.Z - L.ARCH.mid.Z) < L.ARCH.half + 6 and math.abs(p.X - L.ARCH.mid.X) < 10 then L.ARCH.top + L.ARCH.thick + 1 else 0
					local top = math.max(L.height(p.X, p.Z), arch)
					t.ok(top < 9 or p.Y > top + 2, `{what} at {p}, land {top}`)
				end
			end
			local fields = {}
			for _, f in L.FIELDS do table.insert(fields, CFrame.new(f)) end
			for _, f in L.FLANKS do table.insert(fields, CFrame.new(f[1]) * CFrame.Angles(0, math.rad(f[2]), 0)) end
			for i, f in fields do
				for _, from in Ship.WAYS do
					for _, mirror in { false, true } do
						for _, circles in { false, true } do
							local flight = Ship.flight(f, from, mirror, circles)
							for at = 0, Ship.total(flight), 0.5 do
								clear(f * Ship.at(at, flight), `field {i} from {from} {mirror} {circles} {at} s`)
							end
						end
					end
				end
			end
			for i, at in L.PORTALS do
				for s = 0, Ferry.COMES + 10, 0.5 do
					clear(Ferry.ground(at) * Ferry.at(s, Ferry.COMES), `our craft to {i} {s} s`)
				end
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
