--!strict
return function(shared: any)
	local gun = require(shared.Config.Arsenal).GUNS.LMG03
	local function adapter()
		return require(shared.Rules.UndertowEmpty) :: any
	end
	return {
		["glove stays at the charging handle through the bolt stroke"] = function(t)
			local a = adapter()
			for _, f in {150, 157, 161} do
				local p = a.pose(gun, 10, 0, (1.34 + (f - 143) / 34 * 0.32) / 1.8)
				local contact = p.parts.Bolt * (gun.hold.pull + Vector3.new(0.048, 0.225, 0.084))
				t.near((p.left - contact).Magnitude, 0, 0.002)
			end
		end,
		["empty reload follows the marker clock and clears the well vertically"] = function(t)
			local a = adapter()
			t.near(a.frame(1.18 / 1.8), 125)
			local x = a.pose(gun, 10, 0, 0.4 / 1.8)
			t.near(x.parts.Drum.X, 0)
			t.near(x.parts.Drum.Y, -0.18, 0.001)
			t.eq(a.pose(gun, 10, 0, 0.72 / 1.8).hidden, "Drum")
			t.eq(a.pose(gun, 10, 0, 1.18 / 1.8).hidden, nil)
		end,
		["bolt and support wrist return to rest without resetting the drum index"] = function(t)
			local a = adapter()
			local atPull = (1.34 + 14 / 34 * 0.32) / 1.8
			local pull = a.pose(gun, 10, 100, atPull)
			t.near(pull.parts.Bolt.Z, 0.24, 0.001)
			local start = a.pose(gun, 10, 100, (1.34 + 7 / 34 * 0.32) / 1.8)
			t.near((pull.left - start.left).Z, pull.parts.Bolt.Z - start.parts.Bolt.Z, 0.001)
			local done = a.pose(gun, 10, 100, 1)
			local rest = require(shared.Rules.GunMotion).pose(gun, 10, 100, nil)
			t.near((done.left - rest.left).Magnitude, 0, 0.001)
			t.near((done.parts.Drum.Position - rest.parts.Drum.Position).Magnitude, 0, 0.001)
		end,
	}
end
