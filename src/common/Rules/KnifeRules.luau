--!strict
-- The knife (owner, 2026-12-24: like Call of Duty Warzone, and nothing hurts you while it plays; 2026-12-29: like something out of a movie).
-- Five takedowns: two face to face, two from behind and one from his side. Both bodies and the camera come from Blender
-- (Config/KnifeMotion, tools/knife). Every blow has its beat: wind up, hit, hold. Here: who it is for, which one, whether there is room for it, and where everybody is when. Pure.
local Encoding = game:GetService("EncodingService")
local Motion = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("KnifeMotion"))
local V = Vector3.new

local KnifeRules = {}
KnifeRules.REACH = 9 -- studs to the middle of the enemy
KnifeRules.WIDE = 45 -- degrees off where you look
KnifeRules.STEP = 2.2 -- studs up or down between the two of you: more is a ledge
KnifeRules.CLOSE = 0.16 -- seconds you take to get to him
KnifeRules.OPEN = 0.28 -- and to come back to yourself, at the end
KnifeRules.FILM = 0.45 -- the camera takes longer for both: one long move from your eyes, round the fight and back, never a cut (owner, 2026-12-30: too fast, hard to follow with the cuts)
KnifeRules.EVERY = 3 -- seconds from the end of one to the next
KnifeRules.TALL = 2.95 -- studs from the floor to the middle of a soldier who stands
KnifeRules.ROUGH = 0.7 -- studs the ground may leave the slope they play it on
KnifeRules.TURNS = { 0, 30, -30, 60, -60 } -- degrees round him, to find room
KnifeRules.TAKES = Motion

-- Who it is for: the nearest one in front. eye, look: yours. at: where each stands.
function KnifeRules.choose(eye: Vector3, look: Vector3, at: { Vector3 }): number?
	local best, least = nil, math.huge
	local flat = (look * V(1, 0, 1))
	for i, spot in at do
		local to = (spot - eye) * V(1, 0, 1)
		local away = to.Magnitude
		if away < least and away <= KnifeRules.REACH and math.abs(spot.Y - eye.Y) <= KnifeRules.STEP and (away < 0.5 or math.deg(flat:Angle(to)) <= KnifeRules.WIDE) then
			best, least = i, away
		end
	end
	return best
end

-- Which ones, the best first: by where he looks, seen from you, and never the same twice running if there is room for another. last: the one before.
function KnifeRules.kinds(look: Vector3, his: Vector3, last: string?): { string }
	local a, b = (look * V(1, 0, 1)).Unit, (his * V(1, 0, 1)).Unit
	local along = a:Dot(b)
	local front = if last == "Breaker" then { "Widow", "Breaker" } else { "Breaker", "Widow" }
	if math.abs(along) < 0.6 and a:Cross(b).Y > 0 then -- his back is to your right hand
		table.insert(front, 1, "Throw")
		return front
	elseif along > 0.35 then
		return if last == "Ghost" then { "Vault", "Ghost" } else { "Ghost", "Vault" }
	end
	return front
end

-- The slope that fits the ground best: up per stud to the side (X) and back (Z), through zero, and how far off it is at worst.
-- ground: x, how high, z, in the frame of the take.
function KnifeRules.slope(ground: { Vector3 }): (Vector3, number)
	local xx, xz, zz, xy, zy = 0.5, 0, 0.5, 0, 0 -- a little of nothing: one point is no slope
	for _, p in ground do
		xx, xz, zz, xy, zy = xx + p.X * p.X, xz + p.X * p.Z, zz + p.Z * p.Z, xy + p.X * p.Y, zy + p.Z * p.Y
	end
	local det = xx * zz - xz * xz
	local slope = V((xy * zz - zy * xz) / det, 0, (zy * xx - xy * xz) / det)
	local worst = 0
	for _, p in ground do
		worst = math.max(worst, math.abs(p.Y - slope:Dot(p)))
	end
	return slope, worst
end

-- ===== the motion
KnifeRules.JOINTS = { "Waist", "Neck", "LeftShoulder", "LeftElbow", "LeftWrist", "LeftHip", "LeftKnee", "LeftAnkle", "RightShoulder", "RightElbow", "RightWrist", "RightHip", "RightKnee", "RightAnkle" }
local FPS, WIDE = 30, 116 -- numbers in a picture
local HELD = 6 + 3 * #KnifeRules.JOINTS

export type Body = { hips: CFrame, joints: { CFrame }, held: CFrame } -- hips: from the floor. held: the knife, from the right hand; his rifle, from the floor
export type Picture = { mine: Body, his: Body, eye: Vector3, at: Vector3, fov: number }
local read: { [string]: buffer } = {}

