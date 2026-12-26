--!strict
return function(Shared: any)
	local Crew = require(Shared.Rules.Crew) :: any
	return {
		["a downed soldier is on his knees, never standing or under the ground"] = function(t)
			local DropActor = require(Shared.Rules.DropActor) :: any
			for i = 0, 100 do
				local up = DropActor.reach(Crew.downed(i / 10, i / 25))
				t.ok(up > 2 and up < 2.7, "root height " .. up)
			end
		end,
		["a downed soldier's hands are free for his pistol"] = function(t)
			for joint in Crew.downed(1, 1) do
				t.ok(joint:find("Hip") or joint:find("Knee") or joint:find("Ankle"), joint)
			end
		end,
		["the arc only burns while he leans in"] = function(t)
			for i = 0, 200 do
				if Crew.welding(i / 20) then
					t.ok(Crew.weld(i / 20).Waist.X < -8)
				end
			end
		end,
	}
end
