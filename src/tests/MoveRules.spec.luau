--!strict
return function(Shared: any)
	local Rules = require(Shared.Rules.MoveRules) :: any
	local reach = (require(Shared.Rules.DropActor) :: any).reach
	local AHEAD = Vector3.new(0, 0, -1)
	-- plays `seconds` at a frame rate, returns the distance covered
	local function go(m: any, seconds: number, input: { [string]: any }, fps: number?): number
		local dt, far = 1 / (fps or 60), 0
		for _ = 1, math.floor(seconds / dt + 0.5) do
			local i: any = { move = AHEAD, look = AHEAD, run = false, low = false, jump = false, trigger = false, grounded = true }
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
		["a slide needs a run, and gives way to it again"] = function(t)
			local m = Rules.new()
			go(m, 1 / 60, { low = true })
			t.eq(m.stance, "crouch", "from a walk you crouch")
			m = Rules.new()
			go(m, 0.5, { run = true })
			go(m, 1 / 60, { run = true, low = true })
			t.eq(m.stance, "slide")
			t.ok(m.speed > Rules.RUN)
			go(m, 0.1, { run = true, trigger = true })
			t.eq(m.stance, "slide", "you can shoot in it")
			go(m, Rules.SLIDE_TIME, { run = true })
			t.eq(m.stance, "run")
		end,
		["a phone's button slides from a walk too, ahead or aside, even with the gun up"] = function(t)
			for _, way in { AHEAD, Vector3.xAxis, (AHEAD + Vector3.xAxis).Unit, AHEAD * 0.7 } do
				local m = Rules.new()
				go(m, 0.3, { move = way, aim = true })
				go(m, 1 / 60, { move = way, aim = true, trigger = true, low = true, dash = true })
				t.eq(m.stance, "slide")
				t.near((m.dir - way.Unit).Magnitude, 0, 1e-5)
			end
		end,
		["it crouches when you stand, creep or back off"] = function(t)
			for _, way in { Vector3.zero, AHEAD * 0.3, -AHEAD } do
				local m = Rules.new()
				go(m, 1 / 60, { move = way, low = true, dash = true })
				t.eq(m.stance, "crouch")
			end
		end,
		["a phone's button can't chain slides, and mashing it doesn't crouch you"] = function(t)
			local m, slid = Rules.new(), 0
			for _ = 1, 600 do
				go(m, 1 / 60, { low = true, dash = true })
				t.ok(m.stance ~= "crouch")
				slid += if m.stance == "slide" then 1 else 0
			end
			t.ok(slid / 600 < 0.65, `share of time sliding {slid / 600}`)
		end,
		["you cannot chain slides without running in between"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { run = true })
			local slid = 0
			for _ = 1, 600 do
				go(m, 1 / 60, { run = true, low = true })
				t.ok(m.stance ~= "crouch", "mashing the key keeps you on your feet")
				slid += if m.stance == "slide" then 1 else 0
			end
			t.ok(slid / 600 < 0.65, `share of time sliding {slid / 600}`)
		end,
		["mashing crouch doesn't stop a run from starting"] = function(t)
			local m = Rules.new()
			go(m, 1 / 60, { low = true, run = true })
			t.eq(m.stance, "run")
			m = Rules.new()
			go(m, 1 / 60, { low = true })
			go(m, 1 / 60, { low = true, run = true })
			t.eq(m.stance, "run", "out of a crouch too")
		end,
		["a jump cancels a slide and a crouch"] = function(t)
			local m = Rules.new()
			go(m, 0.5, { run = true })
			go(m, 1 / 60, { run = true, low = true })
			go(m, 1 / 60, { run = true, jump = true })
			t.eq(m.stance, "run")
			t.ok(m.speed > Rules.RUN, "it keeps some of the slide's speed")
			m = Rules.new()
			go(m, 1 / 60, { low = true })
			go(m, 1 / 60, { jump = true })
			t.eq(m.stance, "stand")
		end,
		["a slide goes as far at 30 frames a second as at 120"] = function(t)
			local far = {}
			for _, fps in { 30, 60, 120 } do
				local m = Rules.new()
				go(m, 0.5, { run = true }, fps)
				go(m, 1 / fps, { run = true, low = true }, fps)
				table.insert(far, go(m, Rules.SLIDE_TIME - 1 / fps, { run = true }, fps))
			end
			t.near(far[1], far[3], 1.2)
			t.near(far[2], far[3], 1.2)
			t.ok(far[3] > 14 and far[3] < 24, `slid {far[3]} studs`)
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
