--!strict
return function(Shared: any)
	local A = require(Shared.Config.Arsenal) :: any
	local S = require(Shared.Rules.SpreadRules) :: any
	local M = require(Shared.Rules.GunMotion) :: any
	return {
		["you start with free guns, each in its own slot"] = function(t)
			for slot, id in A.START do
				t.eq(A.GUNS[id].slot, slot)
				t.eq(A.GUNS[id].price, nil, "a free one")
			end
		end,
		["a save can only put a known gun you own in its own slot"] = function(t)
			t.eq(A.loadout({ Primary = "TC16" }, { TC16 = true }).Primary, "TC16")
			t.eq(A.loadout({ Primary = "TC16" }, {}).Primary, "AR01", "not bought")
			t.eq(A.loadout({ Primary = "RL04", Secondary = "nope", Launcher = 3 }, { RL04 = true }).Primary, "AR01")
			t.eq(A.loadout({ Primary = "RL04", Secondary = "nope", Launcher = 3 }, { RL04 = true }).Secondary, "P02")
			t.eq(A.loadout(nil, nil).Launcher, nil, "there is no free launcher")
			t.eq(A.loadout({ Launcher = "RL04" }, { RL04 = true }).Launcher, "RL04")
		end,
		["the sword goes in either of the first two slots, but only in one, and what it leaves is the free gun again"] = function(t)
			local first, second = A.loadout({ Primary = "SWORD" }, {}), A.loadout({ Primary = "TC16", Secondary = "SWORD" }, { TC16 = true })
			t.eq(first.Primary .. first.Secondary, "SWORDP02")
			t.eq(second.Primary .. second.Secondary, "TC16SWORD")
			local both = A.loadout({ Primary = "SWORD", Secondary = "SWORD", Launcher = "SWORD" }, {})
			t.eq(both.Primary .. both.Secondary, "SWORDP02")
			t.eq(both.Launcher, nil)
		end,
		["a burst hurts less further out, and nothing past its edge"] = function(t)
			t.eq(A.burst(100, 0, 13), 100)
			t.near(A.burst(100, 13, 13), 40, 1e-6)
			t.eq(A.burst(100, 13.1, 13), 0)
		end,
		["aiming always tightens the spread, for every gun"] = function(t)
			for id, gun in A.GUNS do
				local b = S.new()
				t.ok(S.cone(b, 0, gun.spread, 1, 0, false) < 0.4 * S.cone(b, 0, gun.spread, 0, 0, false), id)
				t.ok(S.cone(b, 0, gun.spread, 0, 16, false) > S.cone(b, 0, gun.spread, 0, 0, false), id)
				t.ok(S.cone(b, 0, gun.spread, 0, 0, true) < S.cone(b, 0, gun.spread, 0, 0, false), id)
			end
		end,
		["holding the trigger opens it, up to a limit, and a pause closes it"] = function(t)
			local gun, b = A.GUNS.AR01, S.new()
			for k = 0, 60 do
				S.shot(b, k * 0.1, gun.spread, false)
			end
			t.near(S.settle(b, 6), gun.spread.most, 1e-6)
			t.near(S.settle(b, 7), 0, 1e-6)
		end,
		["no shot strays past the cone"] = function(t)
			local aim = Vector3.new(0.3, 0.2, -1).Unit
			for k = 1, 60 do
				local went = S.stray(aim, 3, k / 60, (k * 7 % 60) / 60)
				t.near(went.Magnitude, 1, 1e-4)
				t.ok(math.deg(math.acos(math.clamp(went:Dot(aim), -1, 1))) <= 3.02)
			end
		end,
		["plasma barely kicks: no gun moves more than a finger's width or a degree"] = function(t)
			for id, gun in A.GUNS do
				if gun.hold then
					for s = 0, 0.6, 0.02 do
						local p = M.pose(gun, s, 3, nil)
						t.ok(p.gun.Position.Magnitude < 0.06, id)
						t.ok(math.abs(math.deg((p.gun:ToOrientation()))) < 1, id)
					end
				end
			end
		end,
		["a reload starts and ends exactly where the gun rests, and swaps its charge unseen"] = function(t)
			for id, gun in A.GUNS do
				if gun.hold then
					local rest = M.pose(gun, 9, 4, nil)
					for _, r in { 0, 1 } do
						local p = M.pose(gun, 9, 4, r)
						t.near((p.gun.Position - rest.gun.Position).Magnitude, 0, 1e-3)
						t.near((p.left - rest.left).Magnitude, 0, 1e-3)
						t.near((p.parts[gun.motion.load].Position - (rest.parts[gun.motion.load] or CFrame.identity).Position).Magnitude, 0, 1e-3)
						t.eq(p.hidden, nil)
					end
					t.eq(M.pose(gun, 9, 4, 0.4).hidden, gun.motion.load)
				end
			end
		end,
		["a shot barely moves the gun, and it is home again before long"] = function(t)
			for id, gun in A.GUNS do
				if gun.motion then
					local hit, later = M.pose(gun, 0, 1).gun, M.pose(gun, 0.7, 1).gun
					t.ok(hit.Position.Magnitude < 0.06 and math.deg(math.abs(select(1, hit:ToOrientation()))) < 1, id)
					t.near(later.Position.Magnitude, 0, 1e-3, id)
				end
			end
		end,
	}
end
