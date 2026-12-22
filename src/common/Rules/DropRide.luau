--!strict
-- The first 6.5 seconds of the drop, inside the Long Watch: the soldier boards, the hatch seals, the clamps let go and
-- the pod shoots down the chute (owner, 2026-12-22: "like a slide from a water park"). Pure data and maths in the drop
-- bay's space; PodRide moves the pod and the soldier, Drop.client applies the cameras. Story time runs -6.5 to 0; at 0
-- the pod leaves the ship and DropFilm takes over.
local Path = require(script.Parent.Parent.Config.ChutePath) :: { [string]: { { number } } }
local DropRide = {}

export type Side = "left" | "right"
export type Shot = { id: string, cf: CFrame, mm: number, hand: number }

-- Shots: BOARD to seal, SEAL to release, RELEASE to chase, CHASE to mouth, MOUTH to 0
local T = table.freeze({ start = -6.5, seal = -4.15, release = -2.85, chase = -1.55, mouth = -0.62 })
DropRide.T = T

local ALONG = 20.7 -- studs/s^2 down the slide: 84 studs by story 0, where DropFilm picks it up at about the same speed

local function smooth(a: number, b: number, s: number): number
	local u = math.clamp((s - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

-- Studs the pod has slid at story time s.
function DropRide.travel(s: number): number
	return 0.5 * ALONG * math.max(0, s - T.release) ^ 2
end
function DropRide.speed(s: number): number
	return ALONG * math.max(0, s - T.release)
end

-- The shield tip's frame, d studs down the slide. Past the last row it carries on straight.
function DropRide.frame(side: Side, d: number): CFrame
	local rows = Path[side]
	local last = rows[#rows]
	local i = math.clamp(math.floor((d - rows[1][1]) / 2) + 1, 1, #rows - 1)
	local a, b = rows[i], rows[i + 1]
	local cf = CFrame.new(unpack(a, 2, 13)):Lerp(CFrame.new(unpack(b, 2, 13)), math.clamp((d - a[1]) / 2, 0, 1))
	return cf - cf.UpVector * math.max(0, d - last[1])
end

function DropRide.shot(s: number, side: Side): Shot
	local x = if side == "left" then -1 else 1
	if s < T.seal then
		-- BOARD: from the window side, so he crosses the frame and the room is behind him; it slides along with him
		local u = smooth(T.start, T.seal, s)
		local pos = Vector3.new(x * (-2.5 + 3 * u), 7.6 - 0.6 * u, -23.5 + 1.5 * u)
		return { id = "board", cf = CFrame.lookAt(pos, Vector3.new(x * (3.2 + 4.6 * u), 6.9, -12.6 - 1.6 * u)), mm = 22 + 4 * u, hand = 0.12 }
	elseif s < T.release then
		-- SEAL: close on the hatch as it swings shut
		local u = smooth(T.seal, T.release, s)
		local pos = Vector3.new(x * (2.6 + 0.8 * u), 6.6, -11.6 - 0.4 * u)
		return { id = "seal", cf = CFrame.lookAt(pos, Vector3.new(x * 11, 7.6, -16.4)), mm = 26 + 3 * u, hand = 0.08 }
	elseif s < T.chase then
		-- RELEASE: low at the rim of the pit; it drops out of the clamps and is gone
		local tip = DropRide.frame(side, DropRide.travel(s))
		local pos = Vector3.new(x * 5.4, 4.6, -5.2)
		local look = Vector3.new(x * 11.8, 7, -17):Lerp(tip.Position + tip.UpVector * 10, smooth(T.release + 0.2, T.chase, s))
		return { id = "release", cf = CFrame.lookAt(pos, look), mm = 22, hand = 0.2 }
	elseif s < T.mouth then
		-- CHASE: in after it, a wide lens close behind the engines, the rings streaming past
		local d = DropRide.travel(s) - 25 + 3 * smooth(T.chase, T.mouth, s)
		local here, ahead = DropRide.frame(side, d), DropRide.frame(side, d + 17)
		return { id = "chase", cf = CFrame.lookAt(here.Position, ahead.Position, here.LookVector), mm = 13, hand = 0.45 }
	end
	-- MOUTH: waiting near the bottom, looking back up; the shield fills the frame, and we cut outside
	local here, up = DropRide.frame(side, 77), DropRide.frame(side, 57)
	return { id = "mouth", cf = CFrame.lookAt(here.Position, up.Position, here.LookVector), mm = 22, hand = 0.6 }
end

return table.freeze(DropRide)
