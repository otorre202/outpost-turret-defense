--!strict
-- GunReload — first-person reload timeline for the Plasma MG.
--
-- Sequence (authored for REF_DURATION seconds, stretched to the server's reload
-- time so upgrades just play it faster):
--   tilt gun → left hand presses the cover button → feed cover pops up and
--   slides forward → old box (and any rounds left on its belt) is dumped →
--   hand brings a new box up and seats it → hand lays the belt into the feed →
--   button pressed again → cover slides back and snaps shut → hand back on the
--   support grip → "Ready" (client tells the server to commit the reload).
--
-- Every channel is a list of keys { t (seconds), value, ease }. Two keys at the
-- same time make a hard cut (used to swap the dumped box for the new one).
-- Gun-part offsets are in the gun's own axes (+Y up, -Z toward the muzzle,
-- -X = the belt / player side) in UNSCALED gun studs; they're multiplied by the
-- tool's GunScale at runtime. Hand offsets are in absolute studs.

local GunReload = {}

GunReload.REF_DURATION = 1.8

export type Ease = "linear" | "in" | "out" | "inout" | "snap"
type Key = { t: number, v: CFrame, ease: Ease? }
type HandKey = { t: number, anchor: string, offset: CFrame, ease: Ease? }

local rad = math.rad
local I = CFrame.identity

-- ===== markers (sounds + logic) =====
GunReload.MARKERS = {
	{ t = 0.10, name = "ButtonPress" },
	{ t = 0.17, name = "CoverOpen" },
	{ t = 0.24, name = "CoverSlide" },
	{ t = 0.40, name = "MagDump" },
	{ t = 0.62, name = "MagSwap" }, -- box teleports from dumped to new (offscreen)
	{ t = 0.95, name = "MagIn" },
	{ t = 1.24, name = "BeltSeat" },
	{ t = 1.37, name = "ButtonPress" },
	{ t = 1.49, name = "CoverSnap" },
	{ t = 1.66, name = "Ready" }, -- cover is shut: commit ammo, firing re-enabled
}

GunReload.MARKER_SOUNDS = {
	ButtonPress = "ButtonSound",
	CoverOpen = "CoverOpenSound",
	CoverSlide = "CoverSlideSound",
	MagDump = "MagDropSound",
	MagIn = "MagInSound",
	BeltSeat = "BeltSound",
	CoverSnap = "CoverSnapSound",
}

-- ===== whole gun, camera space (not scaled) =====
-- lift the gun, pull it in, yaw the muzzle left and roll the belt side (-X) up
-- toward the camera so the button, cover, box and belt are all in view
local TILT = CFrame.new(0.02, 0.03, -0.10) * CFrame.Angles(rad(2), rad(13), rad(-22))
GunReload.GUN = {
	{ t = 0.00, v = I },
	{ t = 0.11, v = TILT, ease = "out" },
	{ t = 0.38, v = TILT },
	{ t = 0.43, v = TILT * CFrame.new(0, 0.035, 0), ease = "out" }, -- shove as the box drops
	{ t = 0.52, v = TILT, ease = "inout" },
	{ t = 0.94, v = TILT },
	{ t = 0.98, v = TILT * CFrame.new(0, 0.03, 0), ease = "out" }, -- box seats
	{ t = 1.04, v = TILT, ease = "inout" },
	{ t = 1.47, v = TILT },
	{ t = 1.51, v = TILT * CFrame.new(0, -0.045, 0.03) * CFrame.Angles(rad(-3), 0, 0), ease = "out" }, -- cover slam
	{ t = 1.58, v = TILT, ease = "inout" },
	{ t = 1.76, v = I, ease = "inout" },
} :: { Key }

-- ===== gun parts (gun studs, scaled at runtime) =====
local BTN_IN = CFrame.new(0.021, 0, 0)
GunReload.CoverButton = {
	{ t = 0.00, v = I },
	{ t = 0.08, v = I },
	{ t = 0.10, v = BTN_IN, ease = "out" },
	{ t = 0.16, v = I, ease = "out" },
	{ t = 1.34, v = I },
	{ t = 1.37, v = BTN_IN, ease = "out" },
	{ t = 1.43, v = I, ease = "out" },
} :: { Key }

local COVER_POP = CFrame.new(0, 0.16, 0)
local COVER_OPEN = CFrame.new(0, 0.16, -0.536)
GunReload.FeedCover = {
	{ t = 0.00, v = I },
	{ t = 0.12, v = I },
	{ t = 0.17, v = COVER_POP, ease = "snap" }, -- spring pops it up
	{ t = 0.28, v = COVER_OPEN, ease = "out" }, -- slides forward
	{ t = 1.40, v = COVER_OPEN },
	{ t = 1.46, v = COVER_POP, ease = "in" }, -- slides back
	{ t = 1.49, v = I, ease = "in" }, -- snaps down
} :: { Key }

