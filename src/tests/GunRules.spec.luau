--!strict
return function(Shared: any)
	local A, G = require(Shared.Config.Arsenal) :: any, require(Shared.Rules.GunRules) :: any
	local function per(id: string, levels: { [string]: number }): number -- damage a second while it fires
		return G.value(id, "Damage", levels.Damage or 0) * G.value(id, "FireRate", levels.FireRate or 0)
	end
	return {
		["reload contacts follow each mechanism and never move Ready"] = function(t)
			local r = require(game:GetService("ReplicatedStorage").GunReload:Clone()) :: any
			local last = 0
			for _, marker in r.MARKERS do
				t.ok(marker.t > last)
				last = marker.t
			end
			t.eq(last, 1.66)
			t.eq(r.MARKERS[#r.MARKERS].name, "Ready")
			t.eq(r.cue("Ready", "LMG03"), nil)
			t.eq(r.cue("BoltBack", "LMG03"), "BoltBack")
			t.eq(r.cue("BoltBack", "P02"), nil)
			t.eq(r.cue("BoltHome", "P02"), "SlideHome")
			t.eq(r.cue("BoltHome", "RL04"), "CellCharge")
			t.eq(r.cue("BoltHome", "TC16"), nil)
			t.eq(r.cue("DrumSeat", "LMG03"), "HeavySeat")
		end,
		["every gun has three upgrades of its own, and each one helps"] = function(t)
			for id, gun in A.GUNS do
				t.eq(#gun.lines, 3, id)
				for _, stat in gun.lines do
					local first, last = G.value(id, stat, 0), G.value(id, stat, G.MAX)
					t.ok(if stat == "Reload" or stat == "Aim" then last < first and last > 0 else last > first, id .. stat)
				end
			end
		end,
		["the launcher gets harder hits, a faster reload and more rockets"] = function(t)
			t.eq(table.concat(A.GUNS.RL04.lines, " "), "Damage Reload Carry")
			t.eq(G.value("RL04", "Carry", 0), 4)
			t.eq(G.value("RL04", "Carry", 5), 9)
		end,
		["no gun is as good as another in everything: each has pros and cons"] = function(t)
			for a in A.GUNS do
				for b in A.GUNS do
					local worse = false
					local mine, theirs = G.bars(a, {}), G.bars(b, {})
					for i in G.BARS do
						worse = worse or theirs[i] < mine[i] - 0.05
					end
					t.ok(a == b or worse, `{b} beats {a} everywhere`)
				end
			end
		end,
		["the three big guns stay close, new and fully upgraded"] = function(t)
			for _, levels in { {}, { Damage = 5, FireRate = 5 } } do
				local low, high = math.huge, 0
				for _, id in { "AR01", "LMG03", "TC16" } do
					local n = per(id, { Damage = levels.Damage, FireRate = if id == "TC16" then levels.FireRate else 0 })
					low, high = math.min(low, n), math.max(high, n)
				end
				t.ok(high / low < 1.5, `{low} to {high}`)
			end
		end,
		["every gun puts a trooper down in a fair time, new at the start and upgraded at the end"] = function(t)
			local Run = require(Shared.Rules.RunRules) :: any
			local function seconds(id: string, level: number, threat: number): (number, number) -- every shot a hit, up close
				local shots = math.ceil(Run.director(threat, 1, false).health / G.value(id, "Damage", level) - 1e-6)
				return (shots - 1) / G.value(id, "FireRate", level), shots
			end
			for _, id in { "AR01", "P02", "LMG03", "TC16" } do
				for _, at in { { 0, 1, 0.65 }, { 0, 3, 1.05 }, { 2, 5, 0.85 }, { 5, 10, 1.05 } } do
					local time, shots = seconds(id, at[1], at[2])
					t.ok(time <= at[3], `{id} level {at[1]}, threat {at[2]}: {time} s`)
					t.ok(shots >= 2, `{id} should not do it in one`)
				end
			end
			t.eq((seconds("RL04", 0, 1)), 0, "a rocket does it at once")
			t.ok(per("AR01", {}) > per("P02", {}), "the rifle beats the backup")
		end,
		["an upgrade costs more every time"] = function(t)
			t.eq(G.cost(0), 100)
			t.eq(G.cost(1), 160)
			t.eq(G.cost(4), 655)
		end,
		["you own what is free and what you bought"] = function(t)
			t.eq(G.owns({}, "AR01"), true)
			t.eq(G.owns({}, "RL04"), false)
			t.eq(G.owns({ RL04 = true }, "RL04"), true)
			t.eq(G.owns({}, "nope"), false)
		end,
		["a bolt loses strength with distance, never all of it"] = function(t)
			local gun = A.GUNS.P02
			t.eq(G.fade(gun, 10), 1)
			t.near(G.fade(gun, 1000), gun.far.least, 1e-6)
			t.ok(G.fade(gun, 80) < 1 and G.fade(gun, 80) > gun.far.least)
			t.eq(G.fade(A.GUNS.RL04, 200), 1)
		end,
		["a head counts double, an arm or a leg less than the body"] = function(t)
			for part, zone in { Head = "head", UpperTorso = "body", LowerTorso = "body", HumanoidRootPart = "body", LeftUpperArm = "limb", RightHand = "limb", LeftFoot = "limb", RightLowerLeg = "limb" } do
				t.eq(G.zone(part), zone, part)
			end
			t.eq(G.ZONES.head, 2)
			t.eq(G.ZONES.body, 1)
			t.ok(G.ZONES.limb < 1 and G.ZONES.limb >= 0.5)
		end,
		["levels are read off the player, and a steadier gun strays less"] = function(t)
			local who = Instance.new("Folder")
			t.eq(G.of(who, "AR01", "Damage"), 13)
			t.eq(G.spread(who, "AR01").hip, A.GUNS.AR01.spread.hip)
			who:SetAttribute("AR01Damage", 2)
			who:SetAttribute("AR01Aim", 5)
			t.eq(G.of(who, "AR01", "Damage"), 18)
			t.near(G.spread(who, "AR01").hip, A.GUNS.AR01.spread.hip / 2, 1e-6)
			who:Destroy()
		end,
	}
end
