--!strict
-- MusicRules: which piece plays when.
return function(Shared: any)
	local M = require(Shared.Rules.MusicRules) :: any
	return {
		["the ship has its own piece, whatever the mission is doing"] = function(t)
			t.eq(M.mood(true, false, "Ship", 1), "ship")
			t.eq(M.mood(true, false, "Extracting", 9), "ship", "back aboard while a teammate still fights")
			t.eq(M.mood(true, false, "Ship", 1, false, true), "hall")
			t.eq(M.mood(false, false, "OnPlanet", 1, false, true), "quiet", "only aboard")
		end,
		["the drop film brings its own sound"] = function(t)
			t.eq(M.mood(true, true, "Deploying", 1), nil)
			t.eq(M.mood(false, true, "OnPlanet", 1), nil)
		end,
		["it builds with the threat"] = function(t)
			t.eq(M.mood(false, false, "OnPlanet", 1), "quiet")
			t.eq(M.mood(false, false, "OnPlanet", M.TENSE - 1), "quiet")
			t.eq(M.mood(false, false, "OnPlanet", M.TENSE), "tense")
			t.eq(M.mood(false, false, "OnPlanet", M.FIGHT - 1), "tense")
			t.eq(M.mood(false, false, "OnPlanet", M.FIGHT), "fight")
			t.eq(M.mood(false, false, "OnPlanet", 40), "fight")
		end,
		["the ride home beats the threat, and then the film"] = function(t)
			t.eq(M.mood(false, false, "Extracting", 1), "pickup")
			t.eq(M.mood(false, true, "Extracting", 9, true), "home")
		end,
		["every mood has a track"] = function(t)
			for _, mood in { "ship", "quiet", "tense", "fight", "pickup", "home", "hall" } do
				t.ok(M.TRACKS[mood].id > 0 and M.TRACKS[mood].volume > 0, mood)
			end
		end,
	}
end