function KnifeRules.at(name: string, t: number): Picture
	local take = Motion[name]
	local b = read[name]
	if not b then
		b = Encoding:Base64Decode(buffer.fromstring(take.data))
		read[name] = b
	end
	local f = math.clamp(t * FPS, 0, take.frames - 1)
	local one = math.floor(f)
	local two = math.min(one + 1, take.frames - 1)
	local part = f - one
	local function n(frame: number, i: number): number
		return buffer.readi16(b, (frame * WIDE + i) * 2)
	end
	local function turn(frame: number, i: number): CFrame
		local x, y, z = n(frame, i) / 32767, n(frame, i + 1) / 32767, n(frame, i + 2) / 32767
		return CFrame.new(0, 0, 0, x, y, z, math.sqrt(math.max(0, 1 - x * x - y * y - z * z)))
	end
	local function place(i: number): CFrame
		local function key(frame: number): CFrame
			return turn(frame, i + 3) + V(n(frame, i), n(frame, i + 1), n(frame, i + 2)) / 2000
		end
		return key(one):Lerp(key(two), part)
	end
	local function body(from: number): Body
		local joints = table.create(#KnifeRules.JOINTS)
		for j = 1, #KnifeRules.JOINTS do
			local i = from + 3 + j * 3
			joints[j] = turn(one, i):Lerp(turn(two, i), part)
		end
		return { hips = place(from), joints = joints, held = place(from + HELD) }
	end
	local film = 2 * (HELD + 6)
	local function mix(i: number): number
		return n(one, film + i) + (n(two, film + i) - n(one, film + i)) * part
	end
	return { mine = body(0), his = body(HELD + 6), eye = V(mix(0), mix(1), mix(2)) / 1000, at = V(mix(3), mix(4), mix(5)) / 1000, fov = mix(6) / 100 }
end

-- ===== the sound of it
export type Cue = { t: number, kind: string }
local BLOWS = { parry = false, slash = false, step = false, stab = true, kick = true, slam = true } -- true: a boom under it
KnifeRules.WHOOSH, KnifeRules.SUCK, KnifeRules.BACK = 0.2, 0.6, 0.12 -- seconds from the start of each to where it is loudest (back: to where time runs again)

-- How slow the picture is at t: 0 as fast as it goes, 1 all but standing still.
function KnifeRules.slow(take: Motion.Take, t: number): number
	local most = 0
	for _, w in take.slow do
		most = math.max(most, math.clamp((t - w.Min) / 0.06, 0, 1) * math.clamp((w.Max + 0.1 - t) / 0.1, 0, 1))
	end
	return most
end

-- What you hear and when, the first first. Every event, and what is built round it: air before a blow (arm; fall for a whole body), and
-- where time slows down (time), the breath drawn in until the blow lands (suck), the boom under one that is held (sub), and back to speed (back).
function KnifeRules.cues(take: Motion.Take): { Cue }
	local cues: { Cue } = {}
	local function add(t: number, kind: string)
		table.insert(cues, { t = math.max(0, t), kind = kind })
	end
	local blows: { { t: number, heavy: boolean } } = {}
	for _, e in take.events do
		if BLOWS[e.kind] ~= nil then
			add(e.t - KnifeRules.WHOOSH, if e.kind == "slam" then "fall" else "arm")
			table.insert(blows, { t = e.t, heavy = BLOWS[e.kind] })
		end
		if e.kind ~= "swing" then
			add(e.t, e.kind)
		end
	end
	for _, e in take.events do -- a swing is the air before a blow, unless none comes: then he throws himself, or the other one
		local alone = e.kind == "swing"
		for _, b in blows do
			alone = alone and not (b.t > e.t and b.t < e.t + 0.4)
		end
		if alone then
			add(e.t - 0.1, "arm")
		end
	end
	for _, w in take.slow do
		local held, comes = nil, nil
		for _, b in blows do
			if math.abs(b.t - w.Min) < 0.08 then
				held = b
			elseif b.t > w.Min and b.t < w.Max + 0.3 then
				comes = comes or b.t
			end
		end
		if held and held.heavy then
			add(held.t, "sub")
		elseif not held then
			add(w.Min, "time")
		end
		if comes and not held then
			add(comes - KnifeRules.SUCK, "suck")
		else
			add(w.Max - KnifeRules.BACK, "back")
		end
	end
	table.sort(cues, function(a, b)
		return a.t < b.t
	end)
	return cues
end

-- A place of the take in the world. base: the floor it starts on, slope: KnifeRules.slope.
function KnifeRules.world(base: CFrame, slope: Vector3, at: CFrame): CFrame
	return base * (at + V(0, slope:Dot(at.Position), 0))
end
-- The hips of a body of this size: the chest of a big one is where that of a small one would be, or your hands miss it.
function KnifeRules.hips(base: CFrame, slope: Vector3, at: CFrame, size: number): CFrame
	return KnifeRules.world(base, slope, at + V(0, (size - 1) * (0.3 - 1.3 * math.max(0, at.UpVector.Y)), 0))
end
-- The Transform of the joint Root that puts the hips there. (The skeleton of the suit and of the trooper is the same.)
function KnifeRules.root(root: CFrame, hips: CFrame, size: number): CFrame
	return (root * CFrame.new(0, -size, 0)):Inverse() * hips * CFrame.new(0, 0.03 * size, 0)
end
-- Where the chest is, for hips and a waist.
function KnifeRules.chest(hips: CFrame, waist: CFrame, size: number): CFrame
	return hips * CFrame.new(0, 0.204 * size, 0) * waist * CFrame.new(0, 0.876 * size, -0.112 * size)
end
-- Where somebody stands when it is over. to: the take's mine or his.
function KnifeRules.stand(base: CFrame, slope: Vector3, to: Vector3): CFrame
	return KnifeRules.world(base, slope, CFrame.new(to.X, KnifeRules.TALL, to.Z) * CFrame.Angles(0, math.rad(to.Y), 0))
end

return KnifeRules
