--!strict
return function(Shared: any)
	local F = require(Shared.Rules.Footfall)
	return {
		["boots match the floor and alternate"] = function(t)
			t.eq(F.cue(Enum.Material.DiamondPlate, true), "DeckL")
			t.eq(F.cue(Enum.Material.Metal, false), "DeckR")
			t.eq(F.cue(Enum.Material.Sand, true), "SandL")
			t.eq(F.cue(Enum.Material.Concrete, false), "HardR")
			t.eq(F.cue(Enum.Material.Air, true), nil)
		end,
		["stride counts follow distance across phone and desktop frame rates"] = function(t)
			for _, hz in { 30, 60, 120 } do
				local phase, count = 0, 0
				for _ = 1, hz * 3 do
					local hit
					phase, hit = F.advance(phase, 16 / hz, "stand")
					if hit then count += 1 end
				end
				t.eq(count, 9)
			end
			local phase, hit = F.advance(0.9, 20, "run")
			t.eq(hit, false)
			t.eq(phase, 0)
		end,
	}
end
