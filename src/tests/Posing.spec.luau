--!strict
-- Posing: a pose built on the Animator's own values must not pile up on itself.
return function(Shared)
	local Posing = require(Shared:WaitForChild("Posing")) :: any
	local turn = CFrame.Angles(0, 0.5, 0)
	local function yaw(j): number
		return (select(2, (j.Transform :: CFrame):ToEulerAnglesYXZ()))
	end
	return {
		["a pose on top of a clip stays the same frame after frame, with none, one or two steps in it"] = function(t)
			local joint = { Transform = CFrame.Angles(0, 0.1, 0) }
			local stop = Posing.each(function()
				Posing.set(joint, turn * joint.Transform)
			end)
			for frame, steps in { 1, 0, 0, 2, 1, 0, 1 } do
				Posing.before(1 / 60)
				for _ = 1, steps do
					joint.Transform = CFrame.Angles(0, 0.1, 0) -- the Animator
					Posing.after()
				end
				t.near(yaw(joint), 0.6, 1e-5, "frame " .. frame)
			end
			stop()
			Posing.before(1 / 60)
			t.near(yaw(joint), 0.1, 1e-5, "given back to the clip")
		end,
	}
end
