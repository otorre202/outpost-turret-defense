--!strict
-- Cutscene curves and the soldier's motion: nothing on screen may step (owner, 2026-12-22: "effects and motion abruptly cut off").
return function(Shared: any)
	local C = require(Shared.Rules.Cine) :: any
	local A = require(Shared.Rules.DropActor) :: any
	local GROUND = { { jump = 11.55, land = 11.95, rise = 12.3, stand = 13 }, { jump = 1.15, land = 1.4, rise = 1.55, stand = 1.95 } }
	local function calm(t, name: string, pose, from: number, to: number, most: number)
		local last = pose(from)
		for i = 1, math.floor((to - from) * 60) do
			local now = pose(from + i / 60)
			for j, v in now do
				t.ok((v - last[j]).Magnitude < most, `{name} {j} at {from + i / 60}: {(v - last[j]).Magnitude} degrees in a frame`)
			end
			last = now
		end
	end
	local function inside(t, pose, from: number, to: number)
		for i = 0, 120 do
			for j, v in pose(from + (to - from) * i / 120) do
				local r = A.LIMITS[j:gsub("^Left", ""):gsub("^Right", "")]
				t.ok(v.X >= r[1] - 1e-4 and v.X <= r[2] + 1e-4, `{j} bends to {v.X}`)
			end
		end
	end
	return {
		["an envelope starts, holds and ends on its keys, and never jumps"] = function(t)
			local keys = { { 1, 0 }, { 2, 1 }, { 4, 1 }, { 5, 0 } }
			t.eq(C.ramp(keys, 0), 0)
			t.near(C.ramp(keys, 1.5), 0.5)
			t.eq(C.ramp(keys, 3), 1)
			t.eq(C.ramp(keys, 9), 0)
			for i = 0, 360 do
				t.ok(math.abs(C.ramp(keys, i / 60) - C.ramp(keys, (i + 1) / 60)) < 0.03, `step at {i / 60}`)
			end
			t.eq(C.ramp({ { math.huge, 1 }, { math.huge, 0 } }, 5), 1, "a beat this drop doesn't have")
		end,
		["a track hits its keys, keeps moving through the middle ones and never overshoots"] = function(t)
			local f = C.track({ { 0, Vector3.zero }, { 1, Vector3.new(2, 0, 0) }, { 2, Vector3.new(5, 0, 0) }, { 3, Vector3.new(5, 0, 0) } })
			t.near(f(1).X, 2, 1e-5)
			t.near(f(9).X, 5, 1e-5)
			t.ok(f(1.02).X - f(0.98).X > 0.04, "doesn't stop at the key")
			for i = 0, 300 do
				t.ok(f(i / 100).X <= 5 + 1e-4, "no overshoot")
			end
		end,
		["a hit starts from rest and dies out"] = function(t)
			t.eq(C.ring(-1, 3, 6), 0)
			t.near(C.ring(0.001, 3, 6), 0, 0.03)
			t.ok(math.abs(C.ring(1.5, 3, 6)) < 0.001)
		end,
		["no joint snaps while he boards or lands"] = function(t)
			calm(t, "board", A.board, A.BOARD.start, 0, 14)
			calm(t, "land", A.landing(GROUND[1]), 11.4, 15, 20)
		end,
		["no joint bends into the armour"] = function(t)
			inside(t, A.board, A.BOARD.start, 0)
			for _, T in GROUND do
				inside(t, A.landing(T), T.jump - 0.2, T.stand + 1)
			end
		end,
		["the pack swings when the clamps let go and hangs still at rest"] = function(t)
			t.near(A.slack(A.board, A.BOARD.release - 0.05), 0, 0.6)
			local most = 0
			for i = 0, 30 do
				most = math.max(most, math.abs(A.slack(A.board, A.BOARD.release + i / 60)))
			end
			t.ok(most > 1.5, `only {most} degrees`)
		end,
		["the soldier loads on the sill and transfers weight before standing"] = function(t)
			for _, T in GROUND do
				local f = A.landing(T)
				t.ok(f(T.jump).LeftHip.X > f(T.jump - 0.15).LeftHip.X + 5, "anticipate push-off")
				t.ok(f(T.rise).RightHip.X < f(T.land + A.sink(T)).RightHip.X - 3, "release trailing leg")
				t.ok(f(T.rise + A.LATE.Neck).Neck.Y < -3, "look toward the beach before turning")
			end
		end,
		["his boots carry him: tall when standing, both down in the crouch"] = function(t)
			t.near(A.reach({}), 2.95, 0.01, "standing")
			for _, T in GROUND do
				local f = A.landing(T)
				local low = A.reach(f(T.land + A.sink(T) + 0.05))
				t.ok(low > 1.9 and low < 2.6, `crouch at {low}`)
				t.near(A.reach(f(T.stand + 1)), 2.95, 0.06)
			end
		end,
		["the body leads and the head and forearms follow"] = function(t)
			t.ok(A.LATE.Waist < A.LATE.LeftShoulder and A.LATE.LeftShoulder < A.LATE.LeftElbow, "chest, arm, forearm")
			t.ok(A.LATE.Neck > A.LATE.Waist, "the head comes after the chest")
		end,
	}
end
