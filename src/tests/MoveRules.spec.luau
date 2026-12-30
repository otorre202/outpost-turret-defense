--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.MoveRules) :: any
	local reach = (require(Shared.Rules.DropActor) :: any).reach
	local AHEAD = Vector3.new(0, 0, -1)
	-- plays `seconds` at a frame rate, returns the distance covered
	local function go(m: any, seconds: number, input: { [string]: any }, fps: number?): number
		local dt, far = 1 / (fps or 60), 0
		for _ = 1, math.floor(seconds / dt + 0.5) do
			local i: any = { move = AHEAD, look = AHEAD, run = false, low = false, dash = false, jump = false, trigger = false }
			for k, v in input do
				i[k] = v
			end
			Rules.step(m, i, dt)
			far += m.speed * dt
		end
		return far
	end
	return {
		["walks up to speed quickly, but not in one frame"] = function(t)
			local m = Rules.new()
			go(m, 1 / 60, {})
			t.ok(m.speed < Rules.WALK * 0.75, `first frame {m.speed}`)
			go(m, 0.25, {})
			t.near(m.speed, Rules.WALK, 1e-3)
		end,
		["aiming slows the walk and ends a run"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { run = true })
			go(m, 0.5, { run = true, aim = true })
			t.eq(m.stance, "stand")
			t.near(m.speed, Rules.WALK * Rules.AIMED, 1e-3)
		end,
		["backing off is slower"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { move = -AHEAD, run = true })
			t.eq(m.stance, "stand", "no running backwards")
			t.ok(m.speed < Rules.WALK * 0.9)
		end,
		["runs forward, not sideways"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { run = true })
			t.eq(m.stance, "run")
			t.near(m.speed, Rules.RUN, 1e-3)
			go(m, 0.1, { run = true, move = Vector3.xAxis })
			t.eq(m.stance, "stand")
		end,
		["the trigger ends a run"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { run = true })
			go(m, 0.05, { run = true, trigger = true })
			t.eq(m.stance, "stand")
		end,
		["a dash goes the way you push, any way, with the gun up and from a crouch"] = function(t)
			for _, way in { AHEAD, Vector3.xAxis, -AHEAD } do
				local m = Rules.new()
				go(m, 1 / 60, { move = Vector3.zero, low = true })
				t.eq(m.stance, "crouch")
				go(m, 1 / 60, { move = way, aim = true, trigger = true, dash = true })
				t.eq(m.stance, "dash")
				t.near((m.dir - way).Magnitude, 0, 1e-5)
			end
			local m = Rules.new()
			go(m, 1 / 60, { move = Vector3.zero, dash = true })
			t.near((m.dir - AHEAD).Magnitude, 0, 1e-5, "without a push: where you look")
		end,
		["it is over at once, and a run goes on"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { run = true })
			go(m, 1 / 60, { run = true, dash = true })
			go(m, Rules.DASH_TIME + 0.02, { run = true })
			t.eq(m.stance, "run")
		end,
		["mashing it gives one dash per rest, and never a crouch"] = function(t)
			for _, fps in { 30, 60, 120 } do
				local m, dashes, was = Rules.new(), 0, "stand"
				for _ = 1, 6 * fps do
					go(m, 1 / fps, { dash = true }, fps)
					t.ok(m.stance ~= "crouch")
					dashes += if m.stance == "dash" and was ~= "dash" then 1 else 0
					was = m.stance
				end
				t.ok(dashes >= 5 and dashes <= 6, `{fps}: {dashes} in six seconds`)
			end
		end,
		["one button for both: the stick decides"] = function(t)
			t.ok(Rules.dashes(AHEAD * 0.7) and Rules.dashes(-AHEAD))
			t.ok(not Rules.dashes(Vector3.zero) and not Rules.dashes(AHEAD * 0.3))
		end,
		["a jump ends a crouch"] = function(t)
			local m = Rules.new()
			go(m, 1 / 60, { low = true })
			go(m, 1 / 60, { jump = true })
			t.eq(m.stance, "stand")
		end,
		["crouch toggles, and running stands you up"] = function(t)
			local m = Rules.new()
			go(m, 1 / 60, { low = true })
			go(m, 0.5, {})
			t.near(m.speed, Rules.CROUCH, 1e-3)
			go(m, 1 / 60, { low = true })
			t.eq(m.stance, "stand")
			go(m, 1 / 60, { low = true })
			go(m, 1 / 60, { run = true })
			t.eq(m.stance, "run")
		end,
		["the boots stay on the ground in every low pose"] = function(t)
			for stance, pose in Rules.POSES do
				local gap = (2.95 - Rules.DROP[stance]) - reach(pose)
				t.ok(gap > -0.25 and gap < 0.1, `{stance}: the lowest boot is {gap} studs off the ground`)
			end
		end,
		["legs turn to where the body goes, and backwards means walking backwards"] = function(t)
			t.near(Rules.legs(Vector3.new(0, 0, -10)), 0, 1e-6)
			t.near(math.deg(Rules.legs(Vector3.new(-10, 0, -10))), 45, 1e-3) -- left of ahead is a positive turn
			t.near(Rules.legs(Vector3.new(0, 0, 10)), 0, 1e-6)
			t.near(math.deg(Rules.legs(Vector3.new(10, 0, 10))), 45, 1e-3)
			t.eq(Rules.legs(Vector3.zero), 0)
			t.near(math.deg(Rules.legs(Vector3.new(-10, 0, 0))), 55, 1e-3, "straight sideways: as far as a waist goes")
			t.near(math.deg(Rules.legs(Vector3.new(-10, 0, 2))), 55, 1e-3, "circling doesn't flip the legs over")
		end,
	}
end
