--!strict
return function(Shared: any)
	local F = require(Shared.Rules.Footfall)
	return {
		["boots match the floor"] = function(t)
			local M = Enum.Material
			for material, surface in { [M.DiamondPlate] = "Deck", [M.Sand] = "Sand", [M.Ground] = "Dirt", [M.Grass] = "Grass", [M.Sandstone] = "Rock", [M.Basalt] = "Rock", [M.Mud] = "Wet" } do
				t.eq(F.surface(material), surface)
				t.ok(table.find(F.SURFACES, surface), surface)
			end
			t.eq(F.surface(M.Air), nil)
		end,
		["every floor has a heel and a toe"] = function(t)
			local recipes = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("SoundRecipes", true)
			for _, surface in F.SURFACES do
				for _, part in { "Step", "Toe" } do
					t.ok(recipes.Source:find(`{part}{surface} = `, 1, true), part .. surface)
				end
			end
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