local BOX_UNLATCH = CFrame.new(0, -0.10, 0)
local BOX_DUMP = CFrame.new(-0.5, -2.6, 0.3) * CFrame.Angles(rad(-30), 0, rad(28))
local BOX_NEW = CFrame.new(-0.35, -1.7, 0.15) * CFrame.Angles(rad(14), 0, rad(12))
local BOX_NEAR = CFrame.new(0, -0.16, 0.02) * CFrame.Angles(rad(3), 0, 0)
GunReload.AmmoBox = {
	{ t = 0.00, v = I },
	{ t = 0.34, v = I },
	{ t = 0.40, v = BOX_UNLATCH, ease = "out" },
	{ t = 0.58, v = BOX_DUMP, ease = "in" }, -- falls away, accelerating
	{ t = 0.62, v = BOX_DUMP },
	{ t = 0.62, v = BOX_NEW }, -- hard cut, offscreen
	{ t = 0.88, v = BOX_NEAR, ease = "out" },
	{ t = 0.95, v = I, ease = "snap" }, -- slammed home
} :: { Key }

-- belt hangs out of the new box, then is laid into the feed (rotates about its
-- bottom hinge, so the top swings in over the feed tray)
local BELT_OUT = CFrame.Angles(0, 0, rad(38))
GunReload.AmmoBelt = {
	{ t = 0.00, v = I },
	{ t = 0.62, v = I },
	{ t = 0.62, v = BELT_OUT },
	{ t = 1.06, v = BELT_OUT },
	{ t = 1.24, v = I, ease = "inout" },
} :: { Key }

-- ===== left hand (anchor + offset in that anchor's frame, absolute studs) =====
-- anchors: "grip" (support grip), "button", "box", "boxSeat" (box home
-- position), "belt"; fingers point down the hand's -Y, palm faces +X.
local HAND_BTN = CFrame.new(-0.27, 0.22, 0.02) * CFrame.Angles(0, 0, rad(50))
local HAND_BTN_PRESS = HAND_BTN * CFrame.new(0.03, -0.03, 0)
local HAND_BOX = CFrame.new(-0.44, -0.05, 0)
local HAND_BOX_PUSH = CFrame.new(-0.44, -0.24, 0.02)
local HAND_FETCH = CFrame.new(-0.7, -1.5, 0.15) * CFrame.Angles(rad(10), 0, rad(-10))
local HAND_BELT = CFrame.new(-0.24, 0.10, 0) * CFrame.Angles(0, 0, rad(40))
GunReload.LeftHand = {
	{ t = 0.00, anchor = "grip", offset = I },
	{ t = 0.07, anchor = "button", offset = HAND_BTN, ease = "out" },
	{ t = 0.10, anchor = "button", offset = HAND_BTN_PRESS, ease = "out" },
	{ t = 0.17, anchor = "button", offset = HAND_BTN, ease = "out" },
	{ t = 0.32, anchor = "boxSeat", offset = HAND_BOX, ease = "inout" },
	{ t = 0.40, anchor = "boxSeat", offset = HAND_BOX_PUSH, ease = "out" },
	{ t = 0.54, anchor = "boxSeat", offset = HAND_FETCH, ease = "in" },
	{ t = 0.66, anchor = "box", offset = HAND_BOX, ease = "out" },
	{ t = 0.95, anchor = "box", offset = HAND_BOX },
	{ t = 1.04, anchor = "belt", offset = HAND_BELT, ease = "inout" },
	{ t = 1.24, anchor = "belt", offset = HAND_BELT },
	{ t = 1.31, anchor = "button", offset = HAND_BTN, ease = "inout" },
	{ t = 1.37, anchor = "button", offset = HAND_BTN_PRESS, ease = "out" },
	{ t = 1.43, anchor = "button", offset = HAND_BTN, ease = "out" },
	{ t = 1.62, anchor = "grip", offset = I, ease = "inout" },
} :: { HandKey }

-- ===== sampling =====
local function ease(kind: Ease?, u: number): number
	if kind == "in" then
		return u * u
	elseif kind == "out" then
		return 1 - (1 - u) * (1 - u)
	elseif kind == "inout" then
		return u * u * (3 - 2 * u)
	elseif kind == "snap" then
		return 1 - (1 - u) ^ 4
	end
	return u
end
GunReload.ease = ease

-- returns the index of the last key with key.t <= t, and the blend toward the next
local function locate(keys: { any }, t: number): (number, number)
	local i = 1
	for k = 1, #keys do
		if keys[k].t <= t then i = k else break end
	end
	local a, b = keys[i], keys[i + 1]
	if not b or b.t <= a.t then return i, 0 end
	return i, ease(b.ease, math.clamp((t - a.t) / (b.t - a.t), 0, 1))
end

function GunReload.sample(keys: { Key }, t: number): CFrame
	local i, u = locate(keys, t)
	local a, b = keys[i], keys[i + 1]
	if u <= 0 or not b then return a.v end
	return a.v:Lerp(b.v, u)
end

-- scale the translation of a gun-space offset by the tool's GunScale
function GunReload.scaled(cf: CFrame, s: number): CFrame
	return (cf - cf.Position) + cf.Position * s
end

-- left-hand world CFrame; anchors(name) returns that anchor's world CFrame
function GunReload.sampleHand(t: number, anchors: (string) -> CFrame): CFrame
	local keys = GunReload.LeftHand
	local i, u = locate(keys, t)
	local a, b = keys[i], keys[i + 1]
	local from = anchors(a.anchor) * a.offset
	if u <= 0 or not b then return from end
	return from:Lerp(anchors(b.anchor) * b.offset, u)
end

return GunReload
